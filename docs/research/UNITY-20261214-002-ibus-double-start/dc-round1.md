# Design Challenger, UNITY-20261214-002, round 1 (2026-12-15)

**Who.** An ephemeral subagent following `.claude/agents/design-challenger.md`. It was read-only.

**What it reviewed:** README.md, DESIGN.md and logs 00-07 of this card; UNITY-20261212-020's U5CB9 journal;
unity-settings-daemon `unity/resolute` (gsd-keyboard-manager.c, main.c); ibus `src/ibusbus.c`; unity-control-center,
indicator-keyboard, nux and unity-greeter sources.

**VERDICT: APPROVE** of I1, with the conditions below. The design holds for the double start. Some statements in
DESIGN.md were wrong or unsupported, and one activator was missed.

## Findings

1. **Nothing in u-s-d or Unity needs the activation.**
   - `maybe_start_ibus()` has one caller, `apply_input_source()` (gsd-keyboard-manager.c:1343). Super+Space reaches it
     through the `current` key.
   - For an ibus source without engines the plugin returns and is called again once ibus is up.
     `fetch_ibus_engines` runs from IBusBus "connected".
   - IBusBus (ibus `src/ibusbus.c`) watches the socket address file and connects when ibus appears, so I1 relies on
     that and not on activation.
   - indicator-keyboard and nux use IBusBus and name watches without AUTO_START. The greeter turns the keyboard plugin
     off.
2. **Missed: unity-control-center has its own `maybe_start_ibus()` with AUTO_START.** It is in
   panels/region/gnome-region-panel-input.c:554-567 and runs when the Region panel opens. It stays a way to get a
   panel-less daemon in mid-session. It is harmless at login. Record it, and either include it or leave it as a
   deliberate follow-up.
3. **ibus dying mid-session.** Today the next source switch re-activates a `--panel disable` daemon in dbus.service,
   without a candidate window. After I1 nothing restarts ibus. This is a behaviour change: state it and measure it.
   - Pre-existing: `clear_ibus()` unrefs `priv->ibus`, but IBusBus is a singleton, so the handlers are connected again
     on the next `maybe_start_ibus()`. I1 makes reconnect the only recovery path, so it must be tested.
4. **DESIGN risk (a) is mis-stated.** `is_ibus_active` comes from u-s-d's own `GTK_IM_MODULE` (line 2433). Only
   im-config's ibus mode sets it to `ibus`, so u-s-d does not activate ibus in mode none or fcitx5 today. I1 changes
   nothing for those users. The one case it touches is `GTK_IM_MODULE=ibus` set by hand with mode none.
5. **U5CB9 is not explained by I1.** The daemon left in U5CB9 (pid 3688) was the `--daemonize --xim` one, im-config's,
   which I1 keeps. The u-s-d activation and 3688's own bus traffic were 80 ms apart, and who held the name afterwards
   is not recorded. Test it directly, or measure about 30 clean cold-boot CB runs. Until then it is not resolved.
6. **I2 rejected and I3 deferred: both hold.** "im-config 1.x drops that variable" needs a source or should go.
7. **Layer and version.**
   - The layer is u-s-d, which we own and which carries GNOME 3.8 code that g-s-d removed in 326ee9f9a102.
   - The version is the next after the published +unity18. Check it against /srv/aptly/public and in-flight branches,
     not against the origin/unity/resolute changelog head (+unity5).

## Conditions

1. Correct DESIGN.md:
   - risk (a), per finding 4;
   - "the only launcher", to cover the unity-control-center activator and the decision on it;
   - the U5CB9 inference, to name the survivor.
2. Minimal diff: drop only the `g_bus_watch_name`/unwatch pair and its comment, with no new comments.
3. Before merging:
   - u-s-d builds, and `make check` passes, including test-keyboard-ibus-utils;
   - with the exec trace on target2, at least 12 lightdm-restart cycles plus cold boots show 0 ibus-daemon starts
     whose parent is dbus-daemon (baseline 6 of 12);
   - in every run `--daemonize`, ibus-ui-gtk3 and ibus-x11 run in the session scope.
4. Functional checks:
   - switching between an xkb source and an ibus engine, through the indicator and Super+Space;
   - typing at the lock screen with an ibus source;
   - ibus started after u-s-d is picked up through "connected";
   - after `kill` and `ibus-daemon -drx`, u-s-d reconnects without CRITICALs or doubled engine fetches.
5. Modes none and fcitx5 behave the same as before.
6. Logout(1) cycles end with an empty scope.
7. U5CB9: test directly by starting `ibus-daemon --replace --panel disable --xim` against a running `--daemonize`
   daemon, then logging out and checking whether the replaced one lingers. Otherwise list it as an open residual. No
   crash clients.
