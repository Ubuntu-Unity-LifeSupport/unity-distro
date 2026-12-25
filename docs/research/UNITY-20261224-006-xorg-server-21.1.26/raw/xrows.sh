#!/bin/bash
# xrows.sh - on target, as mike, in the open unlocked Unity session: ordinary-client rows for the X server
# (UNITY-20261224-006). No crafted requests; every client is a stock tool doing what it is made for.
# Prints one "ROW name: result" line per row and keeps raw outputs in ~/x6/out.
export DISPLAY=:0 LC_ALL=C; O=~/x6/out; mkdir -p $O; cd $O || exit 1
row() { printf 'ROW %-34s %s\n' "$1:" "$2"; }
srv() { pgrep -x Xorg | head -1; }
P0=$(srv); row "server" "pid $P0, $(dpkg-query -W -f '${Version}' xserver-xorg-core), VT $(cat /sys/class/tty/tty0/active), up since $(ps -o lstart= -p $P0)"
row "session state" "LockedHint $(loginctl show-session $(loginctl list-sessions --no-legend | awk '$3=="mike" && $4=="seat0"{print $1}' | head -1) -p LockedHint --value)"

# extensions the changed code lives in
xdpyinfo > xdpyinfo.txt 2>&1
row "extensions" "$(for e in XKEYBOARD XInputExtension GLX RANDR XFIXES XVideo XTEST X-Resource Present; do grep -q "^    $e\$" xdpyinfo.txt && printf '%s ' $e || printf 'NO-%s ' $e; done)"

# xkb: dump, load back, dump again, compare
xkbcomp -w0 :0 k1.xkb 2> k1.err; xkbcomp -w0 k1.xkb :0 2> k2.err; r=$?; xkbcomp -w0 :0 k2.xkb 2> k3.err
row "xkbcomp round trip" "load rc $r; dumps $(cmp -s k1.xkb k2.xkb && echo identical || echo DIFFER) ($(wc -l < k1.xkb) lines)"
# xkb: four layouts and back
q0=$(setxkbmap -query | tr -s ' \n' ' '); xmodmap -pke > m0.txt
setxkbmap -layout us,de,fr,ru; q4=$(setxkbmap -query | awk '/layout/{print $2}'); g4=$(xkbcomp -w0 :0 - 2>/dev/null | grep -c 'name\[group')
xmodmap -pke > m4.txt
setxkbmap -layout gb,us; q1=$(setxkbmap -query | awk '/layout/{print $2}'); xmodmap -pke > m1.txt
row "setxkbmap four layouts" "set $q4 (group names in the dump: $g4); back to $q1; xmodmap before/after $(cmp -s m0.txt m1.txt && echo identical || echo DIFFER), with four layouts $(cmp -s m0.txt m4.txt && echo 'IDENTICAL (unexpected)' || echo different as expected)"

# xinput: list, a second master and its removal, disable and enable a device (passive grabs on device removal)
xinput list --short > xi0.txt 2>&1
xinput create-master x6test > xi-create.txt 2>&1; c=$?; sleep 1; n1=$(xinput list --short | grep -c 'x6test')
xinput remove-master "x6test pointer" > xi-remove.txt 2>&1; rm=$?; sleep 1; n2=$(xinput list --short | grep -c 'x6test')
dev=$(xinput list --id-only "VirtualBox mouse integration" 2>/dev/null)
xinput disable $dev 2> xi-dis.txt; d1=$(xinput list-props $dev | awk -F: '/Device Enabled/{print $2+0}'); sleep 1
xinput enable $dev 2> xi-en.txt; d2=$(xinput list-props $dev | awk -F: '/Device Enabled/{print $2+0}')
xinput list --short > xi1.txt 2>&1
row "xinput master add/remove" "create rc $c ($n1 devices named x6test), remove rc $rm ($n2 left)"
row "xinput disable/enable" "device $dev enabled $d1 then $d2; device list before/after $(cmp -s xi0.txt xi1.txt && echo identical || echo DIFFER)"

