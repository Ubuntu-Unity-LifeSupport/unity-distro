#!/bin/bash
# xcbwait.sh STEP - UNITY-20261017-002 on target2 (as mike over ssh): which X wait blocks compiz's main thread while
# the session is switched away. Passive: bpftrace uprobes on libxcb in compiz (no -p, -B line), filtered to compiz's
# main thread; nothing is written to compiz.
#   setup:   bpftrace, xdotool, mesa-utils; the uprobe targets listed (bpftrace -l)
#   away:    probes on; 10 s active, dm-tool switch-to-greeter, 60 s away, then back (loginctl activate) and
#            20 s; the probe log and a /proc/PID/maps copy for offline symbolisation
#   logout:  probes on; switched away, then org.gnome.SessionManager.Logout(1); until compiz is gone (max 90 s)
#   swgl ON|OFF: write or remove ~/.config/environment.d/90-b002-swgl.conf (LIBGL_ALWAYS_SOFTWARE=1) for the next boot
# A wait longer than 1 s is printed with its user stack (raw addresses; maps saved alongside).
set -u
B=~/b002
L=/usr/lib/x86_64-linux-gnu/libxcb.so.1
session_env() {
  local cp; cp=$(pgrep -x compiz | head -1)
  export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR|SESSION_MANAGER)=')
  export XDG_SEAT_PATH=/org/freedesktop/DisplayManager/Seat0
}
probes_on() { # $1 tag
  local cp=$1 tag=$2
  sudo nohup bpftrace -B line -e "
uprobe:$L:xcb_wait_for_reply /tid == $cp/ { @s[tid] = nsecs; @f[tid] = 1; @k = 1; @st = ustack(perf, 20); }
uprobe:$L:xcb_wait_for_reply64 /tid == $cp/ { @s[tid] = nsecs; @f[tid] = 2; @k = 2; @st = ustack(perf, 20); }
uprobe:$L:xcb_wait_for_special_event /tid == $cp/ { @s[tid] = nsecs; @f[tid] = 3; @k = 3; @st = ustack(perf, 20); printf(\"%llu enter special_event\\n\", nsecs); }
uretprobe:$L:xcb_wait_for_reply,uretprobe:$L:xcb_wait_for_reply64,uretprobe:$L:xcb_wait_for_special_event
/tid == $cp/ {
  \$d = (nsecs - @s[tid]) / 1000000;
  if (\$d > 1000) { printf(\"%llu LONG kind %d %llu ms\\n\", nsecs, @f[tid], \$d); }
  @n[@f[tid]] = count(); @s[tid] = 0;
}
interval:s:5 { \$p = @s[$cp] != 0; printf(\"%llu tick pending=%d kind=%d\\n\", nsecs, \$p, @k); if (\$p) { print(@st); } print(@n); }
" > /tmp/xcb-$tag.txt 2>&1 < /dev/null &
  for i in $(seq 60); do grep -q Attached /tmp/xcb-$tag.txt 2>/dev/null && break; sleep 0.5; done
  echo "  bpftrace: $(head -1 /tmp/xcb-$tag.txt)"
  cp /proc/$cp/maps /tmp/xcb-$tag.maps
}
# Xorg side (display :0's server): which client is put to sleep or ignored, and when the VT leaves and enters.
# IgnoreClient/AttendClient/ClientSleep/ClientWakeup are the server's own entry points for deferring a client; the
# client's index (ClientPtr->index, the first int) and a short server stack are printed.
xorg_probes_on() { # $1 Xorg pid, $2 tag
  local X=/usr/lib/xorg/Xorg xo=$1 tag=$2
  sudo nohup bpftrace -B line -e "
uprobe:$X:xf86VTLeave /pid == $xo/ { printf(\"%llu VTLeave\\n\", nsecs); }
uprobe:$X:xf86VTEnter /pid == $xo/ { printf(\"%llu VTEnter\\n\", nsecs); }
uprobe:$X:IgnoreClient,uprobe:$X:ClientSleep /pid == $xo/ { printf(\"%llu %s client %d\\n%s\\n\", nsecs, probe, *(int32 *)arg0, ustack(perf, 10)); }
uprobe:$X:AttendClient,uprobe:$X:ClientWakeup /pid == $xo/ { printf(\"%llu %s client %d\\n\", nsecs, probe, *(int32 *)arg0); }
" > /tmp/xorg-$tag.txt 2>&1 < /dev/null &
  for i in $(seq 60); do grep -q Attached /tmp/xorg-$tag.txt 2>/dev/null && break; sleep 0.5; done
  echo "  bpftrace (Xorg $xo): $(grep -m1 Attached /tmp/xorg-$tag.txt)"
}
probes_off() { sudo pkill -x bpftrace; sleep 1; }
mark() {
  local xo; xo=$(pgrep -x Xorg | head -1)
  echo "  [$(cut -d' ' -f1 /proc/uptime) s since boot] $1; session active: $(loginctl show-session "$SID" -p Active --value); compiz main syscall: $(sudo cut -d' ' -f1,3,4 /proc/$CP/task/$CP/syscall 2>/dev/null)"
  for x in $(pgrep -x Xorg); do
    echo "    Xorg $x ($(tr '\0' ' ' < /proc/$x/cmdline | grep -oE ':[0-9]+ ' | head -1)vt $(tr '\0' ' ' < /proc/$x/cmdline | grep -oE 'vt[0-9]+')): state $(sed 's/.*) //' /proc/$x/stat | cut -d' ' -f1), wchan $(cat /proc/$x/wchan), syscall $(sudo cut -d' ' -f1 /proc/$x/syscall), ticks $(sed 's/.*) //' /proc/$x/stat | awk '{print $12+$13}')"
  done
  echo "    xdpyinfo on $DISPLAY within 3 s: $(timeout 3 xdpyinfo > /dev/null 2>&1; r=$?; [ $r = 0 ] && echo answered || echo "no answer (rc $r)")"
}
case $1 in
setup)
  until ! sudo fuser /var/lib/dpkg/lock-frontend > /dev/null 2>&1; do sleep 5; done
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -q bpftrace xdotool mesa-utils > /tmp/b002-inst.log 2>&1; echo "  install rc=$?"
  dpkg-query -W bpftrace libxcb1 compiz-core libgl1-mesa-dri 2>/dev/null | sed 's/^/  /'
  sudo bpftrace -l "uprobe:$L:xcb_wait_for_*" 2>&1 | sed 's/^/  /'
  exit 0
  ;;
swgl)
  mkdir -p ~/.config/environment.d
  if [ "$2" = ON ]; then echo 'LIBGL_ALWAYS_SOFTWARE=1' > ~/.config/environment.d/90-b002-swgl.conf; else rm -f ~/.config/environment.d/90-b002-swgl.conf; fi
  echo "  swgl drop-in: $(cat ~/.config/environment.d/90-b002-swgl.conf 2>/dev/null || echo none)"
  exit 0
  ;;
esac
session_env
CP=$(pgrep -x compiz | head -1)
SID=$(loginctl show-user "$USER" -p Display --value)
tag=$1-$(date -u +%H%M%S)
echo "== $1 at $(date -u +%FT%TZ), boot $(uptime -s); compiz $CP; LIBGL_ALWAYS_SOFTWARE=$(tr '\0' '\n' < /proc/$CP/environ | sed -n 's/^LIBGL_ALWAYS_SOFTWARE=//p')"
echo "  GL: $(glxinfo -B 2>/dev/null | grep -E 'OpenGL renderer' | xargs)"
echo "  compiz maps: $(grep -oE '(vmwgfx|swrast|llvmpipe|kms_swrast|libgallium)[^ /]*' /proc/$CP/maps | sort -u | xargs)"
probes_on $CP $tag
XO=$(pgrep -x Xorg | head -1); xorg_probes_on $XO $tag
echo "  compiz's X client: $(xprop -root _NET_SUPPORTING_WM_CHECK 2>/dev/null | head -1)"
case $1 in
away)
  mark "active"; sleep 10
  dm-tool switch-to-greeter; mark "switched to the greeter"
  for i in 1 2 3 4 5 6; do sleep 10; mark "away +$((i * 10)) s"; done
  # back to the session as logind activates it after an unlock (dm-tool switch-to-user only reaches the greeter's
  # password prompt, and no password is typed here)
  sudo loginctl activate "$SID"; sleep 3; mark "session activated (loginctl activate)"
  sleep 20; mark "back +20 s"
  ;;
logout)
  dm-tool switch-to-greeter; sleep 10; mark "away"
  gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.Logout 1 > /dev/null 2>&1 &
  mark "Logout(1) sent"
  for i in $(seq 18); do sleep 5; kill -0 $CP 2>/dev/null || { echo "  compiz gone after $((i * 5)) s"; break; }; mark "+$((i * 5)) s"; done
  ;;
esac
probes_off
echo "-- probe log"; sed 's/^/  /' /tmp/xcb-$tag.txt | grep -v -E '^\s*$' | tail -80
echo "-- Xorg probe log"; sed 's/^/  /' /tmp/xorg-$tag.txt | grep -v -E '^\s*$|WARNING|~~~|expanded' | head -120
