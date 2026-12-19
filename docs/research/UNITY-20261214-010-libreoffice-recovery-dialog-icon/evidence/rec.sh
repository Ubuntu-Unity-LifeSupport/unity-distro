#!/bin/bash
# rec.sh TAG - UNITY-20261214-010 on target (as mike over ssh): LibreOffice's document-recovery dialog and the launcher.
# Writer from the dash, open ~/a1214/a1214text.txt with Ctrl+O, type unsaved text, SIGTERM soffice.bin (LibreOffice
# writes recovery data), Writer from the dash again. Then, for every visible LibreOffice window: WM_CLASS, title,
# _NET_WM_PID, the process's cmdline and its BAMF_DESKTOP_FILE_HINT / GIO_LAUNCHED_DESKTOP_FILE, its unit, and bamf's
# ApplicationForXid with that application's desktop file. Screenshot to ~/a1214/rec-TAG.png. The dialog is left open.
set -u
TAG=${1:?tag}
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
unit() { sed -n 's|^0::.*/||p' /proc/$1/cgroup 2>/dev/null; }
dash() { xdotool key super; sleep 2; xdotool type --delay 80 "$1"; sleep 3; xdotool key Return; }
bamf_app() {
  local p d
  p=$(gdbus call --session --dest org.ayatana.bamf --object-path /org/ayatana/bamf/matcher \
      --method org.ayatana.bamf.matcher.ApplicationForXid "$1" 2>&1 | grep -o "'[^']*'" | tr -d "'")
  if [ -n "$p" ]; then
    d=$(gdbus call --session --dest org.ayatana.bamf --object-path "$p" --method org.ayatana.bamf.application.DesktopFile 2>&1 | grep -o "'[^']*'" | tr -d "'")
    echo "app ${p##*/} desktop '${d}'"
  else echo "no application"; fi
}
report() {
  for w in $(xdotool search --onlyvisible --class 'libreoffice|soffice' 2>/dev/null); do
    p=$(xprop -id $w _NET_WM_PID 2>/dev/null | awk '{print $3}')
    echo "   window $w '$(xdotool getwindowname $w)' WM_CLASS$(xprop -id $w WM_CLASS | cut -d= -f2) pid ${p:-?}"
    [ -n "$p" ] && echo "      process: $(tr '\0' ' ' < /proc/$p/cmdline) | unit $(unit $p) | env: $(tr '\0' '\n' < /proc/$p/environ | grep -E '^(BAMF_DESKTOP_FILE_HINT|GIO_LAUNCHED_DESKTOP_FILE)=' | tr '\n' ' ')"
    echo "      bamf: $(bamf_app $w)"
  done
  echo "   bamf running apps: $(gdbus call --session --dest org.ayatana.bamf --object-path /org/ayatana/bamf/matcher --method org.ayatana.bamf.matcher.RunningApplicationsDesktopFiles)"
}
echo "== rec $TAG $(date -u +%FT%TZ): unity $(dpkg-query -W -f='${Version}' unity), bamf $(dpkg-query -W -f='${Version}' bamfdaemon), libreoffice $(dpkg-query -W -f='${Version}' libreoffice-writer)"
dash writer; sleep 15
w=$(xdotool search --onlyvisible --class 'libreoffice-writer' | tail -1)
xdotool windowactivate --sync "$w"; sleep 1
xdotool key ctrl+o; sleep 3; xdotool type --delay 40 "$HOME/a1214/a1214text.txt"; sleep 1; xdotool key Return; sleep 8
w=$(xdotool search --onlyvisible --name 'a1214text' | tail -1)
xdotool windowactivate --sync "$w"; sleep 1; xdotool type --delay 50 "unsaved $TAG"; sleep 3
echo "-- first Writer, document open:"; report
sb=$(pgrep -u mike -x soffice.bin | head -1)
kill -TERM "$sb"; sleep 8
echo "-- after kill -TERM $sb: soffice.bin $(pgrep -u mike -x soffice.bin || echo none)"
dash writer; sleep 15
echo "-- Writer from the dash again:"; report
gnome-screenshot -f ~/a1214/rec-$TAG.png 2>/dev/null; echo "   screenshot rc=$?"
