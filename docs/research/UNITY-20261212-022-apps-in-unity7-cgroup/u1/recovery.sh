#!/bin/bash
# recovery.sh TAG [SIGNAL [FIRST]] - UNITY-20261212-022, C's comparison of the launcher icon of LibreOffice's document-recovery dialog,
# on target2 as mike over ssh. Launches FIRST from the dash (default "writer"; "t022text" opens the dash file result ~/t022/t022text.txt in Writer), types unsaved text, kills soffice.bin with SIGNAL (default TERM, which makes LibreOffice write
# recovery data; KILL does not, so no recovery dialog follows; not via compiz), launches Writer from the dash again, and records the recovery dialog's window: WM_CLASS, its process and
# unit, and a screenshot of the whole screen (launcher included) to ~/p1/t022u2/recovery-TAG.png. Then discards the
# recovery data through the dialog (the same two clicks a user makes) and closes Writer, so the next run starts clean.
set -u
TAG=$1; SIG=${2:-TERM}; FIRST=${3:-writer}
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
unit() { sed -n 's|^0::.*/||p' /proc/$1/cgroup 2>/dev/null; }
dash() { xdotool key super; sleep 2; xdotool type --delay 80 "$1"; sleep 3; xdotool key Return; }
echo "== recovery $TAG $(date -u +%FT%TZ): unity $(dpkg-query -W -f='${Version}' unity)"
dash "$FIRST"; sleep 15
w=$(xdotool search --onlyvisible --name 'LibreOffice Writer' | tail -1)
xdotool windowactivate --sync "$w"; sleep 1; xdotool type --delay 50 "unsaved $TAG"; sleep 3
sb=$(pgrep -u mike -x soffice.bin | head -1)
echo "   first Writer: soffice.bin $sb in $(unit $sb); window '$(xdotool getwindowname $w)'"
kill -$SIG "$sb"; sleep 8
echo "   after kill -$SIG: soffice.bin $(pgrep -u mike -x soffice.bin || echo none)"
dash writer; sleep 15
for r in $(xdotool search --onlyvisible --class 'libreoffice|soffice' 2>/dev/null); do
  n=$(xdotool getwindowname "$r"); p=$(xdotool getwindowpid "$r" 2>/dev/null)
  echo "   window $r '$n' WM_CLASS $(xprop -id $r WM_CLASS | cut -d= -f2) pid ${p:-?} unit $( [ -n "$p" ] && unit $p)"
done
gnome-screenshot -f ~/p1/t022u2/recovery-$TAG.png 2>/dev/null; echo "   screenshot rc=$?"
xdotool mousemove 849 607 click 1; sleep 3; xdotool mousemove 868 494 click 1; sleep 8
for r in $(xdotool search --onlyvisible --name 'LibreOffice' 2>/dev/null); do xdotool windowclose "$r"; done; sleep 4
pgrep -u mike -x soffice.bin > /dev/null && { pkill -u mike -x soffice.bin; sleep 3; }
echo "   cleanup: soffice.bin $(pgrep -u mike -x soffice.bin || echo none)"
