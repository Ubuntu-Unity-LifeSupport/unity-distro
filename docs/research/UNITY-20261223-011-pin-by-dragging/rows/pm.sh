#!/bin/bash
# pm.sh [QUERY X Y ID] - guest: drag a program (XTerm) from the Dash to many places of the launcher; where is it pinned. Favourites are set back after each.
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
exec 9> /run/user/1000/rows.lock; flock -n 9 || { echo "NOT STARTED: another row runs"; exit 1; }
S=com.canonical.Unity.Launcher; L=~/rows/log/pm; mkdir -p $L; Q=${1:-xterm}; QX=${2:-137}; QY=${3:-418}; ID=${4:-debian-xterm.desktop}
B="$(gsettings get $S favorites)"; ok=0; bad=0
names() { gsettings get $S favorites | tr -d "[]' " | tr ',' '\n' | sed 's,application://,,' | grep -vE 'ubiquity|firefox|Software'; }
echo "$(date -u +%T) shell $(md5sum /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8)"
# NAME EXPECTED-NEIGHBOUR-BEFORE(or none) then points "x y" of the way
go() { local n=$1 want=$2; shift 2
  bash ~/rows/open.sh "$Q" > /dev/null; xdotool mousemove $QX $QY; sleep 0.5; xdotool mousedown 1; sleep 0.25; local px=$QX py=$QY
  while [ $# -ge 2 ]; do for i in $(seq 1 20); do xdotool mousemove $((px + ($1 - px) * i / 20)) $((py + ($2 - py) * i / 20)); sleep 0.025; done; px=$1; py=$2
    for i in 1 2 3 4 5; do xdotool mousemove $px $((py + i % 2)); sleep 0.15; done; shift 2; done
  gnome-screenshot -f $L/$n.png 2>/dev/null; xdotool mouseup 1; sleep 1.5
  local got; got=$(names | grep -B1 -x "$ID" | head -1); [ "$got" = "$ID" ] && { [ "$(names | head -1)" = "$ID" ] && got=first || got=none; }; [ -z "$got" ] && got=none
  if [ "$got" = "$want" ]; then ok=$((ok + 1)); r=ok; else bad=$((bad + 1)); r=WRONG; fi; echo "$n: after $got, wanted $want: $r"
  xdotool key Escape; sleep 0.3; xdotool key Escape; sleep 0.3; gsettings set $S favorites "$B"; sleep 1.3; }
if [ "$Q" = xterm ]; then
go above-files first 32 112
go files-lower org.gnome.Nautilus.desktop 32 130
go calc-upper libreoffice-writer.desktop 32 228
go calc-lower libreoffice-calc.desktop 32 250
go calc-edge libreoffice-calc.desktop 32 268
go last-lower unity://running-apps 32 368
go empty unity://running-apps 32 600
go trash none 32 767
go bfb none 32 62
go gap-then-trash none 32 228 32 767
go gap-trash-gap libreoffice-writer.desktop 32 228 32 767 32 228
go gap-then-bfb none 32 228 32 62
go out-again none 32 228 400 640
fi
if [ "$Q" = running ]; then Q=xterm
for p in mate-calc pluma; do systemd-run --user --quiet --collect --setenv=DISPLAY=$DISPLAY --setenv=XAUTHORITY=$XAUTHORITY $p; sleep 4; done
U=unity-control-center.desktop
go r-empty $U 32 650
go r-block-upper $U 32 405
go r-block-lower $U 32 490
go r-pinned libreoffice-writer.desktop 32 228
go r-block-then-empty $U 32 430 32 650
for p in mate-calc pluma; do kill $(pidof $p); done
fi
echo "right $ok, wrong $bad; $(bash ~/rows/alive.sh); crash files: $(ls /var/crash | tr '\n' ' ')"; [ "$(gsettings get $S favorites)" = "$B" ] && echo "favourites as before"; ls ~/Рабочий\ стол | tr '\n' ' '
