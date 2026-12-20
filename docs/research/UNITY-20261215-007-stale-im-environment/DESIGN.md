# UNITY-20261215-007 design: the user manager's input-method variables follow the current session

Revision 2, 2026-12-19 (after dc-round1.md, APPROVE with conditions; section 7 supersedes section 3 where they differ). For the Design Challenger. Card: README.md (reproduction in §2, mechanism in §3, upstream in §4).

## 1. Invariant

When a Unity session starts, the systemd user manager's input-method variables are exactly those of this session's
Xsession environment:
- the variables are GTK_IM_MODULE, QT_IM_MODULE, QT_IM_MODULES, XMODIFIERS, CLUTTER_IM_MODULE, SDL_IM_MODULE and
  GLFW_IM_MODULE;
- the Xsession environment is what im-config's 70im-config_launch set for the current mode;
- a variable the session does not have is not set in the manager;
- this holds whether the manager is new or survived an earlier session, and whatever an exiting old cinnamon-session
  re-imports before the new session's units start.

## 2. Where

**unity-session's /usr/libexec/run-systemd-session** is the one place that has all three of these:
- it runs with the Xsession environment (logs/04, 05: the `run-systemd-ses` row always shows the current mode's values);
- it runs after 95dbus_update-activation-env;
- it stops the previous session's leftover units, which is where a late cinnamon-session export happens (logs/09-10),
  before it starts unity-session.target.

It already does the same kind of repair for `SESSION_MANAGER` (`systemctl --user unset-environment SESSION_MANAGER`,
"an earlier session in this user manager left its gone XSMP socket").

Weighed against the other places:
- **cinnamon-session.** Upstream 6.8 clears these variables on Wayland only and leaves X11 alone. In the Unity session
  cinnamon-session is started by systemd with the manager's environment, so it cannot know the Xsession's values. It
  is also the source of the late re-import.
- **im-config.** It could unset in its Xsession hook. But it is not systemd-aware, its 1.1 still does not unset, and
  this would not stop the late cinnamon-session re-import.
- **The dbus-x11 hook.** `--all` cannot unset by design.

## 3. Change

In run-systemd-session, after the loop that stops the leftover units and before `systemctl --user start --wait "$1"`:

```sh
# input-method variables: the manager keeps whatever an earlier session exported (dbus-update-activation-environment
# only sets, and a late-exiting cinnamon-session re-exports its old environment), so make them this session's
for v in GTK_IM_MODULE QT_IM_MODULE QT_IM_MODULES XMODIFIERS CLUTTER_IM_MODULE SDL_IM_MODULE GLFW_IM_MODULE; do
    if [ -n "$(printenv "$v")" ]; then
        systemctl --user set-environment "$v=$(printenv "$v")" || true
    else
        systemctl --user unset-environment "$v" || true
    fi
done
```

- This uses systemctl only, as the script already does for SESSION_MANAGER. dbus-daemon's own activation environment
  matters only for services that dbus-daemon starts itself, without systemd. On this bus D-Bus activation goes through
  systemd (logs/10: "Activating via systemd"), so that environment is not touched.
- Nothing changes at session end. The next session start reconciles anyway.
- `|| true` and the `set -e` at the top: a failing systemctl must not stop the session from starting.

**Not changed:**
- unity-settings-daemon's `set_legacy_ibus_env_vars` (README §3.4): its values did not reach the manager.
- cinnamon-session's export at exit.

## 4. Order with the held unity-session +unity9

unity-session +unity9 (UNITY-20261219-003, greeter Super+Space) is built and verified, but held for C's decision on
the +unity8 lock fallback. This change needs its own unity-session version. C names the order: on top of +unity9 as
+unity10, or folded into +unity9 with a new build and test.

## 5. Tests

**Unit:** none exist for run-systemd-session. Test the loop in a shell harness with a stub `systemctl` that records its
calls, covering: each variable present, absent, and empty; `set -e` with systemctl failing.

**Target**, with the published stack plus the new unity-session:
- the E/R/Q matrix of README §2, both with the manager kept and with a new manager:
  - ibus → none (Q1, the plain quick relogin);
  - fcitx5 → none (R2);
  - none → ibus (the stale SDL);
  - none → fcitx5 after a terminate-session (E4, the late re-import).
- Expected:
  - the manager, compiz and u-s-d have exactly the Xsession's IM variables;
  - in mode none, they have none.
- Regressions:
  - default ibus: typing through ibus in a GTK and an XIM application;
  - fcitx5: fcitx5 receives input;
  - the keyboard indicator in each mode;
  - session start time.

## 6. Questions for the DC

1. Is run-systemd-session the right layer, against fixing cinnamon-session's exit export (for example by putting the
   IM variables on its unset list)?
