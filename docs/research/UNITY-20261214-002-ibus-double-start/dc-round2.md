# Design Challenger, UNITY-20261214-002, round 2 (2026-12-15): condition 5 only

**Who.** An ephemeral subagent following `.claude/agents/design-challenger.md`. It was read-only.

**Why.** The coordinator does not waive DC conditions. Condition 5 ("modes none and fcitx5 behave the same as before")
came back after the measurements showed a difference with a stale `GTK_IM_MODULE=ibus`. C also asked for the case of a
kept ibus source to be measured (README "Kept ibus source…", logs/28-31).

**VERDICT: APPROVE. Condition 5 is met.**

**(a) No user-visible regression.**
- **Matched runs.** With a session environment that matches the mode (logs/30, 31, after a cold boot) the two versions
  are identical in every column.
- **Code argument.** The removed watch is reachable only behind `is_ibus_active` (gsd-keyboard-manager.c:1333), which
  is set only for `GTK_IM_MODULE=ibus` (line 2423). With an empty or `fcitx` value both versions run identical code.
- **Stale `ibus` on +unity18.** The kept source did not work there either (logs/28).
- **The stale rows are not a matched pair.** The code argument covers +unity19 with a stale `ibus`.
- **Residual.** A +unity18 activated panel-less daemon that survived (as once in dbus.service in the restart cycles)
  could make a kept source type, without a candidate window. +unity19 deliberately does not: mode none means no ibus.

**(b) The stale-fcitx indicator observation** belongs to UNITY-20261215-007. `is_ibus_active` is false there, so the
removed code is never reached, and indicator-keyboard is looking for fcitx. No +unity18 run is required.

**(c)** No code change.

**Required items (documentation):**
1. In README, mark the stale rows as not a matched pair and give the code argument (lines 1333, 2423).
2. In README, state the residual of (a) and that the user's fix is im-config mode ibus. Also say it in one line in the
   +unity19 changelog.
3. The missing indicator under a stale `fcitx` goes to UNITY-20261215-007 as evidence (through C).

**Owner's actions:**
- **Items 1 and 2** are in README.
- **Changelog.** The line was added in a new commit. The rebuilt debs were compared with the tested build (README
  "Changelog line").
- **Item 3** was sent to C.
