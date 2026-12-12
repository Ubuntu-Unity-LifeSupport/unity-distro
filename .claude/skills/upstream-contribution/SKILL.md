---
name: upstream-contribution
description: Rules and checklist for sending anything out of this project to any tracker, repository, mailing list or security contact outside it - Launchpad, the Ubuntu SRU process, gitlab.com/ubuntu-unity, another project's forge - and for replies to outside people in our own tracker. Use whenever preparing a bug report, SRU, merge request, patch description or reply to upstream review - and before claiming a bug is reproduced or already fixed.
---

# Sending work upstream

Full text: `docs/CONTRIBUTING-UPSTREAM.md`. This is the operating summary.
Who drafts, where threads and drafts are kept, private security reports:
`docs/LIAISON.md`.

## Hard rules

1. **Nothing goes out without May reading the final text and agreeing.** Every
   contribution carries his name. No session and no subagent sends anything
   outward: May sends it himself. The coordinator drafts, or has the Upstream
   Liaison draft (`docs/LIAISON.md`); the task owner supplies the facts.
2. **`Signed-off-by:` is May's alone.** It signs the DCO - a legal statement.
   Never add it for an AI, and never add it for May unprompted: he adds it
   himself or directs it. If the target repository requires it and it is
   missing, the conformance verdict is `REVISE`. Mark AI involvement with a
   separate `Assisted-by: LLM <model>` trailer, unless May chose another form
   for that repository (recorded in its profile).
3. **Never write "None" or "Low" under `[Where problems could occur]`.** That
   section is an SRU rejection trigger.

## Pre-Implementation Gate: existing fixes

Run after basic issue identification and exact reproduction, before any code
change. If the evidence shows a packaging/build failure, capture that failure
first. Search outward:

1. the installed system - `apt-cache policy/showsrc/search`, `dpkg -S`,
   `dpkg -l | grep`, `ldd`, and `Task:` in the metadata (`ubuntu-unity-desktop`
   means it is part of our own flavour)
2. the package's history - `rmadison`, Launchpad changelog, `git log -- <file>`,
   all series including devel and `-proposed`
3. bug trackers, by symptom not by your theory; closed bugs often mean "done but
   never delivered"
4. delegate the broad web and tracker-API sweep to an isolated
   `package-investigator` subagent, with specific bounded queries and named
   sources. The task owner may run narrow follow-up queries to validate a
   finding, but does not pull a result-heavy search into the implementation
   context.

Use `package-forensics` and the fixed result values in
`docs/ENGINEERING-PROCESS.md`. Twenty minutes is a search budget: if the
search is incomplete, record `UNKNOWN`, not `NOT_FIXED`. Skip for our own code,
typos, formatting, and anything already searched for this exact version and
scenario in the current task.

Caught us three times in one day. Once the answer was a package already
installed on the machine we were working on, visible in a crash dump we had
dismissed.

## Before writing any code

Six steps, in order. Skipping the reproduction or existing-fix search has
already cost us twice.

1. Identify the reported issue and test the **exact** scenario from its
   description. "shutdown menu not
   working *after cancelling*" is not "shutdown menu not working".
2. Reproduce that exact scenario in a clean environment - sbuild chroot, or
   target on `Clean`.
3. Check it is not already fixed: package changelog, upstream git, development
   series, `-proposed`, bug tracker. The nux PCRE2 port existed six months
   before we looked.
4. Check nobody already filed it.
5. Record evidence: versions, steps, expected, actual, log or screenshot -
   and which boot it came from. `uptime -s`, `journalctl -b` and file dates must
   agree. On a rolled-back system a crash file can predate the login; the
   journal is the evidence for a boot, not `/var/crash`.

6. Measure every consequence you state, including the limitations you admit
   to. The first unity fix said the leftover case "costs one click"; measured,
   it restarted the machine with no dialog. Unmeasured, write it as an
   assumption.

A bug that fails to hold up is a good outcome, not a wasted afternoon.

## Deferred drafts

Finished contributions wait in `docs/upstream/<package>-<topic>/` until May is
ready to send them. For a contribution started from 2026-12-10 on, the unsent
text itself waits in the correspondence area (`docs/LIAISON.md`), not in this
repository. Before sending one that has been sitting, re-run the
reproduction and existing-fix search today: newer package version, someone
else's bug, patch drift, and whether the exact scenario still reproduces. Each
directory's `README.md` carries its own re-check list.

Send **one at a time**. A first impression forms around the weakest patch in a
batch.

## Shape of the submission

- Conversation first, patch second. Issue or bug, then the code.
- One patch, one problem. No incidental refactoring, no reformatting, and no
  renames. Do not modify unrelated existing tests; a focused test change is
  allowed when the test itself is defective or the fix requires it, and the
  evidence card must explain why. Side findings go to `docs/PATCHES.md` as
  separate candidates.
- You must be able to explain every line without AI help.
- Commit: the target repository's own form. For Debian/Ubuntu: summary under
  79 columns, blank line, body explains *why*, `(LP: #NNN)`.

## Conformance with the target repository

Code for a foreign repository is checked against that repository's own rules
before May sees it as ready, and only for a case May opened: a profile of
the repository (`~/correspondence/profiles/<host>__<owner>__<repo>.md`,
template `docs/liaison/repo-profile.md`) and the per-patch checklist
`docs/liaison/conformance-checklist.md`. The verdict is `CONFORMS`, `REVISE`
or `INCOMPLETE`. The temporary `upstream-liaison` subagent runs it
(`docs/LIAISON.md`).

## Tone

Short, specific, numeric. "Fails against 0ubuntu12, builds against 0ubuntu13 in
372 s" beats a paragraph of adjectives.

No cheerful openings, no emoji, no decorative rules, no self-praise
("comprehensive", "completely resolves"), no explaining basics to a maintainer,
no promises on the project's behalf.

Answering review: gather replies into one pass, never paste raw model output,
never argue with a rejection, never ping.

## SRU specifics

Entry condition: the fix must already be `Fix Released` in the development
series.

Four sections, headings in brackets: `[Impact]`, `[Test Plan]`,
`[Where problems could occur]`, `[Other Info]`. The test plan must be followable
by someone who does not know the package. Verification uses the `-proposed`
package only, then `verification-done-<series>`, then a seven-day minimum.

## Checklist

Run `docs/CONTRIBUTING-UPSTREAM.md` section 9 in full before sending anything.
Any "no" stops the submission.
