# Design Challenger, round 1 (2026-12-20): REVISE

Option A is the right direction (B loses live reaction to a changed setting; C leaves the gap). Findings:

1. `systemd-xdg-autostart-condition` is not in the user manager's `$PATH`; a bare name fails with 203/EXEC, which
   ExecCondition counts as "false", so the entries would be skipped in every desktop. Use
   `/usr/lib/systemd/systemd-xdg-autostart-condition`; test a unit under a non-Unity desktop.
2. systemd handles no `AutostartCondition` form itself (all forms go to the missing helper). Move every entry with an
   `AutostartCondition` (GSettings, GNOME3 if/unless-session, if/unless-exists, unknown); leave
   `X-KDE-autostart-condition`. Missing from the table: `indicator-application` and `unity-fallback-mount-helper`
   (`GNOME3 unless-session gnome`). `/usr/share/gnome/autostart/libcanberra-login-sound.desktop` is read only by
   cinnamon-session.
3. Two copies of the rule already differ: directory list (cinnamon-session also reads `$XDG_DATA_DIRS/gnome/autostart`;
   systemd does not, which since UNITY-20261017-001 means such entries start nowhere), "first loadable file" versus
   "first file by name" (missing TryExec), boolean parsing (`yes/no` in systemd, GKeyFile `true/false`;
   `X-GNOME-Autostart-enabled` disabled when present and not true), Delay only in the Application phase and > 0, the
   `X-GNOME-HiddenUnderSystemd` order, the generator's environment (`XDG_CONFIG_DIRS` differs), unit-name escaping
   (`unit_name_escape`). Write the selection once, in C, and build the generator from the same source; one test set
   for both; names checked against `systemd-escape`.
4. Mixed versions: a new generator with the old cinnamon-session starts nothing; a new cinnamon-session with the old
   unity-session starts twice. Gate on a new session-file key and a versioned dependency.
5. Drop-ins from any unit directory apply to units in `generator.late`; generators run in parallel without order, so
   parse the desktop files, not the xdg generator's output; they rerun on each daemon-reload; use a drop-in name other
   than `50-unity-restart.conf`.
6. Costs of moving entries to cinnamon-session: the `unity-session.service` cgroup (TimeoutStopSec 90 s instead of
   the units' 5 s, so a child hanging at logout can hold it), journal identity, nemo-desktop back as an XSMP client,
   cinnamon-session restarting `X-GNOME-AutoRestart` apps on any exit, the `OnlyShowIn=GNOME` fallback and
   `autostart-blacklist`; the four restart drop-ins become dead code in Unity; moving entries for a 2 s delay is the
   weakest case.
7. Option B keeps UNITY-20261017-001's single launcher (cgroups, stop timeouts, restart semantics, measured
   baseline); its real weaknesses are no live reaction and `ExecStartPre=sleep` holding
   `xdg-desktop-autostart.target` open.
8. Test plan before code: unit tests over one desktop-file set (overrides, boolean spellings, Delay forms, every
   condition form, missing TryExec, HiddenUnderSystemd, escaping); on target per entry one launcher, drop-in, skipped
   in Unity, runs under another desktop; the user-copy path; live toggles; delays against graphical-session.target;
   logout timing and XSMP clients; upgrade inside a session, first login after it, mixed versions, downgrade.
