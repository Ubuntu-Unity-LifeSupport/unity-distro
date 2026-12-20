# UNITY-20261220-006: the end-session dialog and the session manager's close while locked

Outcome: NOT_REPRODUCED (unity 7.7.1+26.04.20260306-0ubuntu3+unity24, live).

## Question

While analysing UNITY-20261220-004 we asked whether the session manager
(cinnamon-session) can close Unity's log-out dialog while the session is
locked, in a way that disturbs Unity after the unlock.

## Findings

- Unity hides its dialog on the session manager's close only when the dialog
  is one the session manager itself asked for and is still waiting on. A
  dialog that Unity opened on its own request is not closed by the session
  manager.
- While the session is locked, the session manager does not ask Unity for a
  dialog: a log-out request made then is answered with a close at once, and
  Unity has nothing to hide.
- A dialog the session manager asked for before the screen was locked stays
  as it is while locked, also when another log-out request is made or the
  program that held up the log-out quits; after the unlock the session
  manager refreshes it and it works as usual.

So in normal use the dialog is not closed by the session manager while the
session is locked.

## Tests

On target with the live stack (unity +unity24, unity-session +unity12,
cinnamon-session 6.4.2-1+unity12): six runs of log-out requests made while
the session was locked, with and without a program holding up the log-out,
and one with the dialog already open before the lock. In every run Unity's
dialog was left untouched while locked, and Unity kept running unchanged after
the unlock. A control run with the dialog opened and closed on an unlocked
session behaved as usual.

No code change.