2. Is the variable list complete? It includes QT_IM_MODULES (Qt 6.7+) and GLFW_IM_MODULE (kitty). INPUT_METHOD was
   left out: im-config does not set it.
3. Should dbus-daemon's activation environment be reconciled too, given that it cannot unset?
4. Order with +unity9 (section 4).

## 7. Revision 2 (DC round 1 conditions, owner checks in logs/15)

**Owner checks.**
- **environment.d (DC 5).** `systemctl --user unset-environment` does not remove a value from
  ~/.config/environment.d. The manager falls back to the generator's value: `GTK_IM_MODULE=xim` came back after the
  unset and after a reload. A user's environment.d choice survives the reconcile, so no generator comparison is needed.
  Values the session itself has already override environment.d today, through 95dbus `--all`.
- **dbus-daemon's own activation environment (DC 7).** Many GUI services on the target are D-Bus-activated without
  `SystemdService=`: nemo, file-roller, rhythmbox, gnome-screenshot, onboard, the Unity scopes, ibus-daemon,
  fcitx5 and others (logs/15). With GTK_IM_MODULE already unset in the manager, a gnome-screenshot service activated
  over D-Bus still got `GTK_IM_MODULE=ibus` and the other stale values. dbus-daemon keeps its own copy and cannot unset,
  so the reconcile also sets each variable the session lacks to the empty string there. GTK, Qt and Xlib are expected
  to treat an empty value as no choice; verified on the target for GTK 3 (pluma) and XIM (xterm): with all five variables empty, typed text arrived
  exactly as with them absent (logs/17, `fix/emptyim.sh`). Not tested: a Qt application (none installed on the target).
- **unity-settings-daemon's Setenv (DC 3).** The journal of these boots has no Setenv refusal or error. The reason it
  did not land in R1 and R2 is not established, so the test plan checks the settled manager and a D-Bus-activated
  process in fcitx5 and none modes.

**The block, placed after the `daemon-reload` and before `systemctl --user start --wait "$1"`:**

```sh
# Bring the user manager's and dbus-daemon's activation environments back to
# this session's: an earlier session in this user manager may have left other
# values (dbus-update-activation-environment only sets, and a cinnamon-session
# that exits late re-exports its old environment, DISPLAY included).
dbus-update-activation-environment --systemd --all || true
im_unset=
for v in GTK_IM_MODULE QT_IM_MODULE QT_IM_MODULES XMODIFIERS CLUTTER_IM_MODULE SDL_IM_MODULE GLFW_IM_MODULE; do
    if [ -z "$(printenv "$v")" ]; then
        im_unset="$im_unset $v"
    fi
done
if [ -n "$im_unset" ]; then
    systemctl --user unset-environment $im_unset || true
    dbus-update-activation-environment $(printf '%s= ' $im_unset) || true
fi
```

*Superseded in the implementation (1129d59, README §5).* An empty value sent to dbus-daemon is forwarded to the manager,
so the order is: empty in dbus-daemon first, then unset in the manager. A variable that the user's environment.d sets
takes that value (read from the environment.d generator's output) instead of being emptied.

- It re-runs the Xsession's own import (DC 2). This restores DISPLAY, XAUTHORITY and every value the session has; it
  changes nothing when nothing is stale.
- It makes one unset-environment call and one dbus call for the missing variables (DC 8).
- The stop loop's ordering depends on the previous session's `After=graphical-session-pre.target` drop-ins
  (DC 1). This is recorded here; a residual race with the no-reply forward is covered by repeated E4 runs.

**Tests, adding DC 1, 3, 9 and 10 to section 5:**
- unit harness: a value with spaces; a set-but-empty variable (counts as unset); a systemctl or dbus call failing under
  set -e;
- target:
  - E4 five times, with the manager read 30 s after login;
  - DISPLAY after E4;
  - the environment.d case;
  - one autologin run;
  - in fcitx5 and none modes, the settled manager and a D-Bus-activated process (gnome-screenshot);
  - the E/R/Q matrix and the regressions of section 5.

