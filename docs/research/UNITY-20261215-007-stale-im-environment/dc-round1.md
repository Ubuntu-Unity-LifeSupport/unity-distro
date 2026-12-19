# UNITY-20261215-007 Design Challenger, round 1 (2026-12-19)

Reviewed: DESIGN.md revision 1, README.md and logs/, unity-session run-systemd-session (+unity8/+unity9), cinnamon-session
6.4.2 and upstream 6.8, dbus, im-config. The coordinator's points (environment.d and pam_env, lingering services,
order) are included.

**APPROVE with conditions.** run-systemd-session is the right single place: it has the Xsession environment, it runs
after 95dbus, and it runs after the old cinnamon-session has exited. The conditions go into revision 2 or the test plan
before code.

1. **The stop loop waits for the old cinnamon-session**, but only through the previous session's
   `After=graphical-session-pre.target` drop-in (run-systemd-session:34-41): in reverse stop order, pre.target stops
   after unity-session.service. logs/10 agrees: unity-session.service at 33.726, pre.target at 33.752.

   There is a residual race. The exit export's forward is a no-reply SetEnvironment (dbus bus/driver.c:1214, 1297),
   and nothing orders it before the SIGCHLD that ends the stop job.

   Condition: repeat E4 at least 5 times, read the manager after it has settled (30 s or more), and record the
   drop-in dependency in the design.
2. **DISPLAY and XAUTHORITY.** The late export restores them too, and the new cinnamon-session's
   UnsetAndSetEnvironment spreads them (the UNITY-20261219-003 logs/17 case).

   Condition: at the same point, re-run `dbus-update-activation-environment --systemd --all` (the Xsession import
   itself), then unset the IM variables the session lacks. Otherwise, file DISPLAY as its own task.
3. **unity-settings-daemon's Setenv can reach the manager.**
   - `csm_manager_setenv` calls `csm_util_setenv`, which writes both the activation environment and systemd
     SetEnvironment (csm-util.c:767-789).
   - It is refused only after the Initialization phase. unity-settings-daemon is an Initialization-phase component and
     calls Setenv asynchronously (main.c:356).
   - It did not land in R1, but why is not explained.

   Condition: find the reason, or add a settled-manager check in fcitx5 and none modes to the test plan.
4. **Alternatives are weaker.**
   - cinnamon-session's blacklist would make the start export unset the IM variables, and its unset list is not used
     by the exit export.
   - Skipping the exit export fixes only E4, not Q1, R2 or Q0.
   - 071312e extended to X11 cannot know the Xsession values.
   - An im-config unset does nothing against the late export.
   - Doing it at session end fails on a kill.
   - Optional later hardening: drop the IM variables from the exit export.
5. **environment.d and pam_env.**
   - pam_env values reach the Xsession environment, and im-config keeps its hands off if any IM variable is set. So the
     Xsession environment is the right source, and set values already override environment.d today.
   - The open risk is the unset branch when environment.d is the only place a user set the variable.

   Condition: test `~/.config/environment.d/x.conf` with `GTK_IM_MODULE=xim` in mode none. If the unset removes it,
   unset only values that differ from the generator's output.
6. **Lingering services, ssh and TTY.** set-environment and unset-environment affect only units started afterwards.
   ssh and TTY shells take their environment from PAM, and the IM variables mean nothing to non-GUI services.
   Acceptable.
7. **dbus-daemon's own activation environment.** Services activated without `SystemdService=` keep stale values.

   Condition: list them on the target. If a GUI one exists, decide about `dbus-update-activation-environment VAR=`
   (empty).
8. **Shell.**
   - Use the `if [ -n "$(printenv …)" ]` form; a bare `val=$(printenv v)` aborts under set -e.
   - Batch the calls into one unset-environment and one set-environment.
   - Place the block after the daemon-reload (line 42), next to SESSION_MANAGER.
   - In passing: `"$disabled"` at line 36 is undefined (harmless).
9. **Login paths.** Greeter login and login after terminate-session are covered. Condition: add an autologin run.
10. **Tests to add:**
    - a value with spaces, and a set-but-empty variable;
    - DISPLAY after E4;
    - the environment.d case;
    - the settled-manager check;
    - E4 repeated;
    - the IM environment of a dbus-only activated process.
11. **Order.** A separate later version from +unity8, with the version left open, is fine. Whichever is published
    second is rebased onto the first, and its target tests are re-run.
