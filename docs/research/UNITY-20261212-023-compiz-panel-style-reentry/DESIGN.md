# Design: deliver GtkSettings changes to Unity outside GTK's own call (UNITY-20261212-023)

## Invariant

No Unity code draws through a shared `GtkStyleContext` (or touches GTK styles at all) from inside a GtkSettings
notification, because GTK can emit those notifications in the middle of a style computation (README, "Mechanism").

## Where

`unity-shared/GtkUtils.h`, `unity::gtk::Setting<TYPE>`, is the only place in Unity that connects to GtkSettings
`notify::` (checked: `git grep "notify::"` over unity at cc3e71e9; the other hits are D-Bus proxies, scopes and a11y
objects). Its users:
- `theme::Settings` (`gtk-theme-name`, `gtk-font-name`) → `decoration::Style` → panel, decorations, dash;
- `FontSettings` (`gtk-xft-hintstyle`, `gtk-xft-rgba`, `gtk-xft-antialias`).

Today the notify callback emits `changed(GetSettingValue<TYPE>(name_))` synchronously, so every listener runs inside
whatever GTK call raised the notification.

## Change

`gtk::Setting` keeps a `glib::Source::UniquePtr idle_`.
- On `notify::<name>`, if no idle is pending, it starts one (`glib::Idle`, default priority). Further notifications
  before the idle runs are coalesced into it.
- When the idle runs, it clears itself and emits `changed(GetSettingValue<TYPE>(name_))`, with the value read at that
  moment, so the latest value wins.
- When a `Setting` is destroyed, the `UniquePtr` removes the pending source, so no callback reaches a destroyed object.
- `Value()` and `operator()` are unchanged and still read the setting directly.

Effect: the panel's background and entries are redrawn on the next main-loop turn after a theme or font change, not
inside GTK's call. One frame later is invisible to the user.

## Considered and not chosen

- **Guarding re-entry in `panel::Style` only**, by deferring `RefreshContext` while a draw is in progress. That covers the
  panel only: decorations and the dash draw through their own contexts from the same signals. Deferring at the single
  GtkSettings entry point covers all of them.
- **Taking a reference on the style in `DrawEntryContent`.** The freed object belongs to GTK's internal node; Unity
  cannot hold it.
- **Changing GTK** (`settings_update_font_name` notifying during a computation): upstream, May's decision; noted in the
  card.
- **Reading `gtk-font-name` once early** to "warm" GTK's lazy update: it depends on XSETTINGS arriving first, which is
  exactly what does not hold at session start.

## Risks

- A listener that relied on `changed` being synchronous with GTK's property change. The users above only redraw, or set
  cairo font options and Unity properties, so a turn later is harmless.
- Tests that set a GtkSettings property and check a listener at once. The gtk::Setting users have no unit tests
  (`tests/`: none for ThemeSettings, FontSettings or GtkUtils), so none break.

## Tests

- **New gtest `tests/test_gtk_setting.cpp`** (xless where possible):
  - setting `gtk-font-name` (or `gtk-theme-name`) through `g_object_set` does not emit `changed` synchronously;
  - after one main-loop iteration, `changed` is emitted once with the new value;
  - two sets before the idle give one emission with the last value;
  - destroying the `Setting` with an idle pending emits nothing and does not crash.
  - Run in a test-only build, like UNITY-20261212-003's `unit-tests/`.
- **Target, passive:** the same trace as in the README on +unity19 (+ gtk-nocsd +unity7). Expected (the number of boots is set by C5 below:
  until at least 3 boots where the trigger fired):
  - no nested `real_update_style` on the panel node;
  - no crash;
  - the font and theme reach the panel. A screenshot after login, and `gsettings set org.gnome.desktop.interface
    font-name` during a session (ordinary use), redraws the panel with the new font.
- **Regression:** the UNITY-20261212-003 session tests (built in the same test-only build) still pass.

## Round 1 conditions (dc-round1.md, APPROVE WITH CONDITIONS), taken as follows

- **C1:** the idle callback resets `idle_` before emitting. The "pending" test is `!idle_`. A new test covers a change,
  an iteration, a second change and an iteration, which must give two emissions.
- **C2:** the idle runs at `glib::Source::Priority::DEFAULT`.
- **C3:** `test_gtk_setting` goes into the X (Xvfb) test target and runs in the test-only build.
- **C4:** the font check on the target is read in boots where the trigger fired (C5's exposure count > 0).
- **C5:** the target trace counts exposure directly. That means the GtkSettings notify from `settings_update_font_name`
  while `real_update_style` depth > 0 on the main thread, plus `panel::Style::RefreshContext` / `GetBackground` entered
  with depth > 0, which must be 0, and `RefreshContext` seen later. Boots continue until at least 3 exposed boots.
  The gsettings font change during a session stays as the end-to-end check.
- The optional re-entry warning (note 9) is not added: the change stays minimal.
