# UNITY-20261229-014: verifier's report on unity-control-center +unity8 (`57310ad`)

Verdict: PASS

Review finding: PATCH_CORRECT. review_status: REVIEWED. The rows on the test machine are the implementer's; this review did not repeat them.
The PASS is for the source and the build. Findings 1 and 2 are about the wording of two records and should be corrected before they are published.

## What was checked and how

- **Code:** the four commits `13579b7..57310ad`, read together with their callers.
  - Memory: `add.file` is NULL after every failed add, so a second try adds again and does not become an edit. It is freed once, after its last use. `continue` with no row selected leaves `saved` FALSE and goes back to the dialog.
  - Timer: removed in `dispose`, and `show_entry` does nothing on a closed page. A NULL or old file name finds no row. A reload before the timer is harmless: the row is looked up when the timer fires.
  - Headings: the same pointer gives the heading, the filter and the category of the model, so they stay equal. The empty text is not asked. The text from gettext stays valid, and both users copy it.
- **Quoted field code:** `drop_codes` was taken out of the commit, compiled alone with the address and undefined-behaviour checks, and run on 16 texts: a quote at the end, half a code, nested and mixed quotes, a code next to other characters. No bad read. Quotes are always removed in pairs.
- **Translations:** `msgfmt -c` is clean for ru and uk. The diff adds three entries to each file and touches no other. "Система" was there already. The soft hyphen in "Sharing" is the same character as in the desktop file. The words are right.
- **Catalogues:** `cats.py` run again on the .deb gives the recorded result: 124 catalogues, "System" in 103, "Personal" and "Hardware" in 2, no two equal.
- **Build:** the manifest's commit and tree are those of `57310ad`. All files in `build/` have the sha256 of the manifest. The source archive has the same content as the commit. The log shows `test-startup-entries` run: 1 test program, 1 PASS, 0 FAIL, 0 SKIP; build successful. The changelog only adds lines and covers all changes.
- **Records:** README.md, target-test.txt, the new rows of PATCHES.md, rows.txt, all six pictures, and commit `e9183118` with the rows and two pictures of its card.

## What the claims rest on

| Claim | Basis |
|---|---|
| Russian and Ukrainian headings and "Sharing" | pictures (Russian also before the change) and rows.txt. In the overview the name of Sharing is cut by the screen edge; it is complete in the Dash picture and in the row of its page |
| German, French, Hebrew | rows.txt, headings only |
| English as before | rows.txt for the headings; the picture that is named is not in the card |
| 19 pages open, the same process | rows.txt |
| Language, Printers, Software | rows.txt shows only that the overview stayed, not that the three programs started |
| Found in the Dash | picture; "Enter opens it" has no record |
| Renamed and added entry in view | one picture each, of the state afterwards |
| Page left just after "Add" | rows.txt: ten files saved, program running; 7 of 10 within 0.1 s is right |
| Quoted field code | unit test in the build |
| Search field, menu changed while open, keyboard, smoke.sh | the implementer's word only |

## Findings

1. **Medium, record.** target-test.txt says "Raw output: rows.txt", but rows.txt has nothing for the search field, the changed menu, the keyboard, Enter in the Dash, smoke.sh, or the installation and sha256 of the tested packages. Add the output, or say at these lines that they were looked at and not recorded. By reading, the change gives no reason to doubt them.
2. **Medium, record of UNITY-20261223-012 (`e9183118`).** "After Escape the file is still in the list" is not shown by that card. Its rows.txt has no list marked as taken after Escape, and the picture shows the question while it is open. "Its text was not looked at" is right. Better: "the question is shown (picture); the state after Escape was not recorded". The second new line, "a message; the list of files is the same", is right: a picture and two equal lists. The commit also corrects a comment in `crit.sh`, which its message does not name.
3. **Low, wording.** The changelog, README and PATCHES.md say that `"%u"` in quotation marks is dropped. That holds only for a word of its own. `--file="%u"` and `"%u"|cat` still reach the shell as text, as the same forms without quotation marks do.
4. **Low, inference.** That French "Matériel" comes from Ubuntu's language pack is a conclusion: it is not in our catalogue. The file it came from is not recorded. For the same reason "none of our catalogues has it" does not cover two equal headings that come from a language pack.
5. **Low, code.** The row is brought into view after a fixed 100 ms. If the new row has no place by then, on a very slow machine, the list can stop at the wrong place. Nothing is lost.

## Not tested

- From the implementer's list: a layout from right to left, Orca, the quoted field code on the page itself.
- A second try after an error while adding, and the same page with an installed program instead of a command: by reading only.
- That the page was really gone before the 100 ms timer in the ten quick runs: the times are those of the presses, not of the timer.
- Ukrainian with its language pack installed: the picture has several names in English, so the pack was probably missing.

## For the next version

- Put `mouse.py` and `s.sh` beside the scripts or name the card that has them; the scripts in `tests/` call them. `rows14.sh` describes a command `find` that it does not have.
- Bring the row into view when it gets its place, not after a fixed time.
- Inside a longer quoted text (`'a "%u" b'`) the code is removed too. Without quotation marks it was so before; a line in the unit test would fix the intended behaviour.

Note of the implementer, after this report: findings 1 and 2 are corrected, the wording of 3 in README.md and PATCHES.md (the changelog stays), and the file behind finding 4 is recorded in rows.txt.
