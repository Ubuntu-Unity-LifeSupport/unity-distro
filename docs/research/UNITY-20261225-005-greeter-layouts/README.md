# UNITY-20261225-005: the keyboard layouts on the login and unlock screen

Agent A, target `target-desktop`, 2026-12-26. Outcome for lightdm-gtk-greeter: cause measured, a build option repairs it;
**no package of lightdm-gtk-greeter is carried by us**, because the direction decided on 2026-12-26 is Unity's own
login screen (UNITY-20261226-004). This card records the finding so that it can stand alone. Continues rows 21 to 25 of
UNITY-20261223-014 and the "separate optional task" of UNITY-20261219-003, which had read the same cause in the source; new
here are the measurements.

Test machine: VirtualBox, the live stack; lightdm-gtk-greeter 2.0.9-0ubuntu3.1 (Ubuntu's), lightdm 1.32.0-6ubuntu4+unity3,
unity-session +unity15 (it adds Super+Space as a switch key at the greeter, +unity9 of 2026-12-19), unity-greeter
25.04.1-0ubuntu1+unity1. Raw output `raw/`, scripts `measure/`, pictures `pictures/`.

## What a user has today

The greeter uses the layouts of the SYSTEM keyboard (`/etc/default/keyboard`, `00-keyboard.conf`), not the user's own.

- System keyboard gb, the user's layouts us and ru: the greeter has gb only and no key changes anything
  (`raw/greeter-g1.txt`, `raw/lock-k1.txt`).
- System keyboard us,ru with a switch key: both layouts are there and the keys switch, but nothing shows which one is
  active (UNITY-20261223-014, rows 23 and 24). A password typed in the wrong layout looks like a wrong password.

The greeter has an indicator for this, `~layout`, which is not in Ubuntu's default list
(`/usr/share/lightdm/lightdm-gtk-greeter.conf.d/01_ubuntu.conf`).

## The fault: in Ubuntu's build `~layout` throws the other layouts away

One run per cell, system keyboard us,ru with Alt+Shift, `~layout` added by a file in
`/etc/lightdm/lightdm-gtk-greeter.conf.d/`; keys on a virtual keyboard: Super+Space twice, Alt+Shift twice, the layout group
read after each; one picture of the panel after each.

| Build | Screen | Layouts of the greeter's X server | Do the keys switch | Name shown |
|---|---|---|---|---|
| Ubuntu's, 2.0.9-0ubuntu3.1 | login | us (ru is gone) | no, 0 of 4 presses | always "us" |
| | unlock | us (ru is gone) | no, 0 of 4 | always "us" |
| the same source with `--with-libxklavier` (test only) | login | us,ru | yes, 4 of 4 | us, ru, us, ru, us |
| | unlock | us,ru | yes, 4 of 4 | us, ru, us, ru, us |
| test build, system keyboard gb, user's layouts us and ru | login, unlock | gb | nothing to switch | "gb" |

Pictures: `pictures/ubuntu-build-panels.png` (login, then unlock; five panels each) and `pictures/test-build-panels.png`
(login us,ru; unlock us,ru; login gb; unlock gb). In every row the password typed afterwards logged in or unlocked.
Ubuntu's build also had this result in an earlier login run (`raw/greeter-h3-layout-indicator-us-ru.txt`).

**Cause** (source of 2.0.9-0ubuntu3.1 and lightdm 1.32.0). `configure` has `--with-libxklavier` ("Use libxklavier to manage
layouts (instead of LightDM API)"), off unless asked for; Ubuntu's `debian/rules` does not ask for it. Without it, selecting an
entry of the indicator calls `lightdm_set_layout()`, which replaces the X server's whole list with that one layout; and the
greeter selects the current entry itself when it draws the indicator (`update_layouts_menu_state()`, then
`layout_selected_cb()`). So the list is lost without the user touching anything. With the option the indicator reads the
server's list and only changes the active group.

**Repair:** one configure option and the build dependency libxklavier-dev. No code change. It does not bring the user's own
layouts to the greeter.

Seen by the way: Ubuntu's source package does not build in 26.04 as it is: it asks for
`liblightdm-gobject-1-dev (>= 1.3.5)`, a name that liblightdm-gobject-dev only provides without a version
(`raw/build-dependency.txt`). The test build used the new name.

## unity-greeter as the greeter (for UNITY-20261226-004)

One run each, `greeter-session=unity-greeter` for the test, system keyboard gb, the user's layouts us and ru
(`raw/greeter-a2.txt`, `raw/lock-ka2.txt`, `pictures/unity-greeter-login.png`): login and unlock work; the greeter's X server
has one layout, gb, no key switches, no layout name is seen in the panel. indicator-keyboard has code for the greeter that
takes the selected user's first layout. By reading, it does not learn the user: unity-greeter puts
`UNITY_GREETER_DBUS_NAME` into D-Bus's activation environment and starts the indicator with `systemctl --user start`, which
does not take its environment from there. Not traced; it is a stage of UNITY-20261226-004.

## Known elsewhere

Launchpad and GitHub pages read on 2026-12-26: LP #1826881 (New, 2019: the greeter types with the system's layout
whatever the user's is), LP #1245137 (Confirmed, 2013: layout keys do not work in unity-greeter), LP #1606555 (Confirmed,
2016: neither greeter changes the layout by a key). In the project's tracker (github.com/Xubuntu/lightdm-gtk-greeter)
issues 19, 55, 63 and 92 concern layouts; none of the twelve titles found for "layout" names this fault, and its search was
not repeated for "libxklavier". Debian unstable has 2.0.9-6; its build options were not checked (page not readable).

## Way back

Ubuntu's package installed again, the files with the hashes they had before (`raw/testB-state-before.txt`,
`raw/testB-state-after.txt`), one login and one lock with unlock, 59 packages compared, 0 differ.

## Run and owed

Run: the tables above, one run per cell.
Void and kept: the first login and lock rows of the test build (`raw/*-VOID.txt`: the session had locked itself by idleness,
and the script read another X server than the greeter's); the first unity-greeter run (a file in `lightdm.conf.d` has no
effect, `/etc/lightdm/lightdm.conf` is read last).
Not run: the indicator's menu (no pointer in these rows); more than two layouts; variants; a fresh install; Debian's package;
whether the user's settings keep a switch key written into them after a login with a changed system keyboard
(UNITY-20261223-014, row 27).
Not reported to Debian, Ubuntu or the project: that is open.
