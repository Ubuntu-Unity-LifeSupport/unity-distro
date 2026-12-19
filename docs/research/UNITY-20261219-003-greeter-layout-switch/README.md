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
