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
