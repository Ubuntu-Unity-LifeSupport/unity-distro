# Design: applications launched through Unity outlive compiz (UNITY-20261212-022)

**Invariant to reach.** An application started from Unity's launcher, dash or quicklist, and whatever it starts in
turn, keeps running when compiz crashes and `unity7.service` restarts. It is still stopped at the end of the session,
as today.

**Facts (README, logs/01-02).** Launcher and dash launches, and everything those apps open, run in
`app.slice/unity7.service` and are killed with it: 15 of 15 application processes in two censuses. D-Bus-activated
apps and Alt+F2 commands run elsewhere and survive. Today, logout cleanup works only because the apps are in unity7's
cgroup.

## Where Unity launches (unity source, research subagent, to be checked by the DC)

| site | location |
|---|---|
| launcher icon, drag and drop | `ApplicationLauncherIcon::OpenInstanceWithUris`, launcher/ApplicationLauncherIcon.cpp 356 (`g_app_info_launch_uris` 376, `g_app_info_launch` 389, 394) |
| quicklist desktop actions | ApplicationLauncherIcon.cpp 478, through libindicator `indicator_desktop_shortcuts_nick_exec_with_context` |
| dash application results | `ApplicationStarterImp::Launch`, dash/ApplicationStarterImp.cpp 31 (`g_app_info_launch` 50) |
| volumes | launcher/VolumeLauncherIcon.cpp 345 |
| open a location in the file manager | unity-shared/GnomeFileManager.cpp 191, NemoFileManager.cpp 84 and 124 (`g_app_info_launch_default_for_uri`) |

Every site creates its context with `gdk_display_get_app_launch_context`.

## Options

### U1: Unity moves each launched app into its own scope, as GNOME and Cinnamon do

**Package.** unity, as +unity21 after A's +unity20. Plus a drop-in in unity-session.

**Changes.**
- One small helper in Unity creates the `GAppLaunchContext` and connects its `launched` signal to
  `gnome_start_systemd_scope(app_id or executable, pid, …)` from libgnome-desktop-3. That library is already a
  dependency, and the call is the one GNOME Shell uses (Cinnamon has its own copy, naming units `gnome-launched-*`).
- The result is `app-gnome-<id>-<pid>.scope` in `app.slice`. All five sites use the helper.
- No change to `unity7.service`.

**Logout cleanup.** gnome-session-common is not installed, so nothing would stop these scopes at logout. They would
outlive the session until the user manager exits, which with a reused user manager (UNITY-20261212-012) may be never.
- So unity-session ships the same drop-in GNOME's gnome-session-common ships: `app-gnome-.scope.d/50-unity-session.conf`
  with `PartOf=graphical-session.target`, `TimeoutStopSec=5s` and `CollectMode=inactive-or-failed`.
- Cleanup then works as in GNOME. The drop-in must come with the unity change, or before it.

**Known limits.**
1. **The race.** The pid is moved after the spawn, so children forked before the move stay in unity7's cgroup.
   LibreOffice is the likely case: oosplash starts soffice.bin at once. GNOME has the same window and lives with it.
   It has to be measured on a prototype.
2. **libindicator quicklist actions.** Their context must be ours. Not yet checked.
3. **Coverage.** compiz's own spawns (commands plugin, key bindings) are not covered. Unity's dash scope daemons
   already run in dbus.service.

**Change to the session.** Each launched app becomes a visible scope, as in GNOME. Resource accounting per app comes
for free.

### U1b: U1 without the race (variant for the DC)

**How.**
- Launch through `g_desktop_app_info_launch_uris_as_manager` with a `user_setup` function that runs in the child
  before exec and calls `raise(SIGSTOP)`, which is async-signal-safe.
- In the parent's pid callback: call `StartTransientUnit` (`PIDs=[pid]`), wait for the job result with a short
  timeout, then send `SIGCONT`, always, also on failure.
- The child is moved before it can fork.

**Costs.**
- More code.
- A blocking D-Bus round trip in compiz's main loop, bounded at about 1 s.
- A `user_setup` turns off GLib's posix_spawn fast path.
- `g_app_info_launch_default_for_uri` has no such hook, so the file-manager sites stay on U1.

**Package.** unity +unity21 as well.

