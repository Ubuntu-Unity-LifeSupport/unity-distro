#!/bin/bash
# failhang.sh fail|hang|off - UNITY-20261219-003 on target2 (as mike over ssh, sudo), test-only (dc-patch-round1 8c):
# make a copy of the packaged /usr/libexec/unity-session-greeter-keyboard whose setxkbmap is a stand-in that fails
# (exit 1) or hangs (sleep 60), and point LightDM at it with /etc/lightdm/lightdm.conf.d/99-test-greeter-setup.conf.
# The packaged files are not touched. "off" removes the copy, the stand-ins and the override. LightDM reads its
# configuration only at start: restart it (or reboot) after each change.
set -u
T=/usr/local/libexec/t1219; O=/etc/lightdm/lightdm.conf.d/99-test-greeter-setup.conf
case ${1:?fail|hang|off} in
  fail|hang)
    sudo mkdir -p $T
    if [ "$1" = fail ]; then printf '#!/bin/sh\nexit 1\n' | sudo tee $T/setxkbmap >/dev/null
    else printf '#!/bin/sh\nsleep 60\n' | sudo tee $T/setxkbmap >/dev/null; fi
    sudo chmod 755 $T/setxkbmap
    sed "s|^command -v setxkbmap|PATH=$T:\$PATH\ncommand -v setxkbmap|" /usr/libexec/unity-session-greeter-keyboard | sudo tee $T/greeter-keyboard >/dev/null
    sudo chmod 755 $T/greeter-keyboard
    printf '[Seat:*]\ngreeter-setup-script=%s\n' $T/greeter-keyboard | sudo tee $O >/dev/null
    echo "== failhang $1 $(date -u +%FT%TZ)"; sed 's/^/  /' $O; sed 's/^/  | /' $T/greeter-keyboard ;;
  off) sudo rm -f $O; sudo rm -rf -- "${T:?}"; echo "== failhang off: override $(ls $O 2>/dev/null || echo removed), copy $(ls -d $T 2>/dev/null || echo removed)" ;;
esac
