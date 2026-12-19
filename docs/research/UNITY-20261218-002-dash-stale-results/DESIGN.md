# UNITY-20261218-002 design: Return must not launch a row of an older search

Revision 1, 2026-12-19. For the Design Challenger. Card: README.md (mechanism in section 2, reproduction in section
3, upstream in section 4). Base: unity +unity23 (unity/resolute a5c6572d).

## 1. Invariant

**A Return in the dash search bar activates a row that the search for the current text has delivered, or nothing.**

It must never activate a row left over from an earlier search: the home page's recent apps, or the results of the text
shown when the dash was last open.

What stays as it is:
- the upstream 300 ms rule, *when the current search has already delivered rows* (LP #1291950 / #1159775);
- +unity23's wait while the model is empty, with its 10 s deadline and its cancel conditions.

## 2. The trade-off upstream made

**The history:**
- 2011: Enter waited for the search to finish (LP #749428). A second Enter launched what was shown.
- 2013: LP #1159775 (Critical, "Hitting enter in dash has no effect until search finishes") moved the dash towards
  activating at once.
- 2015: LP #1291950 set "activate whatever exists after 300 ms".

**What that trade-off covers:**
- Its cost is this bug: whatever exists can be an older search's rows (LP #1154364, open).
- The 2013 complaint was about waiting *at all* for slow scopes, when rows of the current text were already there or
  about to be. The 300 ms rule answers that, and nothing here changes that case.

The risk to weigh is a launch that comes **"too late"**, against **"the wrong app"**:
- **Wrong app**: an unrelated program starts, perhaps one with side effects (a document reopened from recent files).
  The user has to notice it and close it.
- **Too late**: the right program starts up to the deadline after the Return. The user may have started doing something
  else, but every cancel condition from +unity23 still applies: any other key, a click, a text change, a scope
  switch, the dash hiding, or a resume.

## 3. Options

### A. Wait for the current text's search to finish whenever one is in flight

At the 300 ms mark, if the search for the current text is still in flight, keep the pending activation, whatever rows
are shown. Activate when it finishes (`OnScopeSearchFinished`), within the 10 s deadline.

- Simplest: one condition in `ActivateFirstOrWait`.
- It undoes the 300 ms rule for every slow search, including one whose current rows are already on screen (the home
  scope streams partial results before its Search reply; w4 activated those at +0.086 s while the files scope took
  0.57 s). This brings back the 2013 complaint. **Not proposed.**

### B. Activate only rows the current search has delivered (proposed)

`ScopeView` records, per `PerformSearch`, whether the results model has changed since that search started: a
`result_added` or `result_removed` after it.
- At the 300 ms mark, or at an immediate Return with no search in flight for the current text:
  - **the model changed since the current search started:** activate the first row, as upstream (partial results of
    the current text);
  - **the model has not changed:** the rows on screen are an older search's. Keep the pending activation, as +unity23
    does for an empty model, and activate on `OnScopeSearchFinished` for that text, within the 10 s deadline.
- A search with no results that flushes only removals leaves an empty model, so the current behaviour applies: nothing
  to launch.

Risks for the DC:
- **B1. A late flush of the previous search** after the new one started would count as "changed" and could still
  activate an old row. `PerformSearch` renews `search_cancellable_`; whether the daemon can still flush the cancelled
  search's rows into the shared model was not measured. If it can, B narrows the window but does not close it.
- **B2. Scopes that never flush before finishing** (the files scope in w4: 0.57 s) now wait until they finish. Only when
  no other sub-scope delivered anything first.
- **B3. Home scope versus a single scope:** the rule is per active scope view, so it is the same.

### C. A second Return activates what is shown (optional, with B)

This is the 2011 behaviour. While a Return is pending under B, a second Return activates the first row shown now,
stale or not. It gives the user a way out of "too late" when they can see what they want.
- Cost: a held Return or a fast double tap launches the old row. +unity23 already lists Return among the keys that keep
  a pending activation, so C changes that one key's meaning while pending.

### D. Dim or clear old rows when a search starts (out of scope)

This would make the state visible, but it is a UI change upstream never made, and it flickers on every keystroke. Not
proposed.

## 4. Proposal

- **B, without C.**
- **The deadline:** keep the 10 s pending deadline from +unity23, and its cancel conditions, unchanged.
- **Tests (unit, in tests/test_dashview.cpp, with the existing mock scope):**
  - stale rows plus a Return before the 300 ms mark: no activation at 300 ms, activation when the search finishes;
  - rows added after the search starts: activation at 300 ms, as before;
  - stale rows and a search that finishes empty: nothing;
  - stale rows and a text change while pending: dropped;
  - the deadline.
  - Mutations: drop the "changed since search" check (this must catch w6/w7); reset the flag on the wrong search; count
    only additions.
- **Target:**
  - repeat w6/w7 with the test-only restart (the right app, or nothing within 10 s);
  - natural warm and cold runs as in section 3 of the card (unchanged: the right app at once);
  - +unity23's d1/d2 first-search cases;
  - a lock smoke.

## 5. Questions for the DC

1. Is B's "model changed since the search started" a sound marker of rows of the current text, given B1? Should
   `ScopeView` instead compare the model's row set at search start with the rows at the 300 ms mark, so that only rows
   absent at the start count as fresh?
2. Is the 10 s deadline right for this case, where the user *can see* rows, against "too late"? A shorter deadline for
   the stale-rows case (for example 3 s) would bound "too late" more tightly, at the cost of a launch that does not
   happen.
3. Should C be included?