### S1: session-level, unity-session only, no unity change

**Changes.** A unity7.service drop-in:
- `KillMode=process`: a stop or crash of unity7 signals only compiz, and the apps stay in the unit's cgroup;
- `ExecStopPost=` a small script that kills what is left in the cgroup, but only on a normal stop. It checks
  `$SERVICE_RESULT=success`, or the result is not `core-dump` / `signal` / `exit-code`, and writes `1` to
  `cgroup.kill` or SIGTERMs `cgroup.procs`.

**Sooner.** Same package as +unity5, no wait for A's unity work.

**Logout cleanup.** It works only through that script.
- At logout unity7 stops normally: SIGTERM to compiz, then the script terminates the apps.
- A manual `systemctl --user restart unity7` would also kill them, as today.

**Costs.**
- **The restarted compiz runs next to orphaned apps in the same cgroup.** systemd logs "Found left-over process …"
  on every restart. The unit's memory, CPU and task accounting includes every app. `TimeoutStopSec`, the panel and
  OOM handling see them as part of compiz.
- **The cleanup script is all the logout cleanup there is.** A failure of the script, or a SIGKILL of the user
  manager, leaves apps running after logout. With a reused user manager (UNITY-20261212-012) they would still be
  there in the next session.
- **No precedent, and no fix for the cause.** No distribution does this. LP #1632386 expired unfixed. Apps still
  belong to the window manager's unit.
- **It touches unity7.service,** so A needs a peer notice before the change.

### Rejected

- **S2: `KillMode=none`.** Deprecated, and systemd warns it is unsafe. No logout cleanup at all.
- **S3: a watcher daemon in unity-session that moves new processes out of unity7's cgroup.** It has the same race
  as U1 but from outside, and it is a new component where Unity's own launch code is the right layer (CLAUDE.md:
  existing component first).
- **S4: an environment hook in GIO (`GIO_LAUNCH_DESKTOP`) that wraps every launch in `systemd-run --scope`.**
  - That variable is a GLib test hook, not an interface.
  - compiz's environment is inherited by every app, so it would wrap all GIO launches in the session.
  - Not verified; not pursued.

## Comparison

| | U1 | U1b | S1 |
|---|---|---|---|
| apps survive a compiz crash | yes (minus the race children) | yes | yes |
| apps opened by those apps | yes: their children follow them into the scope | yes | yes |
| logout cleanup | `PartOf` drop-in from unity-session, as in GNOME | same | ExecStopPost script only |
| a reused user manager across sessions (-012) | the scopes stop with graphical-session.target | same | depends on the script |
| restarted compiz shares its cgroup with apps | no | no | yes |
| package and timing | unity +unity21 after +unity20, plus unity-session | same | unity-session, now |
| precedent | GNOME Shell, Cinnamon | none for the stop trick | none |
| touches unity7.service | no | no | yes (peer notice to A) |

**Owner's recommendation: U1, with the unity-session drop-in shipped first or together.**
- It is GNOME's and Cinnamon's mechanism with an already-linked library, and it fixes the cause: apps stop belonging
  to the window manager.
- Logout cleanup keeps working through systemd's own `PartOf`, not through a script.
- U1b only if the prototype shows the race losing real application processes, for example LibreOffice's soffice.bin.
- S1 is not recommended even as an interim. It trades the crash loss for leftover-process and logout-cleanup risks,
  and the -012 work shows how a reused user manager carries such leftovers into the next session.

## Tests a prototype would need (after APPROVE; target2, cold cycles, passive)

1. The two censuses (census.sh, census2.sh) with a compiz SEGV. Every app launched from the launcher, dash or
   quicklist survives, and so does everything it opened. Count the race leftovers in unity7's cgroup (U1).
2. Logout through Logout(1), with arms A and B as in UNITY-20261212-020:
   - no `app-gnome-*.scope` survives graphical-session.target's stop;
   - logout time unchanged;
   - no stop-sigterm timeouts.
3. A reused user manager (the -012 pattern): no app scope from the previous session in the next.
4. A compiz SEGV while locked: apps survive, and the unlock works.
5. Launching LibreOffice, xterm, mate-calc and nemo: each window opens, startup notification works, and the launcher
   shows the running app (bamf matching is unchanged by the cgroup move).
