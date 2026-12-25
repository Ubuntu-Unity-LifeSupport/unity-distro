#!/bin/bash
# many.sh TAG - test machine, as mike, session open (UNITY-20261225-003): the keyboard indicator's own drawing path,
# many times, on the installed indicator. Sets three layouts (us, ru, gb: short names En with subscripts, and Ru) and
# an icon theme without layout icons (Adwaita) for the test, then 50 changes of the current source through the
# settings key and 20 icon theme changes (Adwaita / the default), reading the indicator's PID, memory and exported
# icon. Restores the sources and the theme at the end. Ordinary settings changes only.
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu
S=org.gnome.desktop.input-sources; I=org.gnome.desktop.interface
K=$(gsettings get $S sources); C=$(gsettings get $S current); a=$(date +%s)
P0=$(pidof indicator-keyboard-service)
icon() { gdbus call --session --dest com.canonical.indicator.keyboard --object-path /com/canonical/indicator/keyboard --method org.gtk.Actions.GetState indicator 2>/dev/null | grep -oE "'icon': <\('[a-z]+'(, <\['[^']+'|, <\(?'?[a-z/-]*)?" | cut -c1-70; }
rss() { awk '/VmRSS/{print $2}' /proc/$(pidof indicator-keyboard-service)/status; }
echo "$1 indicator $(dpkg-query -W -f '${Version}' indicator-keyboard) pid $P0 rss $(rss) kB; theme $(gsettings get $I icon-theme); sources before $K"
echo "  icon now: $(icon)"
gsettings set $S sources "[('xkb', 'us'), ('xkb', 'ru'), ('xkb', 'gb')]"; sleep 2
gsettings set $I icon-theme Adwaita; sleep 3
echo "  theme Adwaita, three layouts: pid $(pidof indicator-keyboard-service) rss $(rss) kB; icon: $(icon)"
for i in $(seq 50); do gsettings set $S current $((i % 3)); sleep 0.25; done; sleep 1
echo "  after 50 changes of the current source: pid $(pidof indicator-keyboard-service) rss $(rss) kB; icon: $(icon)"
for i in $(seq 10); do gsettings reset $I icon-theme; sleep 0.7; gsettings set $I icon-theme Adwaita; sleep 0.7; done; sleep 1
echo "  after 20 theme changes: pid $(pidof indicator-keyboard-service) rss $(rss) kB; icon: $(icon)"
for i in $(seq 50); do gsettings set $S current $((i % 3)); sleep 0.25; done; sleep 1
echo "  after 50 more changes of the source: pid $(pidof indicator-keyboard-service) rss $(rss) kB"
gsettings reset $I icon-theme; gsettings set $S sources "$K"; gsettings set $S current "${C#uint32 }"; sleep 2
echo "  restored: theme $(gsettings get $I icon-theme), sources $(gsettings get $S sources), current $(gsettings get $S current); pid $(pidof indicator-keyboard-service) (was $P0)"
echo "  journal lines of the indicator and crash lines since the start: $(journalctl --no-pager -o cat --since @$a _UID=1000 | grep -ciE 'indicator-keyboard|segfault|dumped core')"
journalctl --no-pager -o cat --since @$a _UID=1000 | grep -iE 'indicator-keyboard|segfault|dumped core' | sort | uniq -c | head -5 | cut -c1-160
echo "  crash files: $(ls /var/crash | wc -l)"
