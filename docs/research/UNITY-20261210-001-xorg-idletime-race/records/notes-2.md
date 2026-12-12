# UNITY-20261210-001 (private) - notes, part 2

## 2026-12-12 17:06-17:56Z (target clock; builder +6m45s): (a) greeter and (b) long quiet run (run5, 3000 s)

Greeter on target is lightdm-gtk-greeter 2.0.9-0ubuntu3.1 (60-lightdm-gtk-greeter.conf wins over 50-unity-greeter.conf),
not unity-greeter; it uses the server screensaver (XSetScreenSaver/XForceScreenSaver strings), no IDLETIME alarm seen:
no IdleTimeBlockHandler call on Xorg :1 in 50 min. unity-greeter's own IDLETIME watch is therefore not exercised on target.

Run5 (no input, default settings): session idle at +298 s (from trace start; last activity = the unlock/chvt before),
locked and switched to vt8 by the same 2 s poll. Wakeup gaps (dix WakeupHandler): :0 305 wakes, max 59.98 s (54-60 s
while unlocked, then a 23/30/30 s pattern while locked); :1 349 wakes, max 60.17 s (about 60 s pattern). Unarmed
IDLETIME windows: 0 (32025 handler calls on :0). One alarm fire.

Target clock is 6m45s behind builder at 17:57Z (NTPSynchronized=no); timings above are relative, not affected.
Target /tmp cleaned (all run scripts, bt files, probe, outputs); no bpftrace running.

## (d) proposal material

Prototype (proto/idletime-arm-greater.diff, not in any branch): in IdleTimeBlockHandler (1) the less branch also arms
the greater bracket (`if (greater && idle < *greater) AdjustWaitForDelay(wt, *greater - idle)`); (2) the greater
branch wakes immediately whenever idle >= *greater (instead of only when a trigger is already true), so the wakeup
handler recomputes the brackets.

Cost: xorg-server is already ours in our repository (2:21.1.22-1ubuntu1.3+unity2 with dbgsym, 31 upstream commits
for 11 CVEs + LP #2163497) - not a first source release; the sbuild of +unity2 took 306 s. Tests: -006 probe on patched
Xvfb (expect 0/360 late vs 14/360), busy-loop check (wake counts / CPU on target with long.bt vs the run5 baseline),
the session idle/lock timings of run1/run4. Risk: a core X server change for every Unity user; impact found on target:
none.

## Clock (2026-12-12 18:08Z)
Target NTP had been off since 2026-12-10 14:13Z (`timedatectl set-ntp false` by mike over sudo; chrony disabled). Offset
to builder: >= 2.5 min at about 16:05Z, 6m43s at 16:52Z, 6m45s at 17:57Z. Fixed 18:00Z: set-ntp true, chronyc makestep;
NTPSynchronized=yes, chrony enabled, target = builder to the second.
Absolute (target clock) times in these records: run1-info.txt T0 epoch, run2-inputs.txt epochs, run4-cycles.txt epochs,
run5-info.txt start/end, and the "17:06-17:56Z" heading above. Relative (unaffected): every t= in the traces, the states
files (seconds from start), all gaps and intervals.
