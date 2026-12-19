# UNITY-20261219-003: at the login and unlock screen, Super+Space types a space and the layout is invisible

Found by agent A in UNITY-20261215-006. Target: target2 (Clean-2, then the live archive), 2026-12-19.

## 1. Which greeter

- The greeter is lightdm-gtk-greeter 2.0.9-0ubuntu3.1, as established in UNITY-20261212-017.
  - `greeter-session=lightdm-greeter` comes from /etc/lightdm/lightdm.conf.
  - `60-lightdm-gtk-greeter.conf` is read after `50-unity-greeter.conf`.
- Running on the lock screen (logs/03): `/usr/sbin/lightdm-gtk-greeter` as lightdm, on Xorg :1, vt8.
- unity-greeter (+unity1, installed because `unity` depends on it) does not run.
- Its configuration is `/usr/share/lightdm/lightdm-gtk-greeter.conf.d/01_ubuntu.conf`, from the lightdm-gtk-greeter
  package: `indicators=~host;~spacer;~session;~language;~a11y;~clock;~power;`. There is no `~layout`.
  `/etc/lightdm/lightdm-gtk-greeter.conf` is empty (`[greeter]`).

## 2. Reproduction

**Keyboard state.** The installer's keyboard state for a Russian install was applied with `fix/ru-install.sh`
(logs/02). It reproduces what calamares 3.3.14 writes: its keyboard module's non-ascii-layouts rule "ru us", in
SetKeyboardLayoutJob.cpp:282-326, read from the source package.
- `/etc/default/keyboard`: `XKBLAYOUT="us,ru"`, `XKBOPTIONS="grp:alt_shift_toggle"`.
- `/etc/X11/xorg.conf.d/00-keyboard.conf` with the same values.
- The session's input sources: `[('xkb','us'),('xkb','ru')]`, switch key `<Super>space` (the default).

**After a cold boot:**
- The session's X :0 has layout `us`, no options (logs/03). unity-settings-daemon applies one source at a time and
  switches on Super+Space.
- The greeter's X :1 has `us,ru` and `grp:alt_shift_toggle`.

**At the lock screen** (light-locker's lightdm-gtk-greeter; keys sent as real scancodes through VirtualBox;
logs/03-04):

| case | keys | result |
|---|---|---|
| panel | - | no layout indicator: host, language "ru_UA.utf8", a11y, clock, power (screenshot) |
| G1 | Super+Space, then the correct password, Enter | 5 dots for a 4-character password; journal: `pam_unix(lightdm:auth): authentication failure ... user=mike`; still locked, with "Введённый пароль неверен" |
| xkb | Alt+Shift | the greeter's xkb group goes from 0 to 1 (ru), read with XkbGetState on :1 (`fix/xkbgroup.py`). Nothing on screen changes |
| G2 (control) | the correct password, Enter | unlocked, VT 7 |

**What a user meets.** In the session, Super+Space switches us↔ru. At the login or unlock screen:
- the same key types a space into the password;
- the key that does switch there, Alt+Shift, does nothing in the session;
- there is no indicator to show which layout is active.

A user who presses Super+Space to "get back to English" fails to log in. A user who presses Alt+Shift by habit types
the password in Russian without seeing it. Passwords made only of digits or punctuation are unaffected by the second
case.

The task title says "a user whose first layout is non-Latin". Calamares puts us first for every non-ASCII layout, so
after a default install the greeter starts in us. A non-Latin layout is first only if the admin edited
/etc/default/keyboard.

## 3. What the greeter can do

From the delegated source read: lightdm-gtk-greeter 2.0.9-0ubuntu3.1 and lightdm 1.32.0.

