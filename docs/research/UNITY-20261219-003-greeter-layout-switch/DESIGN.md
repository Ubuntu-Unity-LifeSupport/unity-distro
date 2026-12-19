# UNITY-20261219-003 design: layout switching and visibility at the login and unlock screen

Revision 2, 2026-12-19 (after dc-round1.md: APPROVE with conditions, B alone). Revision 1 is kept below section 5 for the record. For the Design Challenger. Card: README.md.

## 5. Revision 2 (after DC round 1): B alone

**Invariant.** At lightdm-gtk-greeter, both at login and at the light-locker unlock screen:
- (a) the session's *default* switch key, Super+Space, switches layouts and types nothing;
- (b) with a single layout, Super+Space types nothing (a behaviour change from today's space);
- (c) where /etc/default/keyboard already has a `grp:` option, such as Alt+Shift from calamares, it keeps working, so
  the greeter has two switch keys. This is acceptable.

Out of scope:
- a rebound session key;
- ibus engines;
- the selected user's own layouts;
- the layout indicator (A, a separate optional task).

**Hook.** `greeter-setup-script`, not `display-setup-script`: it runs only for greeter sessions, the unlock greeter
included, as root with DISPLAY and XAUTHORITY set. The script:

```sh
#!/bin/sh
# Make the session's default layout-switch key, Super+Space, switch layouts at the greeter too (UNITY-20261219-003).
command -v setxkbmap >/dev/null 2>&1 || exit 0
case "$(timeout 5 setxkbmap -query 2>/dev/null)" in *grp:win_space_toggle*) exit 0;; esac
timeout 5 setxkbmap -option grp:win_space_toggle >/dev/null 2>&1
exit 0
```

**Placement.** The proposal is **unity-session** (+unity9), which already ships
/usr/share/lightdm/lightdm.conf.d/50-unity.conf (`[Seat:*] user-session=unity`):
- add `greeter-setup-script=/usr/libexec/unity-session-greeter-keyboard` to that file (as implemented; the path matches unity-session-lock-fallback);
- add Depends on x11-xkb-utils.

The alternative is our lightdm (+unity3). It is generic, so the Unity-specific key fits the flavour's session package
better. The order with A's unity-session work is for C to set.

**Admin override.** An admin's own greeter-setup-script in /etc/lightdm replaces ours, because the later key wins. That
is documented and not chained. None is set today (logs/05).

**Known limits:**
- the option leaks into the session on :0 until the session resets xkb options. unity-settings-daemon does reset them
  (logs/03); this is to be re-measured with the option in place, including ibus sources;
- another X session that keeps the server defaults would inherit Super+Space switching;
- a keyboard plugged in after the greeter starts does not get the option.

**Tests.** As in dc-round1.md item 10:
- three paths (unlock, boot greeter, after logout) × two keyboard states (Russian install, plain us);
- G1, Alt+Shift, single layout;
- the session's options, with autologin on and off;
- fail and hang test copies of the script;
- 10 lock cycles;
- the unity-greeter path.

**Rejected alternatives** (dc-round1.md item 9): the greeter has no xkb-options key; an xorg.conf.d snippet;
/etc/default/keyboard through calamares or udev.

---

## Revision 1 (kept for the record)

## 1. Invariant

At lightdm-gtk-greeter (login and light-locker unlock):
- (a) the key that switches layouts in the session, Super+Space, switches layouts here too, and does not type a space;
- (b) the active layout is visible;
- (c) switching never removes a layout.

The session is unchanged. unity-settings-daemon keeps owning switching there.

## 2. Options

### A. Show the layout: rebuild lightdm-gtk-greeter with libxklavier, and add `~layout`

- **Package:** lightdm-gtk-greeter 2.0.9-0ubuntu3.1+unity1.
- **Build:** Build-Depends `libxklavier-dev` (5.4-6build1 in resolute); `--enable-libxklavier` in debian/rules. The
  xklavier path:
  - lists the server's configured groups;
  - shows the active group and follows Alt+Shift and any other group change (`xkl_state_changed_cb`);
  - switches by locking a group, instead of `lightdm_set_layout` replacing the list.
- **Configuration:** a drop-in `/usr/share/lightdm/lightdm-gtk-greeter.conf.d/02_ubuntu-unity.conf`, shipped by the
  same package, with Ubuntu's `indicators=` line plus `~layout`. This assumes the greeter reads later files over
  earlier ones per key; that has to be checked. Patching `01_ubuntu.conf` in place is the other way. It changes a file
  every Ubuntu flavour's greeter reads, but only on systems with our repository, which are Unity installs.
- **Cost:**
  - a new source package for us, so this is a first publication and needs May;
  - a packaging-only change, with no code patch, if the xklavier path builds and works as read;
  - the xklavier path is upstream code that Ubuntu has not shipped, so it is less tested.
- **Not addressed:** Super+Space still types a space.

### B. Make Super+Space switch at the greeter: `grp:win_space_toggle` on the greeter's X server

- `setxkbmap -option grp:win_space_toggle` appends to the server's options, so Alt+Shift keeps working too.
- **Where it runs.** A LightDM `display-setup-script` runs as root for each X server LightDM starts. It goes in a
  `lightdm.conf.d` drop-in from our lightdm package (+unity3), with the script in /usr/share/lightdm/.
  - Every greeter server gets the option, the unlock greeter on vt8 included.
  - The session's server :0 gets it too, at boot. unity-settings-daemon then sets the session's xkb options from its
    own settings (logs/03: the session has no options), so the session is unchanged. This has to be measured.
- **Alternative place:** calamares-settings-ubuntu writes `XKBOPTIONS="grp:win_space_toggle,grp:alt_shift_toggle"`.
  That covers new installs only, and also changes the console and other X servers. Not proposed.
- **Risks:**
  - a display-setup-script that fails blocks the greeter (LightDM treats a non-zero exit as a failure), so the script
    must always exit 0;
  - an admin's own `display-setup-script` in /etc/lightdm would override ours, or ours theirs, depending on file
    order (lightdm.conf.d in /usr/share is read before /etc);
  - Super+Space with a single layout: `grp:win_space_toggle` with one group does nothing, so no space is typed. To
    measure.

### C. Only document it (known limit)

It is cheaper, but G1 is a real failure to log in with a correct password, on the default key of the session.

## 3. Proposal

- **A and B together:** A for visibility, B for the key.
- If the DC thinks one first:
  - **B alone** fixes the measured failure (G1), but leaves Alt+Shift invisible;
  - **A alone** makes the state visible, but Super+Space still types a space.

**Target tests** (both lockers' unlock greeter, plus the login greeter after logout):
- G1 again: Super+Space, then the password, unlocks;
- the group is shown and follows Super+Space and Alt+Shift (screenshot and XkbGetState);
- the menu switches without dropping a layout;
- a single-layout system: Super+Space types nothing;
- the session's xkb options and Super+Space are unchanged;
- logout, login and poweroff;
- the unity-greeter install path (no lightdm-gtk-greeter) unaffected.

## 4. Questions for the DC

1. A, B or both? Is the first publication of lightdm-gtk-greeter justified for A, or is B, in a package we already
   carry, enough?
2. For A: patch `01_ubuntu.conf`, or a drop-in (and does a later drop-in override `indicators=`)?
3. For B: is `display-setup-script` the right hook, compared with the greeter itself setting the option, or with
   /etc/default/keyboard through calamares? How should an admin's own display-setup-script be handled?
4. Should the greeter apply the selected user's session layouts (upstream issue #92)? Proposed: no, out of scope.
