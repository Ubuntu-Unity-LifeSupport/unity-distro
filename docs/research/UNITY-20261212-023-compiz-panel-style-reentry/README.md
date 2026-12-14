# compiz crash at session start: re-entrant style update of Unity's panel style context (UNITY-20261212-023)

```yaml
task: UNITY-20261212-023
from: UNITY-20261202-001 (seen while testing gtk-nocsd 4.8-1+unity7)
package: unity 7.7.1+26.04.20260306-0ubuntu3+unity18 (live); fix planned as +unity19
security: no (C, 2026-12-13): the trigger is the session's own XSETTINGS timing, no privilege boundary
status: fixed in unity +unity19 (7731ca81), design APPROVE WITH CONDITIONS (dc-round1.md), unit tests and target trace pass; Verifier PASS (verifier-7731ca81.md)
```

## The crash

compiz dies with SIGSEGV 12-14 s after unity7.service starts. systemd restarts it once (NRestarts 1). The kernel puts the
instruction pointer at libgtk-3.so.0+0x141aea. Seen in 3 of 12 cold boots with gtk-nocsd +unity7 and 0 of 10 with
+unity6, a difference that is not significant (UNITY-20261202-001 card, "Cold-boot comparison").

Stack (GTK 3.24.52 debug symbols, matched by build-id):

```
gtk_css_animated_style_new            gtkcssanimatedstyle.c:433, type check of previous_style (inlined)
gtk_css_node_real_update_style        gtkcssnode.c:432
gtk_css_node_ensure_style
gtk_css_node_get_style
gtk_style_context_lookup_style / gtk_style_context_save_named
unity::PanelIndicatorEntryView::DrawEntryContent
unity::PanelIndicatorEntryView::Refresh
unity::PanelIndicatorEntryView::PanelIndicatorEntryView
unity::panel::PanelIndicatorsView::AddEntry
unity::indicator::Indicator::Sync / DBusIndicators::Impl::Sync   (a D-Bus reply)
```

## Mechanism

Unity draws every panel entry through one shared `GtkStyleContext`, `unity::panel::Style::style_context_`. Its root CSS
node is node N below.

1. A D-Bus indicator sync adds a panel entry. `DrawEntryContent` calls `gtk_style_context_save_named`, which brings N's
   style up to date: `gtk_css_node_real_update_style(N, …, style = N's current style S1)`.
2. Computing the new static style reaches `gtk_css_value_font_size_compute` → `gtk_css_font_size_get_default_px` →
   `gtk_settings_get_font_size` → `settings_update_font_name`. If `gtk-font-name` has not yet been taken from
   XSETTINGS, GTK takes it now and calls `g_object_notify_by_pspec` synchronously, from inside the style computation
   (GTK 3.24.52 `gtk/gtksettings.c:3705-3717`). At session start unity-settings-daemon's XSETTINGS arrive after compiz
   is up, so the first style computation after that hits this path.
3. Unity's GtkSettings handler runs at once: `unity::gtk::Setting` ("notify::gtk-font-name") → `theme::Settings::font`
   → `decoration::Style` → `panel::PanelView::ForceUpdateBackground` → `panel::Style::GetBackground` →
   `gtk_render_background`. That updates N again from inside step 1. The nested update gives N a new style, drops S1,
   and S1 is freed.
4. Step 1 resumes with its `style` argument still pointing at S1 and type-checks freed memory. When glibc has already
   reused that memory, compiz crashes. Otherwise it reads stale data silently.

The GTK-side cause, not changed by us: GTK emits a settings notification in the middle of a style computation. Nothing
goes to GTK without May.

## Evidence

- **Cores:** the 7287453 reinstall boot (UNITY-20261202-001 logs/15) and +unity7 cold boots 4 and 8. In all three the
  dereferenced `previous_style` is a free glibc chunk of size 0x2e0, at the head of the main thread's tcache bin. Its
  stale fields from +0x18 on equal those of N's current style, so it is N's previous static style. The cores and their
  analysis are kept outside this repository because they hold memory contents.
- **Passive trace:** 14 cold boots on +unity7 (target2), with bpftrace uprobes by library path on an unstripped copy of
  libgtk-3 (`.text` identical). The probes were on `gtk_css_node_real_update_style` (nesting depth per node, thread),
  `gtk_css_static_style_new_compute` and `gtk_css_static_style_dispose`, plus compiz's threads and SIGSEGV. The trace
  ran from a temporary system unit started before the display manager, and target2 was restored to Clean-2 afterwards.
  - boot 1: two nested updates of N, the stacks in step 3, then the SIGSEGV 13 ms later at the outer frame of step 1;
  - boot 14: the same nesting without a crash, with the full stack from the D-Bus sync through `settings_update_font_name`
    to the nested `real_update_style`;
  - the other 12 boots: no nesting, no crash;
  - no static style was created or disposed off the main thread in any boot.

## Existing fix (2026-12-13, delegated sweep, about 20 minutes): NOT_FIXED

