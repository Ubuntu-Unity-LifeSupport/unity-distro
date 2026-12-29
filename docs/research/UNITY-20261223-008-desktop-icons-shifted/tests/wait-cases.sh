#!/bin/sh
# ndtest.sh DRAFT - runs the draft with stand-ins for xprop, xrandr and nemo-desktop first in PATH
d=$(mktemp -d); export PATH="$d:$PATH"
printf '#!/bin/sh\necho "icons after $(cut -d. -f1 /proc/uptime | awk -v s=$S0 "{print \\$1-s}") s"\n' > $d/nemo-desktop
printf '#!/bin/sh\ncat $D/area\n' > $d/xprop
printf '#!/bin/sh\ncat $D/mon\n' > $d/xrandr
chmod +x $d/*; export D=$d
row() { printf '%-46s ' "$1"; printf "$2" > $d/area; printf "$3" > $d/mon; export S0=$(cut -d. -f1 /proc/uptime); [ -n "$4" ] && (sleep $4; printf "$5" > $d/area) & sh "$T"; }
sed "s/limit=90/limit=6/; s/limit=30/limit=3/" "$1" > $d/t.sh; T=$d/t.sh
P='_GTK_WORKAREAS_D0(CARDINAL) = '
M1='Monitors: 1\n 0: +*Virtual-1 1280/339x800/212+0+0  Virtual-1\n'
M2='Monitors: 2\n 0: +*eDP-1 1920/344x1080/193+0+0  eDP-1\n 1: +HDMI 1 2560/597x1440/336+1920+0  HDMI 1\n'
row "panel and Launcher" "${P}65, 30, 1215, 770\n" "$M1"
row "panel only" "${P}0, 30, 1280, 770\n" "$M1"
row "full, limit 6" "${P}0, 0, 1280, 800\n" "$M1"
row "no property, limit 3" "_GTK_WORKAREAS_D0:  no such atom on any window.\n" "$M1"
row "full, xrandr silent, limit 6" "${P}0, 0, 1280, 800\n" ""
row "comes after 2 s" "${P}0, 0, 1280, 800\n" "$M1" 2 "${P}65, 30, 1215, 770\n"
row "two, one with a space in its name, full" "${P}0, 0, 1920, 1080, 1920, 0, 2560, 1440\n" "$M2"
row "two, second reserved" "${P}0, 0, 1920, 1080, 1920, 30, 2560, 1410\n" "$M2"
rm -r "$d"
