# UNITY-20260927-017: the page "Security & Privacy" has an English name in System Settings

## What a person sees
In a Russian session every page of System Settings has a Russian name, but one says "Security & Privacy"; in a Ukrainian session it is one of four in English. The search finds nothing for "конфиденциальность".

## Cause
The page comes with activity-log-manager. Its desktop file has no translated names and points to a catalogue `activity-log-manager` that is not installed (`raw/desktop-file.txt`) and that its source does not have either (seen, not kept).

## Change, unity-control-center +unity9
1. `6b2d82d`: where the name or description of a page is not translated, the overview looks it up in our own catalogue. Russian "Безопасность и конфиденциальность", Ukrainian "Безпека і конфіденційність". Also the description of Sharing in both, and "Appearance",
   which was marked as unsure with the word for France (on the screen only the Ukrainian name of the page changes, the Russian one was right already).
2. `cb45a04`: the cells of the overview are 100 points wide and wrap whole words only, so the first build cut the name (`pictures/1-first-build-name-cut.png`). A soft hyphen lets it be broken, as "Sharing" in the same program does; the search leaves soft hyphens out.
3. `a7f1e96`: the overview asked for its whole height. On a screen of 800 or 768 lines the published window ended at line 861 (Russian) or 819 and 807 (English), so in Russian the names in the last row could not be read and nothing scrolled. It now takes the height of the
   screen less 150 and scrolls. A name of three lines would have made that worse. 150 is measured: with 120 the window ended 14 points below the screen, because compiz leaves a gap below the panel (`raw/with-120-points.txt`).
   With several monitors the lowest one counts, wherever the window is. Otherwise a window across a low and a high monitor, one above the other, could change its height again and again (by reading; two monitors were not tested). Price: beside a low laptop screen
   the overview scrolls on a large monitor too.

## Rows on target, 2 January 2027
Source `a42a51e`, built with sbuild (`build-gate/`); published stack with unity +unity36. Before = published +unity8. System Settings was started with LANGUAGE set to the language in a Russian session.

| Row | Before | With +unity9 | Raw |
|---|---|---|---|
| Name and description, ru and uk: search "конф", title of the page | nothing found; "Security & Privacy" | found; in the language | `raw/names-before.txt`, `names-after.txt` |
| English | | the same as before | the same |
| The whole words "конфиденциальность", "конфіденційність" in the search | nothing | found | `raw/search-before.txt`, `search-after.txt` |
| "sharing" in English | found | found | the same |
| The name in the overview | | whole, three lines | pictures 2, 7, 8 |
| The window ends at line, Russian / English: 1280x800 | 861 / 819 | 799 / 799, scrolls | `raw/size-before.txt`, `size-after.txt` |
| 1366x768 | 861 / 807 | 767 / 767, scrolls | the same |
| 1440x900 | 896 / 869 | 899, scrolls / 869, does not | the same |
| 1920x1080 | 986 / 959 | 1004 / 959, neither scrolls; the Russian one is 36 higher because of the longer name | the same, picture 8 |
| With Ambiance, Russian, 1280x800 and 1366x768 | 889 and 864 | 799 and 767 | `raw/theme-before.txt`, `theme-after.txt`, `ambiance-five-starts.txt` |
| Text 1.25 times as large, Russian, 1280x800 and 1366x768 | 931, both | 799 and 767 | the same |
| Last row read after scrolling by the wheel (1280x800 ru, 1366x768 uk) and by the keyboard (1280x800 ru); still seven columns | | yes | pictures 3, 4, 7 |
| Title and button of the page: no hyphen, no box | | none | picture 5 |
| The title in the spread of all windows: no hyphen, no box | | none | picture 10 |
| Page opened from the overview and back | | the window ends at 799 again | `raw/page-and-back.txt`, picture 6 |
| Ukrainian language pack installed (2 new, 0 removed; removed again) | | it has no catalogue of this program, our words stay | `raw/ukrainian-language-pack.txt`, run with the first build and a changed catalogue |
| Installed in a session; back to +unity8 and forward | | nothing removed, `dpkg -V` silent | `raw/inst9.txt`, `back-and-forward.txt` |
| New login: programs of the session, failed units | | the same; 0 failed | `raw/smoke-before.txt`, `smoke-after.txt` |

## To know
- Pictures 2 to 5 and 7 to 10 are of the second build. It differs from the released one in the changelog and in which monitor sets the limit; with one monitor the numbers are the same. Picture 6 and all raw files with +unity9 but `ukrainian-language-pack.txt` and `with-120-points.txt` are of the released build.
- Ambiance at 1366x768: in `theme-after.txt` the window was not there yet at the moment of the look. Five more starts: there each time; once not yet at the first look, and then 24 lines higher (743).
- During the rows two other programs crashed once each, unity-panel-service and appmenu-registrar. Neither belongs to this package, the first with the published +unity8 installed; noted for tasks of their own (UNITY-20270102-002, -003). The window about a faulty system program in picture 10 came before these two; no crash file was newer than 00:36 local time then (seen, not kept), so it was about older reports.
- Opening this page and going back prints eight failed assertions of GTK into the journal, the same eight with +unity8; two more, of `gtk_widget_get_scale_factor`, were seen once with +unity9 and not again (`raw/assertions-before-and-after.txt`).
- `raw/size-before.txt` begins with a locked screen; the session was started anew before the rows, and it was in front.
- On 1280x800 and 1366x768 the icons of the group System are now below the edge until one scrolls. In Russian their names could not be read before; in English they could, at least on 1280x800 (calculated), so there the scrolling is a small loss. On 1440x900 the Russian overview scrolls by some 30 points.
- The panel and Alt+Tab still say "Security & Privacy": they read the desktop file of activity-log-manager (picture 9). The Launcher and the Dash read the same file (not looked at). The texts inside the page stay English too, they belong to that package.
- Ukrainian, as before: "Універсальний доступ" loses its last letter in the overview (picture 7); the Dash reads that name as well, and what it does with a soft hyphen is not known. "Time & Date" and "Software & Updates" are English, also with the language pack (picture 7, taken with it).

Not tested: other languages with long names; text larger than 1.25 times or scaled screens; a screen of 650 lines or less, where the program has a mode of its own (unchanged); more than one monitor; real hardware.
