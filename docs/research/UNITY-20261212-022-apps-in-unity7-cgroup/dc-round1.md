# Design Challenger, round 1 (2026-12-14)

**Reviewer.** An ephemeral general-purpose subagent, read-only. It had README.md, DESIGN.md, the logs, the unity source,
the UNITY-20261212-020 mechanism, gnome-desktop 44.5 gnome-systemd.c, GNOME Shell's shell-global.c and the resolute
archive debs.

**C's questions:**
1. Is gnome_start_systemd_scope asynchronous?
2. Measure the fork race.
3. Ordering of the drop-in and U1.
4. The upgrade path.
5. Logout timing.

**VERDICT: APPROVE WITH CONDITIONS.** U1 is the right layer and mechanism. The launch-site table needed fixing, and U1b
as written must not be built.

## Findings

1. **gnome_start_systemd_scope is fully asynchronous on the caller's main loop** (gnome-systemd.c in 44.5):
   - `sd_pid_get_user_unit(getpid())` (:251) only reads /proc;
   - with no connection it uses async `g_bus_get` (:271), which adds one main-loop iteration before the send;
   - `StartTransientUnit` is an async `g_dbus_connection_call` with mode `fail`, NO_AUTO_START and 1000 ms (:109-120).
     systemd replies when the job is queued, so there is no -020-style wait.

   With Unity's existing session-bus GDBusConnection passed in, the request goes out from inside the `launched`
   emission. GNOME Shell 50.7 (shell-global.c 1176-1201) skips `pid == 0` (D-Bus activation).
2. **Launch sites.**
   - Missed: `DashView::DoFallbackActivation` (dash/DashView.cpp:1301, `gtk_show_uri_on_window`). It opens file,
     folder and URL results through GTK's own context and must become `g_app_info_launch_default_for_uri` with ours.
   - Wrong: NemoFileManager.cpp:84 is not a spawn; it builds a startup id for D-Bus Activate. The real site is :124.
   - Quicklist: libindicator passes our context into `g_app_info_launch` (indicator-desktop-shortcuts.c:647-670); the
     scope name falls back to the executable.
   - One context factory covers every site, and the `launched` signal is synchronous.
   - The internal spawns (UnitySettings.cpp:295, DBusIndicators.cpp:130) and Ctrl+Alt+T are correctly out of scope.
3. **The race.**
   - Candidates for losing processes:
     - LibreOffice;
     - Electron zygotes, Steam and scripts that fork before they exec;
     - launchers that exit at once: the scope fails and the whole tree stays, with a g_warning;
     - snaps: `snap run` moves itself into snap.*.scope, and the last move wins.
   - Threshold: U1b only if a long-lived process that owns a window or user data stays in unity7.service in ≥1 of 10
     cold launches. Short-lived helpers do not count.
4. **U1b as written is a regression.** A blocking round trip in compiz's main loop is the -020 hazard. If needed,
   SIGCONT must come from the async callback plus a guaranteed timeout.
5. **Drop-in first is harmless.** In the resolute archive only libgnome-desktop-3 and libcinnamon-desktop contain the
   function. unity-control-center, u-s-d, indicator-keyboard, eog and nemo do not import it, and libcinnamon-desktop
   names its units gnome-launched-*. To confirm on target2: `systemctl --user list-units 'app-gnome-*'`.
6. **Logout.** The scopes and unity7 stop in the same transaction from graphical-session.target, so SIGTERM arrives
   at the same point as today. 5 s against 15 s matters only for apps that save on SIGTERM. An app launched after
   the stop is queued escapes PartOf; GNOME accepts the same.
7. **Upgrade.**
   - unity does not depend on the drop-in, so unity alone gives scopes without PartOf.
   - A reused user manager may not see a new drop-in without daemon-reload.
8. **S1 was fairly rejected.**

## Conditions

1. Pass the existing session-bus GDBusConnection, keep the `pid > 0` check, and never call anything synchronous on
   the main loop.
2. Add DashView.cpp:1301 to the sites and drop NemoFileManager.cpp:84. All sites, the quicklist included, use one
   context factory.
3. Decide U1 against U1b from the race measurement. Any U1b must be fully asynchronous.
4. No app-gnome-* scope may exist without the drop-in: `unity` Depends on `unity-session (>= the drop-in version)`, or
   the drop-in ships in unity. Test that a reused user manager sees it after the upgrade without daemon-reload
   (DropInPaths and PartOf on a new scope).
