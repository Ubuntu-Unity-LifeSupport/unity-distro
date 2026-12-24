#!/bin/bash
# smoke.sh [HOST] > FILE - what a running Unity session offers its user.
#
# Lists who owns the session bus names the desktop needs (notifications,
# screen saver, session manager, indicators, Unity's own), every autostart unit
# with its state (running, ran and ended, skipped, FAILED), what the session
# manager started itself, and the failed units. It only reads.
#
# Use: about 90 s after a login (update-notifier starts 60 s late), before an
# upgrade of one of our packages and again after it and the next login:
#     scripts/smoke.sh target > before.txt; ...; scripts/smoke.sh target > after.txt
#     diff before.txt after.txt
# Without HOST it looks at this machine and must run as the session's user.
# A name that turns to "NO OWNER", or an entry that turns to "skipped", needs
# an answer before a test passes: who does this for the user now?
# (UNITY-20261223-017: a change of ours left the session without a
# notification daemon, and nothing had compared the two lists.)
if [ -n "$1" ]; then exec ssh "$1" bash -s < "$0"; fi
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/$(id -u) DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u)/bus
D=$(systemctl --user show-environment 2>/dev/null | sed -n 's/^XDG_CURRENT_DESKTOP=//p')
if [ "$(systemctl --user is-active graphical-session.target 2>/dev/null)" != active ]; then echo "smoke.sh: $(id -un) has no graphical session here, nothing to list" >&2; exit 2; fi
case ":$D:" in *:Unity:*) ;; *) echo "smoke.sh: the session is \"$D\", not Unity, nothing to list" >&2; exit 2;; esac
cmd() { tr '\0' '\n' < "/proc/$1/cmdline" 2>/dev/null | grep -vE '^/lib64/ld-linux|libgtk-nocsd'; }
ACT=$(busctl --user list --activatable --no-legend 2>/dev/null | awk '{print $1}')
owner() {   # NAME: the program that owns it, "started on demand", or NO OWNER
	local p; p=$(busctl --user call org.freedesktop.DBus / org.freedesktop.DBus GetConnectionUnixProcessID s "$1" 2>/dev/null | awk '{print $2}')
	if [ -n "$p" ]; then p=$(cmd "$p" | head -1); echo "${p##*/}"
	elif grep -qxF "$1" <<< "$ACT"; then echo "not running, started on demand"
	else echo "NO OWNER"; fi
}
echo "# bus names"
for n in org.freedesktop.Notifications org.gnome.ScreenSaver org.freedesktop.ScreenSaver org.gnome.SessionManager org.gnome.Shell \
	org.NemoDesktop org.kde.StatusNotifierWatcher org.x.StatusNotifierWatcher org.gnome.SettingsDaemon com.canonical.Unity com.canonical.Unity.Launcher \
	com.canonical.Unity.Panel.Service.Desktop com.canonical.hud org.ayatana.bamf org.a11y.Bus org.freedesktop.secrets \
	org.freedesktop.portal.Desktop org.freedesktop.impl.portal.desktop.gtk com.canonical.indicator.application com.canonical.indicator.bluetooth \
	com.canonical.indicator.datetime com.canonical.indicator.keyboard com.canonical.indicator.power \
	com.canonical.indicator.printers com.canonical.indicator.session com.canonical.indicator.sound org.ayatana.indicator.messages; do
	printf '%-46s %s\n' "$n" "$(owner "$n")"
done
echo "# autostart units"
systemctl --user list-units --all --plain --no-legend 'app-*@autostart.service' | awk '{print $1}' | sort | while read -r u; do
	s=$(systemctl --user show "$u" -p ActiveState -p Result --value | tr '\n' ' ')
	case $s in *exec-condition*) r=skipped;; active*) r=running;; failed*) r=FAILED;; *) r="ran and ended";; esac
	n=${u#app-}; printf '%-56s %s\n' "$(systemd-escape -u "${n%@autostart.service}")" "$r"
done
echo "# started by the session manager"
for p in $(cat "/sys/fs/cgroup$(systemctl --user show unity-session.service -p ControlGroup --value)/cgroup.procs" 2>/dev/null); do
	cmd "$p" | head -2 | tr '\n' ' '; echo
done | sed 's/ --.*//; s/ *$//' | sort -u
echo "# failed units"; systemctl --user --failed --plain --no-legend | awk '{print $1}'; systemctl --failed --plain --no-legend | awk '{print "system: " $1}'
# A drop-in that replaces a unit's command line repeats the packaged one and
# goes stale when that changes: ours must be the packaged line plus arguments.
echo "# command lines replaced by drop-ins"
for f in /usr/lib/systemd/user/*.service.d/*.conf; do
	o=$(sed -n 's/^ExecStart=\(..*\)/\1/p' "$f" | tail -1); [ -n "$o" ] || continue
	u=${f%/*}; u=${u%.d}; p=$(sed -n 's/^ExecStart=\(..*\)/\1/p' "$u" 2>/dev/null | tail -1)
	case "$o" in "$p"|"$p "*) [ -n "$p" ] && r=ok || r="STALE? no packaged unit";; *) r="STALE: packaged is \"$p\"";; esac
	printf '%-30s %-50s %s\n' "${u##*/}" "$o" "$r"
done
