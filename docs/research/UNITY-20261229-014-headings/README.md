# UNITY-20261229-014: the headings of System Settings in the person's language

Status: built, not published. unity-control-center
15.04.0+23.04.20230220-0ubuntu13+unity8 (`57310ad`), on +unity7 (`13579b7`).

In a Russian session the overview had the headings "Personal", "Hardware" and
"System" and the page "Sharing" in English between Russian names.

Cause: the headings come from the package gnome-menus, which has no
translation of these three words. "Sharing" is written with a soft hyphen in
our desktop file, and no catalogue had that form.

## Change

- `shell/gnome-control-center.c`: the name of a group is looked up in our own
  catalogue. Russian and Ukrainian have all three words; "System" is there in
  103 of the 124 catalogues. Words that are missing can also come from
  Ubuntu's language packs, for example French "Matériel".
- `po/ru.po`, `po/uk.po`: "Personal", "Hardware" and "Sharing".
- Startup Applications: an entry that was added or changed is brought into
  view, also when its new name moves it far.
- Startup Applications: a field code in quotation marks (`"%u"`) that stands
  as a word of its own is dropped when a command is changed to one for the
  shell, like `%u` without them. `--file="%u"` stays as it is.

## Checked

[`gate/target-test.txt`](gate/target-test.txt), pictures in `gate/pictures/`.

## Not changed

- "Security & Privacy" belongs to the package activity-log-manager.
- The description of the page Sharing is still English in Russian.
- Two headings with the same word in some language would share one heading
  with the pages of both groups (by reading). None of our catalogues has it;
  the language packs were not looked through.