- **Launchpad** (unity, compiz and gtk+3.0, all statuses; the GTK and Unity frame names above and `gtk-font-name`):
  - no bug with this mechanism;
  - LP #929967 (2012, unity 5.2): a NULL read in `panel::Style::GetStyleContext` from `PanelIndicatorEntryView::Refresh`,
    Fix Released;
  - LP #977736 (2012, unity 5.8): `PanelView::UpdateBackground` from `ForceUpdateBackground`, Expired;
  - both are older and different.
- **Possibly the same, unconfirmed:** gitlab.com/ubuntu-unity/issue-tracker#146, "Compiz crash on Ubuntu Unity 26.04
  LiveISO startup" (2026-03-05). It is open, with no backtrace and no comments.
- errors.ubuntu.com was not checked (UNKNOWN).
- **Ubuntu unity:** 7.7.1+26.04.20260306-0ubuntu3 is the newest version in every series (resolute, stonking,
  tenacious). Upstream gitlab.com/ubuntu-unity/unity/unity has no commit touching panel::Style, PanelView,
  theme::Settings, decoration::Style or gtk::Setting since 2020 (last activity 2026-04-21).
- **GTK 3.24:** there is no release after 3.24.52. The gtk-3-24 branch (head 11ba24a1, 2026-11-26) has no change since
  2025 to gtksettings.c or to the CSS node, style and style-context files. The nearest issue is GNOME/gtk#5717 (macOS,
  icon recolouring double free), which is a different mechanism.
- **Other desktops** (MATE, Cinnamon, Budgie, xfce, gnome-flashback): no report or fix of this pattern found.
- **Newer version to carry instead:** none exists.

## Fix: unity 7.7.1+26.04.20260306-0ubuntu3+unity19 (C 2026-12-13: in Unity)

Source: unity `b/UNITY-20261212-023`, on the published +unity18 cc3e71e9.
- 7013e5f5: `unity-shared/GtkUtils.h`. `gtk::Setting` no longer emits `changed` inside GTK's `notify::` handler. It
  starts one `glib::Idle` at `Priority::DEFAULT`. The idle resets itself, then emits `changed` with the value read at
  that moment. Further notifies before it runs are coalesced, and destroying the `Setting` removes the pending idle.
  The same commit adds `tests/test_gtk_setting.cpp` (X test target).
- 7731ca81: the changelog.

`gtk::Setting` is Unity's only listener to GtkSettings `notify::`, so every theme and font path (panel, decorations,
dash, FontSettings) is covered (DESIGN.md, dc-round1.md note 6).

**Build** (`build-unity19/`, `scripts/build_sbuild.py --task-id UNITY-20261212-023`, with the live nux +unity3 as
build dependencies, the same as +unity18): status successful. The compiler warnings are the same as in the +unity18 build, whichever way they are counted (708
warning lines in `.cpp`/`.h` files, 731 `file:line: warning:` lines, 705 `[-W…]` lines), and none is in GtkUtils.h,
GLibSource or the new test.

## Verification

**Unit tests** (`unit-tests/`: test-only sbuilds with unit tests enabled, never published):

| build | test-gtk-setting | test-panel-style | test-session-controller | test-session-view |
|---|---|---|---|---|
| fix 7731ca81 (u19.txt) | 5/5 | 4/4 | 20/20 | 20/20 |
| control cc3e71e9 + the new test (ctl.txt) | 2/5 | - | - | - |

On the old code three cases fail: a change delivered inside the notification, two changes in one turn delivered
twice, and a destroyed Setting still emitting. The other two cases also hold for synchronous delivery.

**Target** (logs/01-verification-unity19.txt, target2, 2026-12-13 18:33-19:21Z): +unity19 with gtk-nocsd +unity7 on
the live stack, 13 cold boots, the passive trace of the README extended as DC condition C5 asks.
- **The trigger fired in 4 boots** (4, 7, 12, 13): the GtkSettings notify from `gtk_css_value_font_size_compute`
  inside the panel's `real_update_style`, under `DrawEntryContent`, the same place as in the crash. In all 13 boots
  there was no nested update, no Unity panel code inside a style update, no SIGSEGV, and compiz was never restarted.
- **Every `panel::Style::RefreshContext`** ran later from `gtk::Setting`'s idle (`glib::Source::SourceCallback` →
  `g_main_loop_run`). None ran from a signal emission.
- **C4 and end to end, in exposed boot 13:**
  - the panel was drawn normally (logs/shots/boot13-exposed.png);
  - `gsettings set org.gnome.desktop.interface font-name` from 11 to 16 and back resized the panel clock
    (shots/font16.png against shots/font11-back.png, taken 4 s after setting it back);
  - two more `RefreshContext` calls followed from the idle, none inside a style update;
  - compiz kept running.
- target2 was restored to Clean-2 afterwards (confirmed in the guest).

Not shown here: the crash rate itself. The trigger appeared in 4 of 13 boots, but before the fix 1 of 2 exposed
traced boots crashed. The measure is the absence of re-entry, which the crash requires.
