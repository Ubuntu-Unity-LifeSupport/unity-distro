#!/bin/bash
# boot-check.sh TAG N - on target2 (as mike over ssh), once per boot: compiz crashes in this boot.
# Passive: reads the kernel log, unity7's journal and /var/crash; moves a compiz crash report to ~/p1/crashes so the
# next boot's report is written too.
set -u
echo "== $1 boot $2: $(date -u +%FT%TZ), boot $(uptime -s), uptime $(cut -d' ' -f1 /proc/uptime) s, $(dpkg-query -W -f='libgtk-nocsd0 ${Version}' libgtk-nocsd0)"
cp=$(pgrep -x compiz | head -1)
echo "  compiz ${cp:-none}, age $( [ -n "$cp" ] && ps -o etimes= -p "$cp" | tr -d ' ') s; unity7: $(systemctl --user show unity7.service -p NRestarts -p ActiveState | xargs)"
echo "  watcher of compiz: $(ps -eo args | grep -F libgtk-nocsd | grep -c -E '[l]d-linux.* /usr/bin/compiz$')"
sudo dmesg | grep -E 'compiz\[[0-9]+\]: segfault' | sed 's/^/  kernel: /'
journalctl --user -b --no-pager -o short-monotonic -u unity7.service | grep -E 'Main process exited|inactive in compiz' | sed 's/^/  journal: /'
mkdir -p /home/mike/p1/crashes
for f in /var/crash/_usr_bin_compiz.*.crash; do
  [ -e "$f" ] || continue
  d=/home/mike/p1/crashes/$1-$2.crash
  sudo mv "$f" "$d"; sudo chown mike: "$d"; echo "  crash report: $d"
done
sudo rm -f /var/crash/_usr_bin_compiz.*.upload /var/crash/_usr_bin_compiz.*.uploaded
