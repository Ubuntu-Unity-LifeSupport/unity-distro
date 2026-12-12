# UNITY-20261017-007: existing-component and existing-fix check (2026-12-12)

A read-only subagent did this sweep for agent B. It ran for about 20 minutes. The owner checked the conclusions
against the card's facts.

## Existing component

- **Our gtk-nocsd** (`packages/gtk-nocsd`, every branch): no hook on `gtk_widget_insert_action_group` anywhere.
  - The only match is 4.8's own function pointer `o_gtk_widget_insert_action_group`, which adds `app`/`win` to
    popped-out AdwDialogs (`Source/GTK-NoCSD.c`:3352, 3360).
  - The live 4.8-1+unity6 has no menu code (PATCHES +unity4 to +unity6; DECISIONS 2026-10-17; UNITY-20261012-004).
- **Upstream GTK-NoCSD** (codeberg MorsMortium/GTK-NoCSD):
  - Our commit `2d99b11` (2026-10-01), "Clean exported menus and proxy class and inserted-group actions".
  - Upstream `57d7dae` (2026-10-23) made it a real interposer. On main `5e933b8` it is
    `FUNCTION(void, gtk_widget_insert_action_group, …)` at `Source/GTK-NoCSD.c`:759.
  - It is opt-in (`GTK_NOCSD_MENU=1`, "experimental") and in no tagged release: the newest tag is 4.8, `0fcd023`.
  - Upstream main also interposes `g_module_symbol` and `gtk_widget_action_set_enabled`, which are the two symbols
    unity-gtk4-menu interposes (0.15 `src/unity-gtk4-menu.c`:2377, 2421). Turning both menu exporters on would mean
    two libraries on the same symbols.
- **Our research copy:** `docs/research/nocsd-gaps/split/insert-hook.c` (55 lines), `groups.c` (247 lines) and
  `tests/groupstest.c`. They were measured in 44 applications: dead items went from 10 to 0.
  - The hook keeps the `GActionGroup*` itself, so the public GActionGroup API gives the enabled state, the parameter
    type, the state and the change signals.
  - Activation goes through `gtk_widget_activate_action_variant` from the widget the group is on.

## Existing fix upstream (GTK)

- resolute has libgtk-4-1 4.22.4+ds-0ubuntu0.2.
- Neither 4.22.4 nor main (NEWS "4.25.2, xx-xx-xxxx") has public API to list a widget's inserted groups or to query a
  muxer action: there is no `gtk_widget_get_action_group` (GTK 3 only) and no `gtk_widget_query_action`.
- NEWS from 4.22.0 to 4.25.1 adds none.
- 4.25.0 rewrote the private muxer (GtkActionTree, !10340). That is another reason to keep to public API.
- **Result: NOT_FIXED.**

## Other exporters

- appmenu-gtk-module is GTK 2/3 only, and GTK 4 has no module loading.
- vala-panel-appmenu's and KDE's importers know only `app.`/`win.`/`unity.` (DECISIONS 2026-09-24).
- No other GTK 4 exporter handles inserted groups.

## Papers

- resolute ships 50.1-0ubuntu1, and resolute-updates 50.2-0ubuntu0.1.
- Papers main `ba7f0fac` (2026-12-10) still calls `insert_action_group("doc", …)` on `PpsDocumentView`
  (`shell/src/document_view/actions.rs`:894; in 50.2 the call is at :857).
- `document_menu` still has 13 items, 11 of them `doc.*`.
- It has no other export path (`show-menubar false`, no `set_menubar`).

## Where it belongs (the owner's conclusion, for the Design Challenger)

**unity-gtk4-menu**, as an opt-in addition after 0.15, ported from the measured `nocsd-gaps/split` code.

- **Why the 2026-09-26 decision no longer holds.** That decision ("belongs in gtk-nocsd") assumed gtk-nocsd would
  ship the menu code. It does not, and taking upstream main was weighed and declined in UNITY-20261012-004.
- **Costs:**
  - one more interposed GTK symbol in every process;
  - about 300 lines plus tests;
  - a future gtk-nocsd rebase onto upstream main must keep `GTK_NOCSD_MENU` off.
- **The Papers benefit is limited.** The document menu is not primary, and 0.14's switch rule deliberately keeps it
  off the panel. The real gain is in the applications whose primary menus name inserted groups. These were found in
  the nocsd-gaps survey: Epiphany, Sudoku, 2048, Déjà Dup, dconf-editor, Seahorse and Taquin. A current measurement
  of them with 0.15 comes before the design.

## Gaps

- Which of the -1013-024 survey's GTK 4 applications log "prefix the global menu cannot reach" with 0.15 has not
  been measured.
- `gtk_widget_activate_action_variant` on 4.25's GtkActionTree has not been checked.
- vala-panel-appmenu and KDE were not re-checked live (the 2026-09-24 survey is relied on).
- GTK issues were not searched: GNOME GitLab refused automated fetches, and the GitHub mirrors were used.
