#!/bin/bash
# r58.sh - target, as mike over ssh (UNITY-20261229-008 / -20261230-002), rows R4 to R7 on the installed new package
cd ~/p4 || exit 1
export LC_ALL=C
V=$(dpkg-query -W -f '${Version}' cinnamon-session)
echo "== R7 the session's programs, $V"
bash login.sh
ps -u mike -o comm= | sort | uniq -c | awk '{print $2"="$1}' > proc-new.txt
diff proc-u14.txt proc-new.txt && echo "programs equal to +unity14: $(wc -l < proc-new.txt)"
echo "== R4 commands at a real login"
bash s.sh python3 r4.py put; bash login.sh; bash s.sh python3 r4.py check new
echo "== R4 second login"
rm -f argv8.out; bash login.sh; bash s.sh python3 r4.py check new2 | tail -1
echo "== R5 an entry changed between logins: plain, dollar, plain"
bash s.sh python3 r4.py clean
for t in plain '$HOME' plain; do
  bash s.sh python3 r4.py put few; rm -f ~/.config/autostart/zz0[0-9].desktop ~/.config/autostart/zz[12]*.desktop
  printf '[Desktop Entry]\nType=Application\nName=zz05\nExec=/home/mike/p4/argv8 zz05 %s\n' "$t" > ~/.config/autostart/zz05.desktop
  rm -f argv8.out; bash login.sh; bash s.sh python3 r4.py check "$t"
done
bash s.sh python3 r4.py clean
ls ~/.config/autostart
