# THREAD <YYYYMMDD>-<project>-<topic>

- Target: <host/owner/repo, our own tracker, or list address>; channel: <issue | PR | mail | advisory form>
- Thread URL: <url, or "mail, not fetchable">
- Sensitivity: public | private-security
- May's word for this case: <where and when; same as packet `may_authorisation`>
- Profile: ~/correspondence/profiles/<host>__<owner>__<repo>.md
- Board tasks: <UNITY-YYYYMMDD-NNN, ...>

Append-only. Never edit or reorder an entry; a correction is a new entry that names the one it corrects. All times UTC (`date -u +'%F %H:%MZ'`). Add an entry by writing it to `entries/<UTC>-<KIND>.md` and appending that file to this one. Template: `docs/liaison/THREAD.md`; a real file holds the header above and then only entries.

Private-security cases. The material stays under `~/correspondence/private/`. Until the case is released, nothing beyond three facts leaves that area: the package, that a report exists, and its status. Rule S of `docs/ENGINEERING-PROCESS.md` applies as written. Who releases a case: May, and no one else; his words are recorded as `RELEASED`. Disclosure to the outside party, and its timing, is May's decision.

Entry kinds: `OPEN`, `IN`, `QUESTIONS`, `ANSWERS`, `DRAFT vN`, `MAY`, `SENT by May`, `STATUS to C`, `FACTS FOR REPO`, `RELEASED`, `CLOSE`. Every run, subagent or case session, starts with `OPEN` and ends with `CLOSE`.

## <UTC> OPEN <subagent | case-session> <session id or "subagent of <caller>">
Why this run was started and by whom (C, task owner, May). If the last OPEN has no CLOSE after it, say so here and tell the caller or May before doing anything else.

## <UTC> IN <who>
URL: <url>   fetched: <UTC>   file: inbound/<NN>-<who>.md
<the message verbatim, unshortened>

## <UTC> QUESTIONS round <N>
Passed on by C (a subagent returns them to its caller). At most five; one batch per draft round.
1. [packet-NN `claims[3]`] <question answerable from an existing record>

## <UTC> ANSWERS round <N>
1. <answer>, source: <path:line or record>

## <UTC> DRAFT v<N>
File: draft-v<N>.md   built from: packet-<NN>.json
Claims used: <ids>   ASSUMPTION claims used: <ids or none>
Changed since v<N-1>: <one line>

## <UTC> MAY
<his decision or edit, in his words, untranslated>

## <UTC> SENT by May
Source: <fetched from the live thread at <UTC> | pasted by May at <UTC> | text UNVERIFIED: last draft v<N>; May's words: "<...>">
Against draft v<N>: identical | <diff>
<the sent text verbatim; nothing here when UNVERIFIED>

## <UTC> STATUS to C
<exactly one: DRAFT ready | SENT recorded | reply arrived | nothing new | QUESTIONS waiting | CONFORMANCE <verdict> | INCOMPLETE: needs <what>>

## <UTC> FACTS FOR REPO
Neutral lines that the task owner or C may copy into a card, DECISIONS or PATCHES. Nothing else from this file may be copied. Test for each line: would we send this sentence to the maintainer himself? For a private-security case before release: only the three facts named above.
- <fact>

## <UTC> RELEASED
Private-security cases only. May's words, when and where he said them, and what may now be published and where.

## <UTC> CLOSE <session id or "subagent of <caller>">
State left behind: <waiting for reply | waiting for May | waiting for packet | done>. Packet fields this run filled: <promises_open, repo_profile, or none>.
