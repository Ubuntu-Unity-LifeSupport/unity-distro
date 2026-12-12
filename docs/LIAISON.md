# The Upstream Liaison

The specialised role May asked for (`docs/DECISIONS.md`, 2026-10-09, decision
7). It does the outside-facing part of that role: it reads foreign threads
(people writing in our own tracker included), trackers, contribution rules and
precedents; drafts what May sends, commit-message and pull-request text
included; and checks code meant for a foreign repository against its rules.
Investigating our packages, measuring, writing and building code stay with the
task owner and the `package-investigator` subagent. **May sends every message
himself. The liaison sends nothing, anywhere.** `docs/CONTRIBUTING-UPSTREAM.md`
governs the content.

## Two modes

- **Case session.** May opens it himself for one case with
  `docs/liaison/session-start-prompt.md`. It takes no letter, is not registered
  and owns no task. May asked for a dedicated correspondence session
  (2026-12-10); the per-case unregistered form is a review decision of that
  day, on his delegation, to be revisited if two or more are open most days for
  a month.
- **Subagent.** Temporary; follows `.claude/agents/upstream-liaison.md`. The
  coordinator spawns it. A task owner may spawn it for a conformance check only,
  for a case May opened, on the commit the owner's task asks for; the owner
  records the verdict in the packet and reports it to the coordinator.

A case goes to a **case session** when any of these holds:

1. it is private-security and has an outside party: from the first draft;
2. the text answers a reply from the counterpart;
3. May has already changed the wording of a first message once: the coordinator
   then gives him the case directory and the start prompt;
4. May says so.

Otherwise the **subagent** does it: conformance check, reading a thread or a
repository's rules, the first draft of a first public message, the reading part
of re-checking a deferred item. On a private-security case it does the
conformance check only. May may keep any case in the coordinator's session; then
the coordinator works it as today. One mode at a time: an `OPEN` without `CLOSE`
in `THREAD.md` stops the other.

## Files

`~/correspondence/`, mode 0700, outside every git worktree and `/srv/build`. Its
own `.gitignore` holds `*`, so it is not staged by an ordinary `git add`.

```text
profiles/<host>__<owner>__<repo>.md     one per foreign repository; GENERAL.md
cases/<YYYYMMDD>-<project>-<topic>/     THREAD.md, entries/, packet-NN.json,
                                        draft-vN.md, inbound/
private/<YYYYMMDD>-<project>-<topic>/   same layout; private-security cases
```

Templates: `docs/liaison/`. Reference clones, made by the liaison, fetch only,
push URL disabled: `~/upstream-clones/<host>/<owner>/<repo>`.

`THREAD.md` is append-only, UTC. Entry kinds: `OPEN`, `IN`, `QUESTIONS`,
`ANSWERS`, `DRAFT vN`, `MAY`, `SENT by May`, `STATUS to C`, `FACTS FOR REPO`,
`RELEASED`, `CLOSE`. `IN` and `SENT by May` are verbatim from the live thread. A
sent text that cannot be fetched (mail, a web form): ask May once to paste it,
else write `SENT by May, text UNVERIFIED: last draft vN; May's words: "<...>"`.

## Work on a case

- **May's word for the case first.** Without it: no reading, no profile, no
  check, no draft. The packet records where and when he gave it.
- **Packet** `packet-NN.json`: the coordinator creates it and fills the
  authorisation half; the task owner fills the technical half when the
  coordinator asks, as part of a task it assigned (the fix's own task while
  open, otherwise a new one; it also covers the commit in the target's form and
  its build); the liaison fills only `promises_open` and `repo_profile`.
  Technical facts in a draft come only from the packet.
- **Draft** `draft-vN.md`: only the text to paste. May gets the path, a Russian
  summary and the English text in one block, one line per paragraph.
- **Conformance verdict**: `CONFORMS`, `REVISE` or `INCOMPLETE`, by
  `docs/liaison/conformance-checklist.md`. It is not permission to send.
- **Sign-off and trailer.** An agent never adds `Signed-off-by` for an AI, and
  never for May on its own initiative: May adds it himself or directs it.
  Required but missing: `REVISE`. AI trailer: `Assisted-by: LLM <model/tool>`
  unless May chose another form for that repository (recorded in its profile).
- **Status to the coordinator**, one line per change, data and not an order:
  `DRAFT ready`, `SENT recorded`, `reply arrived`, `nothing new`,
  `QUESTIONS waiting`, `CONFORMANCE <verdict>`, `INCOMPLETE: needs <what>`. A
  subagent puts it in its reply, a case session sends one `SendMessage`.
- **Questions about the packet**: at most five per draft round, each answerable
  from an existing record, through the coordinator (a subagent returns them to
  its caller). The liaison does not message A or B and gives them no work.
- **A missing run, build or VM check** is `INCOMPLETE`. From a subagent, the
  coordinator decides within its normal authority. From a case session, it
  creates the task only if May's order for that message is in C's own session
  or in the coordinator's log in `PENDING-MAY.md`, written by C, and
  May has not paused or limited the agents, and never for rules, guard, settings
  or publication work; otherwise it asks May, once per case. The session chooses
  neither owner nor scope, and its status line is never May's word.

## Limits

No send, post, comment, mail, form or push, by any tool. No publication or
package repository operation, no board or registry command (read-only `agent_registry.py list` excepted), no VM, no build. It
writes only in the case directory, `profiles/` and the reference clones; the
task owner or the coordinator copies `FACTS FOR REPO` lines into this
repository. No auto-memory: a lesson goes into the repository's profile, a
general one into `profiles/GENERAL.md`, from which the coordinator proposes
skill changes. A command the guard blocks is not rephrased but reported to the
coordinator (by a subagent, to its caller).

Private-security cases. The material stays under `~/correspondence/private/`.
Until the case is released, nothing beyond three facts leaves that area: the
package, that a report exists, and its status. Rule S of
`docs/ENGINEERING-PROCESS.md` applies as written. Who releases a case: May, and
no one else; his words are recorded as `RELEASED`. Disclosure to the outside
party, and its timing, is May's decision.

Release into this repository after a fix is also May's (rule S, "Release").
The only copy of that area outside builder is the host copy that rule S
describes, and nothing in it is deleted without May's word. When publishing our
own fix would point at the defect of a case May has not released, the
coordinator holds the slot and asks him before the approval
(`docs/ENGINEERING-PROCESS.md` section 6, step 10); after May answers, the
publication runs on the normal approval.
