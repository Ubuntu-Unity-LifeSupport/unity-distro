# unity-gtk4-menu: no stand-ins for action groups inserted on a widget (UNITY-20261017-007)

```yaml
task: UNITY-20261017-007
title: unity-gtk4-menu gives no stand-ins to actions of groups inserted with gtk_widget_insert_action_group
package: unity-gtk4-menu (0.14 live; 0.15 at the gate under UNITY-20261017-009)
target_series: resolute
status: DEFERRED (C, 2026-12-12) on the survey below: 4 greyed-out items in 3 applications do not justify a third
  interposed GTK symbol in every process
```

## Facts so far (agent B, 2026-10-17, from UNITY-20261013-028)

- **What the global menu can reach.** It activates only what the application exports over D-Bus: `app.*` and a
  GtkApplicationWindow's `win.*`.
  - unity-gtk4-menu 0.13 adds stand-ins in the window's action map for **class** actions
    (`gtk_widget_class_install_action`, property actions included) found on the menu's owner or its ancestors.
  - Any other prefix is left alone and logged as `<name> has a prefix the global menu cannot reach`
    (`src/unity-gtk4-menu.c`:876-889 in 0.13).
- **Papers 50.2's "Document Menu"** (`document_menu` in `shell/resources/pps-document-view.blp`) has 13 items. 11 of
  them name `doc.*` actions: Print, Sign, Open a Copy, Open With, Save As, Continuous, Dual, Odd Pages Left, Right to
  Left, Rotate, Properties. `doc` is a group Papers inserts on its document view.
  - The menu is not primary. The menu UNITY-20261013-028 makes the panel follow in the document view is the sidebar's
    `sidebar_menu` (primary, 5 app./win. items).
  - So this task does not block -028. It is about whether a second, mostly widget-scoped menu could ever be served.
  - Card: `research/UNITY-20261013-028-follow-shown-menu/README.md`, "The candidates, from Papers' source".
- **GTK 4 has no public getter for a widget's inserted groups.** The muxer is private. Activation by name works from
  the widget: `gtk_widget_activate_action_variant`. The enabled state and the parameter type do not have a public
  getter.

## Prior art: the existing-component question comes first

- Our gtk-nocsd series part (a) gave stand-ins to inserted groups by hooking `gtk_widget_insert_action_group`, and
  activated the originals with `gtk_widget_activate_action_variant` from the widget the group is on. In 44
  applications this took 10 dead items to 0 (DECISIONS 2026-09-26, "gtk-nocsd global menu gaps"; record
  `research/nocsd-gaps/`).
- That code is in our series and in upstream GTK-NoCSD main. It is not in the shipped gtk-nocsd 4.8-1+unity5, which
  has no menu code (UNITY-20261012-004, "What we ship").
- The 2026-09-26 decision said the code belongs in the gtk-nocsd parts, not duplicated in unity-gtk4-menu. Since then
  unity-gtk4-menu has become the shipped exporter (0.11-0.13). Whoever takes this task weighs the two again, with
  that change, before any design.

## Not known yet

- Which applications in the -1013-024 survey (13 GTK 4 applications) have menu items with prefixes other than app./win.
  in the menu that is chosen. The 0.13 debug log line above counts them.

## Survey with 0.14 (2026-12-12, target2, live stack; logs/03, survey.sh)

Eight GTK 4 applications whose menus named inserted groups in the 2026-09-26 nocsd-gaps survey were started in the
Unity session with the library's log. logs/02 is INVALID: the session's XDG_CURRENT_DESKTOP was not passed, so the
library stayed off. The names logged "has a prefix the global menu cannot reach" in the exported menu:

| application | menu exported | unreachable names |
|---|---|---|
| gnome-sudoku 1:49.3-1 | yes | `game-view.reset-board` |
| gnome-2048 50~alpha-2 | yes | `ui.about`, `ui.scores` |
| deja-dup 50.0-3 | yes | `restore.select-all` |
| epiphany-browser 49.2-3ubuntu1 | yes | none |
| papers 50.2-0ubuntu0.1 | yes | none (the followed menu is the sidebar's, -028) |
| dconf-editor 49.0-1, seahorse 47.0.1-3build1, gnome-taquin 3.38.1-4build1 | no menu filled in 12 s | — (not this task) |

So 4 greyed-out items in 3 applications are what the change would fix today. The price is one more GTK symbol
(`gtk_widget_insert_action_group`) interposed in every process and about 300 lines ported from `nocsd-gaps/split`.
This went to C as a scope decision before a design was written.

## Decision: DEFERRED (C, 2026-12-12)

- **The measurement:** 4 greyed-out items in 3 applications (gnome-sudoku, gnome-2048, deja-dup) on the live stack.
- **The cost:** one more GTK symbol, `gtk_widget_insert_action_group`, interposed in every process, plus about 300
  lines ported from `research/nocsd-gaps/split` (`insert-hook.c`, `groups.c`) and their tests.
- **Reopen when:** a user reports such an item, or an application turns up whose main actions sit in an inserted
  group.
- **No DECISIONS record.** Nothing is built, so none is written now. The 2026-09-26 assumption (the code belongs in
  gtk-nocsd) stays as it is until someone takes this up again; the facts against it are in
  existing-component-2026-12-12.md.
- **A separate question.** dconf-editor, seahorse and gnome-taquin exported no menu at all in 12 s. That goes to a
  backlog task through C, not into this one.