**`~layout` indicator.**
- Ubuntu builds the greeter without libxklavier (debian/control has no libxklavier-dev; configure.ac:179-187
  defaults it off), so the "LightDM API" path is compiled in:
  - the menu lists every layout in the xkb registry, unless `keyboard-layouts=` narrows it;
  - the label shows the X server's first group (lightdm layout.c:179-200) and is not updated after Alt+Shift (only the
    xklavier build listens for group changes, greeter :1940-1962);
  - choosing an item calls `lightdm_set_layout`, which replaces the server's layout list with that single layout
    (layout.c:148-170). "us,ru" becomes one layout, and Alt+Shift has nothing left to switch.
- **So enabling `~layout` alone in this build would show a wrong label and break switching.**
- The xklavier build tracks the group and locks groups instead (`xkl_state_changed_cb`).
- libxklavier 5.4-6build1 is in resolute.

**Selected user's layout.** It is not applied: `lightdm_user_get_layout(s)` is never called. Upstream issues #19
(LP#1240569) and #92 (LP#1515697) are open.

**Switch key.** The greeter has no hotkey of its own. Switching by key is the X server's `grp:` option.
xkeyboard-config 2.46 has `grp:win_space_toggle` (Win+Space).

## 4. Elsewhere, and existing fixes

- Debian sid 2.0.9-6 sets no `indicators=`, so its default applies, and that has no `~layout`.
- Ubuntu's `01_ubuntu.conf` has the line quoted above, and so does 2.0.9-6 built on Ubuntu (tenacious).
- Xubuntu's 30_xubuntu.conf sets no indicators.
- No distribution or flavour checked enables `~layout`.
- Upstream (github.com/Xubuntu/lightdm-gtk-greeter): the latest release is 2.0.9 (2024-02-25), and nothing since
  touches layouts.
- Next series: stonking 2.0.9-0ubuntu3.1, tenacious 2.0.9-6.

**Existing-fix outcome: NOT_FIXED.**

Gaps: Ubuntu MATE and Lubuntu (other greeters) were not checked. Whether localed or unity-settings-daemon later
rewrites /etc/default/keyboard was not checked.

## 5. Design and implementation

- DESIGN.md revision 2 and dc-round1.md: **option B**. Super+Space switches layouts at the greeter.
- The layout indicator (A: rebuild with libxklavier) is a separate optional backlog task.
- Patch review: dc-patch-round1.md, APPROVE.

**The change: unity-session 49.4+unity9** (Ubuntu-Unity-LifeSupport/unity-session b/UNITY-20261219-003: da7bdc2 and
f963412, on +unity8 0df1b02).
- New /usr/libexec/unity-session-greeter-keyboard, a LightDM `greeter-setup-script`:
  - if setxkbmap is missing, it exits 0;
  - if `grp:win_space_toggle` is already in `setxkbmap -query`, it exits 0;
  - otherwise it runs `timeout 5 setxkbmap -option grp:win_space_toggle`;
  - it always exits 0.
- /usr/share/lightdm/lightdm.conf.d/50-unity.conf gains `greeter-setup-script=` under `[Seat:*]`. An admin's own key in
  /etc/lightdm replaces it.
- Depends gain x11-xkb-utils. It comes with the ISO install, and xserver-xorg depends on it (logs/06), so existing
  systems pull nothing new.
- The +unity8 postrm is unchanged.
- **User-visible:**
  - Super+Space switches layouts at the login and unlock screen;
  - where /etc/default/keyboard already has a switch key, such as calamares' Alt+Shift, both keys work there;
  - **with a single layout, Super+Space at the greeter now types nothing instead of a space.**

**Build.** sbuild run 1 (build-unity9) PASS, source f963412, tree fe17e9a.
- deb sha256 8c048b130a33561adca9349d15acb1093171c7699c7026bc2c5249d24b12d3df
- The file is mode 755 in the deb.

**Target matrix** (target2, live stack). Installed as an upgrade from +unity8 (logs/07): dpkg -V clean, and
unity-session-lock-fallback.service still enabled and active. Every measurement followed a reboot or a lightdm
restart. Keys were real scancodes through VirtualBox; xkb state was read with setxkbmap -query and XkbGetState.

| keyboard state | path | greeter X options | Super+Space then the password | other |
|---|---|---|---|---|
| Russian install (us,ru + Alt+Shift) | unlock, light-locker → :1 (logs/08) | grp:win_space_toggle,grp:alt_shift_toggle | group 0→1 and back, no character typed; unlocked | Alt+Shift 0→1 still works; in the session, Super+Space still switches (layout ru,us) |
| | boot greeter :0 (logs/09) | the same | logged in | session :0 after login: layout us, **no options** (no leak) |
| | after logout (logs/10) | the same | logged in | session :0: no options |
| plain us, single layout | boot greeter (logs/12) | grp:win_space_toggle | Super+Space twice: the field stays empty; logged in | session :0: no options |
| | unlock (logs/12) | grp:win_space_toggle | unlocked | |
| | after logout (logs/18) | grp:win_space_toggle | logged in | |
| autologin (Russian state) | session :0 (logs/08) | - | - | the hook does not run for autologin; session layout us, no options |
| ibus source in the session (us + ibus xkb:ru::rus) | boot greeter → session (logs/17) | grp:win_space_toggle | logged in | session :0 after login: no options (no leak) |
| unity-greeter (test-only: greeter-session in lightdm.conf) | boot greeter (logs/15) | grp:win_space_toggle | logged in | the option is still set after unity-greeter selected the user |

**Robustness** (test-only copies through an /etc/lightdm/lightdm.conf.d override; the packaged files were not
touched):
- **setxkbmap failing** (logs/13): exit 0 in 0.21 s; the greeter is up in 2.5 s, without the option.
- **setxkbmap hanging** (logs/14): exit 0 after 10.1 s (two 5 s timeouts); the greeter is up in 11.8 s; no leftover
  processes.
- **Normal run time of the hook:** 0.21-0.31 s per greeter start, from lightdm.log (logs/16).
- **10 lock/unlock cycles** (logs/16): all unlocked, the option is set on the unlock greeter :1 every time, and no
  leftover processes. light-locker keeps the unlock greeter running between locks, so the hook runs once per greeter
  start, not once per lock.

**Not counted, kept:**
- logs/16-cycles-INVALID-no-session: no session was logged in after a lightdm restart.
- logs/17-ibus-leak-INVALID-relogin-on-lock-greeter: a login on the leftover unlock greeter (:1) after
  `loginctl terminate-session`. The long-lived user manager kept the old DISPLAY and the session services could not
  connect. That is an artefact of the test sequence, not of the change; the clean repeat is logs/17.

**Known limits:**
- a rebound session switch key is not followed;
- an X session other than Unity that keeps the server's options inherits Super+Space switching;
- a keyboard plugged in after the greeter starts does not get the option;
- the layout is still not shown at the greeter (backlog A).

## 6. Gate-time existing-fix recheck (2026-12-19T22:21Z, rmadison)

- unity-session: resolute, stonking and tenacious have 49.4 (the Ubuntu package, without the greeter hook).
- lightdm-gtk-greeter: resolute and stonking have 2.0.9-0ubuntu3.1; tenacious and Debian unstable have 2.0.9-6.
- Neither adds a layout-switch key or the ~layout indicator to the greeter (section 4), so no newer version fixes this.

## 7. Gate (2026-12-19)

- aptly db backup: /home/claude/backups/UNITY-20261219-003-20261219T222210Z, list sha256
  25fb20aa98c27123c32203fef8453b68913c12ee67bbe6da24ea653a5ff6b91a.
- `aptly repo add` of the .dsc and the arch-all .deb (gate/repo-add.txt); the pool check passes (gate/pool-check.txt).
- Snapshot unity-resolute-20261219-003 on the live unity-resolute-20261215-006, which is the latest publish record.
  The diff (gate/snapshot-diff.txt) is only unity-session 49.4+unity9, source and all, added.
- Version safety: SAFE at 22:22:21Z (gate/version-safety.json).
- Peer notice: ACK from A (gate/peer-ack.txt).
- Target test record: gate/target-test.txt.

