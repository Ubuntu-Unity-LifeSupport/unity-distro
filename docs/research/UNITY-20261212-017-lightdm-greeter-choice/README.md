# UNITY-20261212-017: which LightDM greeter a Ubuntu Unity install runs

Agent A, target `target-desktop`, 2026-12-12. Outcome: **NOT_APPLICABLE** (as designed): lightdm-gtk-greeter is the
flavour's greeter since ubuntu-unity-meta 0.19; nothing to change.

## Question

UNITY-20261210-001 found lightdm-gtk-greeter, not unity-greeter, on target's greeter X server. Which package puts it
there, and which greeter should a Unity install use?

## Facts (`target-facts.txt`; target installed from the Ubuntu-Unity 26.04 ISO of 2026-04-23, live stack)

- ubuntu-unity-meta 0.19 (oracular, 2024-09-22, uploaded on behalf of the flavour lead): "Added lightdm-gtk-greeter to
  desktop. Removed unity-greeter from desktop." `ubuntu-unity-desktop` 0.29 and our 0.29+unity1 Depend on
  lightdm-gtk-greeter.
- unity-greeter is still installed because `unity` Depends on it (`debian/control`, since 2014). Nothing else needs it;
  unity-settings-daemon only Breaks old unity-greeter versions.
- `lightdm --show-config`: `greeter-session=lightdm-greeter` comes from `/etc/lightdm/lightdm.conf` (lightdm's own
  file, read last). `lightdm-greeter` is the alternative `/usr/share/xgreeters/lightdm-greeter.desktop`, which only
  lightdm-gtk-greeter provides (priority 60). Without that line the result would be the same:
  `60-lightdm-gtk-greeter.conf` is read after `50-unity-greeter.conf`.
- Running: `/usr/lib/lightdm/lightdm-greeter-session /usr/sbin/lightdm-gtk-greeter`.

So a flavour install runs the greeter the flavour chose. Only a Unity installed without the flavour's meta package
(no lightdm-gtk-greeter) gets unity-greeter.

## Consequences

- Our lock tests (light-locker locking through LightDM, UNITY-20261008-006 and later) ran against the greeter users see.
- unity-greeter's own IDLETIME watch (UNITY-20261210-001) only runs on installs without lightdm-gtk-greeter.

## Not changed

`unity`'s Depends on unity-greeter stays. Relaxing it to `unity-greeter | lightdm-greeter` would let the flavour drop
an unused greeter; it changes what upgrades keep installed and is left as a question, not a task.
