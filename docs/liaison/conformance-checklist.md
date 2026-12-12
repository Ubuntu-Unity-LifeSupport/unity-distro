# Conformance check: <patch> against <host>/<owner>/<repo>

- Case / packet: <case dir>/packet-<NN>.json (its `may_authorisation` is filled; without it no check is run)
- Patch: <path>   sha256: <hash>
- Profile: <path>, base branch head at check time: <commit>, <UTC>
- Checked by: upstream-liaison (<subagent | case session>), <UTC>

Each item: `yes`, `no` (a finding with file:line), or `no record` (names the missing proof). The checker does not build or run anything; build and test results come from the task owner's record in the packet.

| # | Item | Result | Finding / record |
|---|---|---|---|
| 1 | Applies to their current base branch head; the owner's record shows it builds there | | |
| 2 | One problem per commit; no reformatting, no renames, no comments added to existing lines | | |
| 3 | Code style matches the surrounding file: indentation, braces, naming, logging calls | | |
| 4 | Subject and body in their form; issue reference in their form | | |
| 5 | Author is May's upstream identity; no `Signed-off-by` added by an agent on its own initiative; AI trailer is `Assisted-by: LLM <model/tool>` unless May chose another form for that repository (recorded in its profile) | | |
| 6 | Sign-off policy of the profile: if DCO is required, and the line is missing, the finding is "May adds it himself, directs it, or decides not to send" | | |
| 7 | Their tests were run and the result is in the packet; a test they require and we lack is named | | |
| 8 | Private-security case only: commit message and PR text hold nothing the packet lists as `out_of_scope` | | |

## Verdict

Exactly one of:

- `CONFORMS` - every applicable item is `yes`.
- `REVISE` - at least one `no`. With DCO required, item 6 alone gives `REVISE` with that single finding; it is cleared by May adding the line or directing it, not by a new check. The comparison after sending then expects one extra trailer and a different commit hash.
- `INCOMPLETE` - at least one `no record`, or the profile is missing or older than their base branch.

No verdict with notes. A verdict is a check result, not permission to send.

Private-security cases. The material stays under `~/correspondence/private/`. Until the case is released, nothing beyond three facts leaves that area: the package, that a report exists, and its status. Rule S of `docs/ENGINEERING-PROCESS.md` applies as written. Who releases a case: May, and no one else; his words are recorded as `RELEASED`. Disclosure to the outside party, and its timing, is May's decision.

## Findings

1. <item #, file:line, what differs from the profile, what the profile says>