# XTest by xdotool (ordinary synthetic input): pointer motion and a key into xev
if command -v xdotool >/dev/null; then
	xdotool mousemove 300 300; a=$(xdotool getmouselocation | cut -d' ' -f1-2); xdotool mousemove_relative 50 40; b=$(xdotool getmouselocation | cut -d' ' -f1-2)
	row "XTest pointer (xdotool)" "at $a, then $b"
	xdotool key super; sleep 2; dash=$(xprop -root _NET_ACTIVE_WINDOW 2>/dev/null | awk '{print $NF}'); xdotool key Escape; sleep 1
	row "Unity hotkey after xinput rows" "Super pressed by XTest; active window while the Dash was up $dash; compiz $(pgrep -x compiz >/dev/null && echo running || echo GONE)"
else row "XTest pointer (xdotool)" "xdotool not installed"; fi

# XRes by xrestop in batch mode
if command -v xrestop >/dev/null; then xrestop -b -m 1 > xres.txt 2>&1; row "XRes (xrestop)" "rc $?; $(grep -c '^[0-9]' xres.txt) client lines"; else row "XRes (xrestop)" "xrestop not installed"; fi

# RandR: queries, a mode change and back
xrandr --verbose > rr0.txt 2>&1; xrandr --listproviders > rrp.txt 2>&1; xrandr --prop > rrprop.txt 2>&1
out=$(xrandr | awk '/ connected/{print $1; exit}'); cur=$(xrandr | awk '/\*/{print $1; exit}'); other=$(xrandr | awk -v c=$cur '/^   [0-9]+x[0-9]+/{ if ($1!=c) {print $1; exit} }')
xrandr --output $out --mode $other; r1=$?; sleep 3; now1=$(xrandr | awk '/\*/{print $1; exit}'); xrandr --output $out --mode $cur; r2=$?; sleep 3; now2=$(xrandr | awk '/\*/{print $1; exit}')
row "RandR queries" "verbose $(wc -l < rr0.txt) lines, providers: $(head -1 rrp.txt), EDID property lines $(grep -c EDID rrprop.txt)"
row "RandR mode change and back" "$out $cur -> $other (rc $r1, now $now1) -> $cur (rc $r2, now $now2)"

# GLX and present: a GL client shown, resized, closed
glxinfo -B > glx.txt 2>&1
( timeout 8 glxgears -geometry 300x300+50+50 > gears.txt 2>&1 & ); sleep 3; w=$(xwininfo -root -tree | awk '/glxgears/{print $1; exit}')
[ -n "$w" ] && command -v xdotool >/dev/null && xdotool windowsize $w 500 400 && sleep 2 && xdotool windowsize $w 200 200; sleep 4
row "GLX client" "$(grep -m1 'OpenGL renderer' glx.txt | cut -c1-70); glxgears window ${w:-NOT FOUND}, resized twice, $(grep -c 'frames in' gears.txt) fps lines"

# Xv: an ordinary video sink on the adaptor
xvinfo > xv.txt 2>&1
timeout 20 gst-launch-1.0 -q videotestsrc num-buffers=120 ! video/x-raw,width=320,height=240 ! xvimagesink > gst-xv.txt 2>&1; g=$?
row "Xv client (gst xvimagesink)" "adaptor: $(grep -m1 Adaptor xv.txt | cut -c1-50); 120 frames, rc $g$( [ -s gst-xv.txt ] && echo "; output: $(head -c 120 gst-xv.txt | tr '\n' ' ')")"

# pointer barriers: Unity's launcher has them; list is not queryable, so only that the pointer can reach the left edge and compiz lives
command -v xdotool >/dev/null && { xdotool mousemove 400 400; xdotool mousemove 0 400; sleep 1; l=$(xdotool getmouselocation | cut -d' ' -f1); xdotool mousemove 400 400; row "pointer at the launcher edge" "moved to x=0: $l; compiz $(pgrep -x compiz >/dev/null && echo running || echo GONE)"; }

P1=$(srv); row "server after the rows" "pid $P1 ($([ "$P0" = "$P1" ] && echo same || echo CHANGED)); (EE) lines in Xorg.0.log: $(grep -c '(EE)' /var/log/Xorg.0.log); crash files: $(ls /var/crash | wc -l)"
