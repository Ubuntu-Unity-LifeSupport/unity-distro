# UNITY-20261215-007: input-method variables from an earlier session stay in the user manager

Found in UNITY-20261214-002 (logs/28-29 there). Target: target2, Clean-2 plus the live archive, 2026-12-19.

## 1. The behaviour

After the user switches im-config's mode and logs in again, the systemd user manager and every unit it starts can keep
the previous session's input-method variables:
- `GTK_IM_MODULE`, `QT_IM_MODULE`, `XMODIFIERS`, `CLUTTER_IM_MODULE` and `SDL_IM_MODULE`;
- the units include unity7.service's compiz, and so every application Unity launches, and unity-settings-daemon.

In mode none, applications then load the ibus or fcitx module with no such daemon running. In UNITY-20261214-002 this
removed the keyboard indicator in mode none (a stale `fcitx`) and made unity-settings-daemon +unity18 activate ibus
(a stale `ibus`).

## 2. Reproduction

Stack: unity +unity23, unity-session +unity8, unity-settings-daemon +unity19, im-config 0.62, ibus 1.5.34, and
fcitx5 5.1.19 from the archive (logs/01). Probe: `fix/envq.sh` reads `systemctl --user show-environment` and
/proc/PID/environ of compiz, unity-settings-daemon and the session's run-systemd-session (the Xsession environment).

