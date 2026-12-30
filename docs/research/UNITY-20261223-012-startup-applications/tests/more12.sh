#!/bin/bash
# more12.sh other|gone|again|nobin|binback|dash - target, the page is open: another program writes, a system entry goes and comes, no waste bin
S() { echo 2020 | sudo -S -p "" "$@"; }
export XDG_RUNTIME_DIR=/run/user/1000
A=~/.config/autostart; T=~/.local/share/Trash; X=/etc/xdg/autostart/aa-test.desktop
C="bash $HOME/p4/crit.sh click"
case $1 in
other) rm -f $A/a-off.desktop $A/c-late.desktop $A/d-disabled.desktop $A/firefox_firefox.desktop $A/zz-pipe.desktop
  printf '[Desktop Entry]\nType=Application\nName=AA other program\nExec=no-such-program --x\n' > $A/aa-other.desktop
  printf '[Desktop Entry]\nType=Application\nName=AA system\nComment=A test entry of the system\nExec=touch /tmp/e-sys\n' > ~/p4/aa-test.desktop; S install -m 644 ~/p4/aa-test.desktop $X; sleep 2 ;;
gone) cat $A/aa-test.desktop; S rm $X; bash ~/p4/page.sh; sleep 1 ;;
again) S install -m 644 ~/p4/aa-test.desktop $X; bash ~/p4/page.sh; sleep 1 ;;
nobin) ls -ld $T | cut -c1-30; mv $T $T.mine; touch $T; $C 600 "$2"; $C 330 607; sleep 1 ;;
binback) ls $A; rm $T; mv $T.mine $T; ls -ld $T | cut -c1-30 ;;
end) S rm -f $X; rm -f ~/p4/aa-test.desktop $A/aa-*.desktop; ls $A ;;
esac
