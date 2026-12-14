# UNITY-20261214-008: unity-session drop-in that stops app-gnome scopes with the session

status: built and tested (unity-session 49.4+unity6); verifier and gate next

**Origin.** This is the first publication of UNITY-20261212-022's design U1. The design and the DC approval are in
`docs/research/UNITY-20261212-022-apps-in-unity7-cgroup/`: DESIGN.md, and dc-round1.md, which gives APPROVE WITH
CONDITIONS. U1 has Unity move every application it launches into `app-gnome-<id>-<pid>.scope`, through
libgnome-desktop's `gnome_start_systemd_scope`. That is unity +unity21, a later publication of -022.

**The gap.** Transient scopes have no `PartOf=` of their own. GNOME gets `PartOf=graphical-session.target` for
`app-gnome-*.scope` from gnome-session-common's `app-gnome-.scope.d/override.conf`. The Unity stack has nothing of
the kind.

**Why not depend on gnome-session-common.** That package (50.1-0ubuntu0.2) also installs:
- Xsession.d and profile.d gnomerc scripts, which act in every session;
- `ubuntu-mimeapps.list`. Unity's XDG_CURRENT_DESKTOP contains "ubuntu", so it could change default applications;
- `gnome-portals.conf`;
- 13 gnome-session user units and targets.

So unity-session ships only the equivalent drop-in, under a name of its own: `50-unity-session.conf`, distinct from
GNOME's `override.conf`.

## Package

unity-session 49.4+unity6 (a75a02c and b738be9 on `b/UNITY-20261214-008`, on the published +unity5 b86d179). It adds
`/usr/lib/systemd/user/app-gnome-.scope.d/50-unity-session.conf`:

```
[Unit]
PartOf=graphical-session.target
CollectMode=inactive-or-failed

[Scope]
TimeoutStopSec=5s
```

These are GNOME's values. Nothing in the Unity session creates app-gnome scopes today: 0 such units were found on
the live stack (logs/10). So the drop-in changes nothing until unity +unity21.

## Facts on target2 (Clean-2 + the live stack; cold cycles)

| check | result | log |
|---|---|---|
| **Reproduction.** An `app-gnome-t008test` scope made with `systemd-run --user --scope`, as U1 will make it, through Logout(1), on +unity5 | `PartOf=` empty. The scope and its process survive the stop of graphical-session.target | logs/01 |
| Prototype in /etc, `PartOf` + 5 s | the scope stops with graphical-session.target | logs/07 |
| LibreOffice Writer with unsaved text at logout (DC condition 6): from the dash as today (unity7), and in a scope with the /etc prototype at 5 s and at 15 s | In every case Unity's end-session dialog appears ("you have open files that can be saved"), because LibreOffice's unsaved document inhibits. After the user confirms, LibreOffice exits on SIGTERM at once: unity7 with LibreOffice in 0.59 s; the scope in 0.10 s (5 s), 0.22 s (15 s) and 0.10 s (5 s, second run). No recovery data was written in any case. **5 s and 15 s behave the same, so GNOME's 5 s stays.** | logs/04, 05, 03, 06 |
| Built +unity6 installed with apt **under a running user manager** | apt does not reload user managers, so a scope made right after has no drop-in yet (PartOf empty) and outlives that logout | logs/08 |
| Next login, **same user manager** (PID 1213) | `run-systemd-session` (unity-session, line 39) runs `systemctl --user daemon-reload` at every session start. The new scope has the drop-in, PartOf and 5 s, and stops at logout | logs/09 |
| Fresh boot on +unity6 | 0 app-gnome units on the stack; no other unit picks up the drop-in; a test scope has PartOf and 5 s and stops at logout | logs/10 |
| LibreOffice with unsaved text in a scope, packaged drop-in | dialog, confirm, then the scope stopped 1.0 s later (no timeout). unity7 and graphical-session.target stopped in the same transaction | logs/11 |

**Upgrade path (DC condition 4).** The drop-in reaches a reused user manager at the next login, through
run-systemd-session's daemon-reload. U1 also takes effect only at the next login, when compiz runs the new code.

The one gap is narrow: compiz crashes after both packages are upgraded but before the next login, the restarted
compiz runs the new unity, and the scopes it creates lack PartOf until that login. It is recorded for
UNITY-20261212-022.

**Invalid run, kept.** logs/02 is an invalid first baseline. The typed text most likely went into LibreOffice's
tip-of-the-day dialog, so no inhibitor and no dialog appeared. The script now closes that dialog first.

Files: scopetest.sh, lologout.sh, logs/.
