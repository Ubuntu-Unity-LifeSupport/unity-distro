# UNITY-20261219-003 Design Challenger, round 1 (2026-12-19)

Reviewed: DESIGN.md revision 1, README.md and logs/, plus the coordinator's points:
- one setup script per seat, with nothing to override;
- two switch keys;
- B alone, with A optional;
- the test matrix.

Sources: lightdm-gtk-greeter 2.0.9 with Ubuntu's and Debian's debian/ trees, lightdm 1.32.0, xkeyboard-config.

**APPROVE with conditions: B alone, now, on `greeter-setup-script`.** A is a separate, optional task, and is not
proposed to May now.

1. **Invariant.**
   - (a) becomes "the session's *default* switch key (Super+Space)". The greeter never reads per-user settings, so a
     rebound key cannot follow (README §3, upstream #19/#92).
   - Out of scope: ibus engines (the greeter has none), the selected user's own layouts, and admin-set keys.
   - Add (d): with a single layout, Super+Space types nothing. Today it types a space, so this is a behaviour change.
   - Add (e): with the Russian-install state the greeter has two switch keys, Alt+Shift (from /etc/default/keyboard)
     and Super+Space. This is acceptable and stated.
   - "Session unchanged" holds only where the session resets xkb options (finding 6).
2. **A's configure flag** is `--with-libxklavier`, not `--enable-…` (configure.ac:179-187).
3. **A's xklavier path mostly works as described:**
   - groups come from the server (:1785);
   - a menu choice locks a group (:1746);
   - the label follows GROUP_CHANGED through a GDK filter (:1941-1961). This has to be measured.

   Caveats:
   - a latent bug when `keyboard-layouts=` filters the list (menu index ≠ group, :1906-1908, :1800-1815);
   - `xkl_config_rec_activate` at startup recompiles the keymap from _XKB_RULES_NAMES (:3302-3304);
   - neither Ubuntu nor Debian builds this path.
4. **A's config merge works.** greeterconfiguration.c reads the conf.d files in sorted order, then the config
   directories, then /etc/lightdm/lightdm-gtk-greeter.conf, key by key, and a later file wins. The cost is that our
   copy of `indicators=` drifts from 01_ubuntu.conf. Proportion: a first publication, a new libxklavier dependency and
   an unshipped code path, only to show Alt+Shift's state. Keep A optional.
5. **B uses `greeter-setup-script`, not `display-setup-script`.**
   - `display-setup-script` runs on every X server that becomes ready, autologin session servers included
     (seat.c:1333-1340).
   - `greeter-setup-script` runs only for greeter sessions, the light-locker unlock greeter included
     (seat.c:659-667). Xubuntu sets one the same way (50-xubuntu-numlock.conf).
   - It runs as root with a cleared environment plus DISPLAY and XAUTHORITY.
   - It is run **blocking**, with no timeout (process.c): a hang freezes LightDM, unlock included. A non-zero exit
     fails the greeter session.

   The script therefore:
   - runs `timeout 5 setxkbmap …`;
   - does nothing if setxkbmap is missing (`command -v`), with Depends: x11-xkb-utils;
   - always exits 0;
   - skips the call if `grp:win_space_toggle` is already in `setxkbmap -query`;
   - does nothing else.
6. **On :0 the option leaks into the session.** The login greeter's :0 is reused for the session. unity-settings-daemon
   cleared the server's options in logs/03; that has to be measured again with our option, including a user with ibus
   sources. Another X session that keeps the server's defaults would inherit Super+Space switching: measure it or state
   it as a limit.
7. **An admin override.** LightDM reads /usr/share/lightdm/lightdm.conf.d, then /etc/xdg, then
   /etc/lightdm/lightdm.conf.d, then lightdm.conf, and a later key wins (common/configuration.c:184-212). An admin's own
   greeter-setup-script replaces ours. That is the right default; it is documented, not chained. None is set today
   (logs/05).
8. **xkb.**
   - `setxkbmap -option X` without a layout keeps the layouts and options from _XKB_RULES_NAMES and appends X.
   - The symbol is `[space, ISO_Next_Group]` with PC_SUPER_LEVEL2 (symbols/group:93-95), applied to each layout. With
     one group, Super+Space should switch nothing and type nothing (to measure).
   - A known limit: a keyboard plugged in after the greeter starts gets the server config without the option.
   - Onboard and Orca do not use Super+Space.
9. **Rejected alternatives:**
   - the greeter has no xkb-options key (greeterconfiguration.h:18-51);
   - an xorg.conf.d snippet would replace calamares' XkbOptions, and reaches every server and session;
   - /etc/default/keyboard through calamares or udev affects new installs only, and also the console and the session.
10. **Tests.** Run each on the light-locker unlock path, the boot greeter and the greeter after logout, with the
    Russian-install state and with plain us:
    - G1 (Super+Space, then the password) unlocks or logs in;
    - Alt+Shift still works;
    - single layout: Super+Space types nothing;
    - session :0 options, Super+Space and Alt+Shift unchanged, with autologin on and off;
    - a test copy of the script made to fail, and one made to hang under the timeout: the greeter still appears;
    - 10 lock/unlock cycles: no added latency, no leftover processes;
    - the unity-greeter path is unaffected.