5. Changelog and PATCHES say only this:
   - apps launched from the launcher, dash or quicklist after compiz runs the new code (next login) survive a compiz
     crash;
   - apps already running, and children forked before the move, are still killed;
   - snap and flatpak placement is unchanged.
6. Test LibreOffice with an unsaved document at logout, and a snap app. Keep 5 s only if LibreOffice behaves as with
   today's 15 s; otherwise use 15 s.

## Owner's race measurement (condition 3; race/, logs/03-06)

**Method.** A passive bpftrace of process forks (threads excluded) and execs (race/forks.bt), from a system unit,
without -p, with -B line. It ran over 10 cold boots of target2 (Clean-2 + live stack), each launching 7 applications
from the dash (race/launches.sh, race/boot.sh): LibreOffice Writer, Firefox (snap), xterm, mate-calc, nemo, rhythmbox
and vlc. That is 69 launches; Firefox did not launch in R1, and Thunderbird and Shotwell gave no launch in R1 and
were dropped.

**What GLib does.** It forks an intermediate, which forks the application process 1.7-9.4 ms after compiz's fork and
exits. The application process first execs gio-launch-desktop, then the program. Its pid is what `launched` reports.

**First child of the application:**
- LibreOffice: 19-110 ms. These are shell helpers of the libreoffice wrapper (dirname, sed, uname), all gone within
  about 50 ms.
- Firefox: 67-95 ms (snap-run helpers).
- The others: 300 ms or later. vlc forks nothing.

**First long-lived descendant** (alive at the end, or living at least 1 s), with logs/06-firstfork-longlived.txt
treating PID reuse and an exit seen before its fork's kretprobe:
- LibreOffice soffice.bin: 281-3300 ms;
- Firefox: 284 ms or later (and snap moves it into its own scope anyway);
- mate-calc, nemo, rhythmbox: 322 ms or later;
- xterm (bash): 2.5 s or later.

**Excluded spawns.** compiz's own glycin image-loader spawns (bwrap) are not launches and are excluded.

**Move latency** (race/movetime.sh, logs/04-movetime.txt): StartTransientUnit with PIDs=[pid] from busctl, until
/proc/PID/cgroup changes, took 14.6-37.2 ms (median 16.2 ms) over 20 runs. That is an upper bound for an in-process
async call on an existing connection.

**Verdict: U1.** In 0 of 10 cold launches per app did a long-lived process start within 240 ms of the latest
measured move. Only short-lived helpers fall into the window, and they die by themselves.

**Not measured.** Electron, Steam, and scripts that fork and exit at once: none is installed. They remain a stated limit.

## DC note on deviations (2026-12-14)

**Condition 4, packaging: CONFIRMED WITH NOTE.**
- unity gets `Breaks: unity-session (<< 49.4+unity6)` and a versioned `Recommends: unity-session (>= 49.4+unity6)`
  instead of a new hard Depends (016608fe; C's choice).
- The Breaks does the work, enforced by apt and dpkg:
  - a held old unity-session holds unity back;
  - `dpkg -i` of unity alone fails;
  - a later downgrade of unity-session is blocked.
- The versioned Recommends is a hint only.
- If unity-session is removed, there is no unity-session.target and so no Unity session for U1 to act in.
- **Required:** -022's PATCHES entry says that the drop-in is guaranteed by the Breaks, not by a Depends.

**Condition 4, "without daemon-reload": CONFIRMED WITH NOTE.**
- No postinst reload of running user managers: it would reach into every logged-in session for nothing, because U1
  runs from the next login and run-systemd-session line 39 reloads then (UNITY-20261214-008 logs/09).
- The residual is accepted. If compiz crashes and restarts between the upgrade and the next login, apps launched in
  that window get scopes without PartOf. They live until the user manager exits, or past logout with lingering on.
- **Required:** one sentence in -022's PATCHES entry or card, not in the changelog (condition 5).

**Condition 6, snap app: CONFIRMED WITH NOTE.**
- -008's systemd-run snap test covers logout only, not placement. Under systemd-run the scope exists before `snap run`,
  so snap's own move always lands last.
- Under U1, StartTransientUnit is asynchronous. It could pull the main pid back into app-gnome after snap's move and
  leave its children in snap.*.
- **Required on the U1 build:** launch Firefox (snap) from the dash ×3 and record the cgroup of the main pid and two
  children, plus `systemctl --user list-units 'app-gnome-*' 'snap.*'`.
- If the main pid ever lands in app-gnome, either amend the condition-5 wording or have U1 skip pids already in a
  snap.* scope.
