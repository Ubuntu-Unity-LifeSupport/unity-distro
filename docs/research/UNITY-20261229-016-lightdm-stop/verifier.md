# UNITY-20261229-016: verification of lightdm 1.32.0-6ubuntu4+unity5

Verdict: PASS

Read only, 2026-12-30: no build, no test machine, no network. Source `213bdab`, parent `6764782`.

## Checked

- **Patch.** All 12 patches apply from the built source package. The change is three checks of `stopping` in `src/seat.c`,
  nothing else. `seat_stop()` sets the flag before the sessions are ended. Both callers of the create-session signal handle
  NULL: they answer "unknown user" and return before any process starts. The third check returns FALSE, which the login screen gets
  as "session failed". Outside a stop nothing changes. Header and changelog are true.
- **Build.** The manifest names `213bdab`. The log and all 15 artifacts have the hash and size in the manifest; the two packages
  in `gate/target-test.txt` match. `debian/` in the source tar equals that of the commit.
- **Against the published +unity4.** The same 10 packages (3 of them dbgsym). Dependencies, maintainer scripts, conffiles, shlibs,
  symbols and file lists are the same; only versions and the build IDs in the dbgsym packages differ.
- **Rate.** Counted from the full log with a script of my own: 71 stops, 34 with a question open, 1 of them hung (stop 33).
  `gate/rate.txt`: 30 of 30 without a hang. `gate/restarts.txt`: 4 valid restarts, 0.2 to 0.4 s, one void and named so.
- **Late questions after the change**, counted from the full log: stops 94 to 107: 10 of 14 (none in 98, 100, 104, 105);
  111 to 114: 3 of 4 (none in 112); 115 to 120 (unity-greeter): 0 of 6; 122 and 123 (real restarts): 0 of 2.
  Never more than one in a stop, no new process, every seat "Stopped". The same log has the three hangs before the change (75 to 77).
- **Rows by keys.** The full log shows them: wrong and then right password at both login screens, lock and unlock, the second
  user's login with the first session locked and not unlocked afterwards. The three pictures show what their names say.
- **Suite.** Both logs: 286 of 286. The two trees differ in the patch only; the bus sockets were moved as the card says.
  `debian/rules` has an empty `override_dh_auto_test`.
- **Public text.** No place in the card or the PATCHES row goes beyond "Other ways to a new session during a stop were not changed".

## Findings

None holds the PASS.

1. Small. `gate/target-test.txt`, NOT TESTED: one row planned in the design was not run, and the list does not name it.
   The owner has the row; its wording needs care because the card is public.
2. Small. `gate/force-before.txt` does not say which package ran. It should name +unity4.
3. Small. "1 of 34" has no record in the card: `tests/order.py` prints 38, because it also counts 4 stops whose question was over.
4. Small. No record in the card for: "All other packages of ours as published"; the `lightdm.conf` setting "since September";
   "update-notifier had ended already" (the smoke files show only that it is absent).
5. Small. `gate/rows.txt` section 5 is prose: the LockedHint values have no output beside them. LightDM's log supports the events.
6. Small. `tests/suite.sh` does not contain the move of the bus sockets, so the script alone does not repeat the run.

## Not checked

- "Not repaired in newer versions" (1.33.1, `main`) and the state of issue 484: no network, and the card has no copy.
- With unity-greeter and in a real restart the late question never came, so the change itself is shown only with the gtk login
  screen and a stop of the service. The card says this.