| run | how the session ended | mode before → after | user manager | after login |
|---|---|---|---|---|
| E1 (logs/02) | - (boot) | default (ibus) | new | all four ibus variables everywhere; correct |
| E2 (logs/03) | `loginctl terminate-session`, ssh closed, > 10 s | ibus → none | **new** (pid 6873) | manager and compiz clean; correct |
| E3 (logs/04) | terminate-session, manager kept by an open ssh session | ibus → none | kept | **manager, compiz and u-s-d: GTK_IM_MODULE=ibus, QT_IM_MODULE=ibus, XMODIFIERS=@im=ibus, CLUTTER_IM_MODULE=ibus**; the Xsession environment has none |
| E4 (logs/05) | terminate-session, kept | none → fcitx5 | kept | the Xsession has the fcitx values, but **manager, compiz and u-s-d have the ibus ones** (only SDL_IM_MODULE=fcitx is new) |
| R1 (logs/11) | **menu logout** (`cinnamon-session-quit --logout`), kept | fcitx5 → fcitx5 | kept | the fcitx values everywhere; correct |
| R2 (logs/13) | menu logout, kept | fcitx5 → none | kept | **stale fcitx**: GTK_IM_MODULE=fcitx, QT_IM_MODULE=fcitx, XMODIFIERS=@im=fcitx, CLUTTER_IM_MODULE=xim, SDL_IM_MODULE=fcitx |
| Q0 (logs/14) | menu logout, kept | none → ibus | kept | ibus values, plus a **stale SDL_IM_MODULE=fcitx** (the ibus mode does not set SDL) |
| **Q1** (logs/14) | **menu logout, no other session, login again at once** | ibus → none | **kept** (logind's UserStopDelaySec=10 s) | **stale ibus**: all four ibus variables plus SDL_IM_MODULE=fcitx in the manager and in u-s-d |

Q1 is the plain user case: log out, then log in again within ten seconds. The other ways the manager survives are a
second session (TTY, ssh, another seat) and linger.

## 3. Mechanism

1. **Import that only adds.**
   - /etc/X11/Xsession.d/70im-config_launch (im-config 0.62) exports the mode's variables; mode none exports none.
   - /etc/X11/Xsession.d/95dbus_update-activation-env (dbus-x11) then runs
     `dbus-update-activation-environment --systemd --all`, which sets what is present and never unsets
     (logs/06: "setting GTK_IM_MODULE=fcitx", and so on).
   - So a variable that the new mode does not set keeps its old value in the manager. This explains R2, Q0 and Q1.
2. **A late cinnamon-session export.**
   - cinnamon-session (6.4.2, our +unity) exports its whole environment at start (systemd `UnsetAndSetEnvironment`)
     and at exit (dbus `UpdateActivationEnvironment`, which dbus-daemon forwards to the systemd user manager). The
     exit export is cinnamon-session/main.c after `csm_main()`, csm-util.c `csm_util_export_activation_environment`.
   - With `loginctl terminate-session`, the old cinnamon-session (in unity-session.service, not in the session scope)
     lives on until the next session's run-systemd-session stops the leftover units. It then exits and re-imports the
     old environment **0.73 s after** the new Xsession's import.
   - logs/09: fcitx values at 21:26:33.221, the ibus ones again at 33.949. logs/10: unity-session.service stopped at
     33.726. This explains E4.
   - The same late export brings back the old `DISPLAY`. That was the "services without a display" run in
     UNITY-20261219-003 (its logs/17-INVALID).
3. **A survival condition.** None of this happens when the manager is new (E2). The manager lives on across a logout
   when:
   - a login comes within logind's UserStopDelaySec (default 10 s);
   - another session of the user exists;
   - linger is on.
4. **Not the cause, recorded.** unity-settings-daemon (gnome-settings-daemon/main.c `set_legacy_ibus_env_vars`) calls
   the session manager's `Setenv QT_IM_MODULE=ibus XMODIFIERS=@im=ibus` whenever ibus-daemon is installed and its
   keyboard plugin is active, regardless of im-config's mode.
   - Its own process shows them in fcitx5 mode (logs/11 R1: u-s-d has QT_IM_MODULE=ibus while everything else has
     fcitx).
   - They did not reach the manager in R1 or R2.
   - The keyboard plugin's own children may still inherit them. That is a separate question, not this task.

## 4. Upstream and existing fixes

From a delegated read-only search: gnome-session, gnome-settings-daemon, im-config (salsa), cinnamon-session
(GitHub), dbus, mate-session-manager, budgie-session and xfce4-session sources; the Launchpad and Debian bug trackers.
**Outcome: NOT_FIXED.**

**cinnamon-session upstream knows the leak.** Commit 071312e (2026-07-12, first in 6.8.0), "Clear IM-related
environment values between sessions", says "the user session bus can outlive the user's session, some environment
variables can leak into different session types".
- On **Wayland** it clears GTK_IM_MODULE, CLUTTER_IM_MODULE, QT_IM_MODULE(S), XMODIFIERS and SDL_IM_MODULE
  (main.c:378-393).
- On **X11** it clears only SDL_IM_MODULE when fcitx is not active, with the comment "X11 is left untouched".
- The export at exit is still there (main.c:476; commit 59acfe1, 2024).
- Debian sid and the next Ubuntu series ship 6.6.4, without 071312e.

**im-config:** resolute has 0.62; the next series and sid have 1.1. In 1.1, mode none still sets nothing, and
nothing unsets.

**dbus:** `UpdateActivationEnvironment` is forwarded to systemd `SetEnvironment` on the user bus (bus/driver.c:1199-1214).
`dbus-update-activation-environment(1)` documents that it cannot unset.

**GNOME:**
- gnome-session 46 re-exports its environment at exit and sets QT_IM_MODULE/XMODIFIERS=ibus when they are empty. Its
  unset list has no IM variables.
- gnome-settings-daemon sets no GTK_IM_MODULE since 42 (LP #1969637).
- GNOME avoids the problem by being Wayland without Xsession, not by cleaning.

**Other desktops:** MATE, Budgie and Xfce have no unset either.

**Bugs:** none found in Launchpad or Debian for stale IM variables after an im-config mode change.

**Gaps:**
- the dbus forwarding was read on master, not the resolute 1.16.2 source (the code is long-standing);
- the Launchpad search was not exhaustive;
- GitHub issues of linuxmint/cinnamon-session and mintlocale were not read.

## 5. Implementation and pre-build matrix (2026-12-19)

DESIGN.md revision 2, after dc-round1.md (APPROVE with conditions).

**Code.** unity-session b/UNITY-20261215-007 is b0f9628 + 1129d59 + dc69bf7 (the last one after the patch review; it
leaves the five login-session variables out of the re-import and unquotes environment.d values), on +unity8 0df1b02.
Patch reviews: dc-patch-round1.md REVISE, dc-patch-round2.md APPROVE. The version is left open (C):
no changelog entry yet. In run-systemd-session, after the daemon-reload and before the target start:
- re-import the Xsession environment (`dbus-update-activation-environment --systemd --all`);
- for each IM variable the session lacks:
  - if the user's environment.d sets it, set that value;
  - otherwise, empty it in dbus-daemon, then `systemctl --user unset-environment` it.

The order matters. In the first version (b0f9628) the unset came before the empty value, and dbus-daemon forwards its
activation-environment updates to the manager, so the manager ended with empty values. That would have hidden an
environment.d value; see logs/20, the P1 row below. 1129d59 fixes the order.

**Unit harness** (`fix/harness.sh`, logs/16, logs/16-harness-r2):
- cases: none, ibus, fcitx5, a value with spaces, a set-but-empty value (it counts as unset), and failing block calls;
- every case returns rc 0, so the session still starts.
- The existing first `dbus-update-activation-environment` line of the script has no `|| true` under set -e. This is
  pre-existing and left as it is.

**Target, pre-build.** The changed run-systemd-session was placed test-only at /usr/libexec/run-systemd-session:
- P = b0f9628 (sha256 17e2c791…), placed at 21:51:35Z (logs/18);
- P2 = 1129d59 (c0bd8002…), placed at 21:54:06Z (logs/21);
- the packaged file (d975263f…) was restored at 22:08:46Z, and dpkg -V is clean again (logs/29).

**Test-only additions:** fcitx5 (from the archive), featherpad (Qt 6; purged afterwards, its Qt 6 libraries were left
in place, not autoremoved), screensaver idle-delay 0.

| run | file | path | expected | result |
|---|---|---|---|---|
| P-Q1 (logs/20) | P | quick relogin ibus-stale → none, no other session | none | manager and compiz have the IM variables **empty**, not unset (the ordering defect, fixed in P2) |
| P2-Q1 (logs/21) | P2 | the same | none | manager and compiz: none; a D-Bus-activated gnome-screenshot: all empty |
| P2-envd (logs/22) | P2 | `~/.config/environment.d` with GTK_IM_MODULE=xim, mode none | xim kept | manager, compiz and gnome-screenshot: GTK_IM_MODULE=xim, the others empty or absent |
| P2-E4 ×5 (logs/23) | P2 | `loginctl terminate-session`, alternating fcitx5 ↔ ibus | each new mode exactly | 5 of 5: the manager, compiz and gnome-screenshot have exactly the new mode's values 30 s after login; stale SDL removed in the ibus runs; DISPLAY :0 = the session's |
| P2-R2 (logs/25) | P2 | menu logout fcitx5 → none | none | manager and compiz: none; gnome-screenshot: empty |
| P2-ibus (logs/26) | P2 | menu logout none → ibus | ibus | ibus values everywhere; ibus-daemon --daemonize --xim runs |
| P2-autologin (logs/27) | P2 | cold boot with autologin, mode ibus | ibus | ibus values; a new manager |

**Typing** (`fix/emptyim.sh`, `fix/qtim.sh`: pluma, xterm and featherpad; the text is read back from saved files):
- with the IM variables empty, absent, and the session's own values: 3 of 3 in each of modes none (logs/17, 19),
  fcitx5 (logs/24) and ibus (logs/26);
- Qt 6 with QT_IM_MODULE empty and absent, in modes none and ibus as C asked, and in fcitx5 as well.

**Time:** the block's commands take 33-37 ms per session start (logs/28).

**Not changed, recorded:**
- unity-settings-daemon's own process keeps QT_IM_MODULE=ibus and XMODIFIERS=@im=ibus from `set_legacy_ibus_env_vars`
  (README §3.4) in every mode. It is process-local and did not reach the manager in any run.
- The forward of the empty values from dbus-daemon to the manager is a no-reply message. If it arrives after the
  unset, the manager holds empty values instead of none. This is functionally the same: GTK, Qt and XIM type normally
  with empty values (verified for GTK 3, Qt 6 and XIM; other toolkits expected from code reading). It was not seen in
  the P2 runs.

**After the patch review** (dc-patch-round1.md, REVISE):
- dc69bf7 leaves out XDG_SEAT, XDG_SEAT_PATH, XDG_SESSION_ID, XDG_SESSION_PATH and XDG_VTNR from the re-import,
  as 95dbus does, and unquotes environment.d values;
- the baseline with the stock file has none of them in the manager (logs/31);
- P3 (dc69bf7, placed test-only 22:15:34-22:18:15Z) passes Q1, a quoted environment.d value and E4, with none
  of them in the manager (logs/32-34).

**Still to do with the real build:** a short repeat with the package installed (Q1, envd, E4 once, autologin), then
the Verifier.

## 6. Short repeat with the package installed (2026-12-19/20)

unity-session 49.4+unity10, built from 06263f3 on +unity9 (f963412) by sbuild (`build-unity10/`, deb sha256
739bb222…, run-systemd-session 85e5ecc2…). target2 from Clean-2, the live archive (unity-session +unity9), fcitx5 and
the ru keyboard state as before (logs/41), then `dpkg -i` of the deb (dpkg -V clean). Checks: `fix/u10check.sh`
(envq.sh plus the five login-session variables, DISPLAY against the session, unity-indicator-appearance).

| run | path | expected | result |
|---|---|---|---|
| autologin (logs/42) | cold boot, autologin, im-config default (ibus) | ibus | manager, compiz and a D-Bus-activated gnome-screenshot have the ibus values; no XDG_* in the manager; DISPLAY :0 |
| Q1 (logs/44) | quick relogin ibus → none | none | manager and compiz: none; gnome-screenshot: empty |
| greeter Super+Space (logs/45) | at the greeter before the Q1 login | layout switch, no space | xkb group 0 → 1 → 0, the password field stays empty |
| envd (logs/46) | `~/.config/environment.d` with `QT_IM_MODULES="wayland;fcitx;ibus"` and `GTK_IM_MODULE=xim`, mode none | values kept, unquoted | manager and compiz: `QT_IM_MODULES=wayland;fcitx;ibus`, `GTK_IM_MODULE=xim` |
| E4 (logs/47) | `loginctl terminate-session`, → fcitx5, the manager kept alive | fcitx5 | exactly the fcitx5 values in the manager, compiz and gnome-screenshot |
| second display (logs/48) | the manager kept alive by an ssh session; the session on :0 locked (greeter on :1), ended, then a login at the greeter on :1 | the manager follows :1 | before the login the manager had DISPLAY=:0 (stale); after it DISPLAY=:1 as the session; unity-indicator-appearance runs on :1, active, NRestarts 0, no errors |

**Pre-existing, not changed by this fix (logs/48):** in the second-display run, xdg-desktop-portal-gtk was
D-Bus-activated 2 s after the login, before the session's imports, while the manager still had DISPLAY=:0. It failed
("cannot open display: :0"), and xdg-desktop-portal timed out after 90 s. The next activation ran on :1. This window
lies before run-systemd-session runs, so the re-import cannot close it.

**One compiz exit, not reproduced (logs/43, `fix/bootcheck.sh`).**
- What happened: on the first cold boot after the setup and `dpkg -i`, unity7.service failed. compiz exited (status 1)
  1 s after "Starting plugin: ccp", after it received an XSMP error from the session manager: offending minor opcode 0,
  sequence number 33, BadLength, FatalToProtocol.
- The session manager side: cinnamon-session (one instance, pid 2505, 12 s older than compiz) stayed up and logged
  nothing about it. The manager's SESSION_MANAGER pointed to that instance, so the re-import did not hand compiz a
  different one.
- The project's records have no BadLength or FatalToProtocol case. The libICE defect of UNITY-20260929-012 (an
  uninitialised opcode range in IceAcceptConnection) crashed the session manager instead, so it does not match.
- Repeats, none of which failed:
  - 5 further cold boots with +unity10 installed;
  - a first boot after the same setup from Clean-2 with +unity9 only;
  - a second first boot with +unity10 from Clean-2.
- Total: 1 of 7 boots with +unity10 (1 of 2 first boots), 0 of 1 with +unity9.
- Not attributed: the change only touches the user manager's environment, and the failing request is not visible
  without a capture of the ICE stream. The +unity9 control is a single boot, so 0 of 1 is weak evidence either way.
- Tracked separately as UNITY-20261220-001. If it recurs, the next step is a capture of the ICE stream.

**Limitation (Verifier pass 1):** `INPUT_METHOD` is not in the block's list. A value of it left from an earlier
session is cleared only when the new session sets it again. Whether im-config 0.62 exports it was not checked; in
every run of logs/42-48 it was absent from the manager.

**Verification:** `verifier.md` pass 1, PASS, REVIEWED.

