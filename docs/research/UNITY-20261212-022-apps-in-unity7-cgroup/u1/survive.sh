#!/bin/bash
# survive.sh TAG - UNITY-20261212-022 U1 test on target2 (as mike over ssh), passive: launch seven applications from the
# dash the way a user does (LibreOffice Writer, Firefox snap, xterm, mate-calc, nemo, rhythmbox, vlc; xdotool only),
# record for every new process the unit it runs in (app-gnome-*.scope, unity7.service, snap.*.scope, other), then send
# compiz an ordinary SIGSEGV and record which application processes survive the restart of unity7.service.
# Firefox placement (DC note, condition 6): every firefox process and its unit is listed.
set -u
TAG=$1
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
unit() { sed -n 's|^0::/user.slice/user-1000.slice/user@1000.service/||p' /proc/$1/cgroup 2>/dev/null | awk -F/ '{print $NF}'; }
kind() { case $1 in app-gnome-*) echo app-gnome;; unity7.service) echo unity7;; snap.*) echo snap;; *) echo other;; esac; }
snap() { ps -u mike -o pid= | tr -d ' ' | sort -n; }
LIST=/tmp/survive-$TAG.list; : > $LIST
before=$(snap)
echo "== survive $TAG $(date -u +%FT%TZ) boot $(uptime -s): compiz $cp age $(ps -o etimes= -p $cp | tr -d ' ') s; unity $(dpkg-query -W -f='${Version}' unity); unity-session $(dpkg-query -W -f='${Version}' unity-session)"
for app in writer firefox xterm mate-calc nemo rhythmbox vlc; do
  xdotool key super; sleep 2; xdotool type --delay 80 "$app"; sleep 3; xdotool key Return; sleep 12
done
sleep 8
comm -13 <(echo "$before") <(snap) | while read -r p; do
  c=$(ps -o comm= -p "$p" 2>/dev/null | tr ' ' '_') || continue
  case $c in ps|sort|comm|sed|tr|sleep|xdotool|bash|grep|pgrep|awk|bwrap|glycin-image-rs|glycin-svg|cut) continue;; esac
  u=$(unit "$p"); echo "$p $c $u $(kind "$u")" >> $LIST
done
echo "-- application processes by unit kind: $(awk '{print $4}' $LIST | sort | uniq -c | tr '\n' ';')"
echo "-- app-gnome scopes: $(systemctl --user list-units --no-legend 'app-gnome-*' | awk '{print $1}' | tr '\n' ' ')"
echo "-- processes in unity7.service (should be compiz only): $(awk '$4=="unity7" {print $2"("$1")"}' $LIST | tr '\n' ' ')"
echo "-- firefox placement:"; grep -E ' (firefox|Isolated_Web|WebExtensions|Web_Content|Socket_Process|RDD_Process|Utility_Proces|forkserver|crashhelper|Privileged_Cont)' $LIST | awk '{print $3}' | sort | uniq -c | sed 's/^/   /'
echo "-- kill -SEGV compiz $cp at $(date -u +%T)Z"
kill -SEGV "$cp"; sleep 25
echo "   unity7 $(systemctl --user show -p NRestarts -p ActiveState unity7.service | xargs); compiz now $(pgrep -u mike -x compiz | head -1)"
total=$(wc -l < $LIST); alive=0
while read -r p c u k; do kill -0 "$p" 2>/dev/null && alive=$((alive+1)) || echo "   gone: $p $c $u"; done < $LIST
echo "-- survivors: $(while read -r p c u k; do kill -0 "$p" 2>/dev/null && echo $k; done < $LIST | sort | uniq -c | tr '\n' ';') of $total processes"
for a in soffice.bin firefox xterm mate-calc nemo rhythmbox vlc; do echo "   $a: $(pgrep -u mike -x $a > /dev/null && echo running || echo GONE)"; done
cp $LIST /var/tmp/survive-$TAG.list 2>/dev/null
