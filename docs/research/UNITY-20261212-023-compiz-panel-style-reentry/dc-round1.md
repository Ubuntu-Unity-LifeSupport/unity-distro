# Design Challenger, round 1 (2026-12-13)

An ephemeral general-purpose subagent, read-only. It had README.md, DESIGN.md round 1, Unity at cc3e71e9 and GTK 3.24.52,
plus two questions from the coordinator: can a change be lost, and does any consumer rely on synchronous delivery.

VERDICT: APPROVE WITH CONDITIONS

## Conditions

None blocks the design; each must be met in the implementation or the test plan.

1. **No change may be lost.**
   - An idle that has run but was never reset leaves `glib::Source::UniquePtr` non-null, so an `if (!idle_)` check would
     drop every later change. Reset `idle_` inside the callback before `changed.emit`; that is safe because `~Source`
     clears `callback_data_->self` (UnityCore/GLibSource.cpp:33-39). Resetting before emitting also lets a listener that
     triggers a notify get a new idle.
   - Coalescing is correct, because GTK stores the value before Unity's handler runs.
   - Destroying a `Setting` with an idle pending removes the source (GLibSource.cpp:42-53), at exit too.
   - Add a test: a change, one iteration, a second change, another iteration must give two emissions.
2. **Name the priority.** `glib::Idle` defaults to `DEFAULT_IDLE` (UnityCore/GLibSource.h:177-178). Any priority keeps
   the invariant. Use `Priority::DEFAULT` or `HIGH_IDLE` to limit lag and starvation under compiz repaints; GTK's
   icon-theme "changed" uses an idle at `GTK_PRIORITY_RESIZE-2`.
3. **The gtest needs X.** `gtk_settings_get_default()` needs a GdkScreen, and nothing that needs X may go into the xless
   target (tests/CMakeLists.txt:217). Put `test_gtk_setting` in the X/Xvfb target.
4. **Check that the font reaches the panel in the boots where the trigger fired.**
   - GTK's own `gtk-font-name` handler (gtksettings.c:2146-2149) invalidates N in the middle of N's computation
     (gtkcssnode.c:726), and the outer `ensure_style` clears that (gtkcssnode.c:1022-1023). Unity's nested draw used to
     consume it.
   - After the fix nothing does, and `RefreshContext` no longer invalidates on GTK ≥ 3.11 (PanelStyle.cpp:160-167).
   - The style is probably still correct, because the first font read after the notify already returns the new value.
     That is inferred, not proven.
5. **Prove the invariant, not the absence of the race.**
   - With 2 of 14 boots exposed, 15 boots contain no exposed boot with probability (12/14)^15 ≈ 10%.
   - Count exposure directly: the `settings_update_font_name` / `settings_update_xsetting` notify while
     `real_update_style` depth > 0.
   - Add a Unity probe: `panel::Style::RefreshContext` or `GetBackground` entered while depth > 0 must be 0 in every
     boot, and `RefreshContext` must be seen later on an idle stack.
   - Stop at 3 or more exposed boots, not at a fixed 15. Keep the gsettings font change as an end-to-end check.

## Notes

6. **No other path is open for Unity code today.**
   - The only GtkSettings connection in Unity is GtkUtils.h:55.
   - GTK's other lazy-notifying getters (`enable_animations`, `dnd_drag_threshold`, gtksettings.c:3669-3699) are not
     listened to, and the fix would cover them anyway.
   - `gtk_settings_get_property` updates silently (3610). `apply_queued_setting` and `install_property` notify only on
     set or install. XSETTINGS events arrive through event dispatch.
   - GtkStyleContext "changed" is emitted synchronously for path-node contexts, but Unity has no handler for it.
   - GtkIconTheme "changed" comes from an idle. UScreen's signals come from X events.
7. **No consumer depends on synchronous delivery.**
   - Users: theme::Settings and FontSettings, then decoration::Style.
   - Downstream: PanelStyle, DecoratedWindow, DecorationsDataPool, DecorationsMenuEntry, DecorationsTitle, unityshell,
     BFBLauncherIcon, SessionButton, DashStyle, SearchBar, StaticCairoText, TextInput, UnityWindowStyle,
     UnityWindowView, TextureCache. All of them invalidate, re-layout or redraw.
   - **Dash font metrics:** text is measured with the cached `theme::Settings::font()`, which changes in the same
     emission as its signal, so measurement and re-layout stay consistent. Unity is one turn behind GTK's contexts.
   - **Startup:** the constructors read the values directly.
   - **Tests:** no test sets a GtkSettings property.
8. **A redraw in between** (a D-Bus sync or a paint before the idle) uses Unity's old textures for one turn. That is
   cosmetic, and the same window existed before.
9. **An optional extra:** a re-entry warning (LOG_WARN) in DrawEntryContent. Not needed for coverage.
10. **The rejected warm-up alternative** would leave GTK's font_size and font_family stale (gtksettings.c:3610 against
    3705-3717): one more reason to reject it.
