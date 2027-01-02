#!/bin/bash
# lo.sh WINDOWS ICONS - target: LibreOffice Writer started anew with this theme of the windows and of the icons (- = as it is set by default); the picture is taken from the VirtualBox host
cd ~/p4 || exit 1; export XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu
ps -C soffice.bin,firefox -o pid= | xargs -r kill; sleep 3
bash s.sh gsettings set org.gnome.desktop.interface gtk-theme "$1"; bash s.sh gsettings set org.gnome.desktop.wm.preferences theme "$1"
[ "$2" = - ] && bash s.sh gsettings reset org.gnome.desktop.interface icon-theme || bash s.sh gsettings set org.gnome.desktop.interface icon-theme "$2"
(setsid bash s.sh soffice --writer --norestore --nolockcheck > /dev/null 2>&1 &); sleep 14
echo "windows $(bash s.sh gsettings get org.gnome.desktop.interface gtk-theme) icons $(bash s.sh gsettings get org.gnome.desktop.interface icon-theme)"
