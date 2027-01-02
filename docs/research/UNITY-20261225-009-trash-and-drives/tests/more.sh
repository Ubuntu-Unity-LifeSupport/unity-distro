#!/bin/bash
# more.sh - target, session of mike (UNITY-20261225-009): what the Challenger could not measure
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1
export LC_ALL=C.UTF-8
G() { gdbus call --session "$@" 2>&1; }
w() { python3 kb.py wins | grep -c Корзина; }
press() { python3 kb.py key super+t; for i in 1 2 3 4 5 6 7 8; do [ "$(w)" -gt 0 ] && break; sleep 0.3; done; [ "$(w)" -gt 0 ] && { echo -n "opened "; sleep 1; python3 kb.py key alt+f4; sleep 0.5; } || echo -n "NOTHING "; }
ps -C update-notifier,nemo -o pid= | xargs -r kill; sleep 2
echo "== bamf: desktop files of nemo's windows"
(gio open trash: > /dev/null 2>&1 &); sleep 3
for x in $(xprop -root _NET_CLIENT_LIST | grep -o "0x[0-9a-f]*"); do
  c=$(xprop -id $x WM_CLASS | grep -i nemo) || continue
  p=$(G -d org.ayatana.bamf -o /org/ayatana/bamf/matcher -m org.ayatana.bamf.matcher.ApplicationForXid $((x)) | grep -o "/org[^']*")
  echo "  $c -> $(G -d org.ayatana.bamf -o "$p" -m org.ayatana.bamf.application.DesktopFile | head -1)"
done
echo "  default for directories: $(gio mime inode/directory | head -1)"
python3 kb.py key alt+f4; sleep 1
echo "== probes: Properties.GetAll, nemo running with and without the interface"
ps -C nemo -o pid= | xargs -r kill; sleep 1
for i in 1 2 3 4; do echo "  $(G -d org.Nemo -o /org/Nemo -m org.freedesktop.DBus.Properties.GetAll org.Nemo.FileOperations | cut -c1-150)"; sleep 0.1; done
echo "== the real order: Activate, then wait, then one EmptyTrash, question switched off in Nemo"
ps -C nemo -o pid= | xargs -r kill; sleep 1; gsettings set org.nemo.preferences confirm-trash false
for i in 1 2; do echo x > ~/p9-t$i.txt; gio trash ~/p9-t$i.txt; done; a=$(gio list trash: | wc -l); b=$(python3 kb.py wins | wc -l)
G -d org.Nemo -o /org/Nemo -m org.freedesktop.Application.Activate "{}" > /dev/null
until G -d org.Nemo -o /org/Nemo -m org.freedesktop.DBus.Introspectable.Introspect | grep -q org.Nemo.FileOperations; do sleep 0.05; done
G -d org.Nemo -o /org/Nemo -m org.Nemo.FileOperations.EmptyTrash > /dev/null; sleep 2
echo x > ~/p9-t9.txt; gio trash ~/p9-t9.txt; sleep 4; echo "  files before $a, after: $(gio list trash: | wc -l) (one was put in 2 s after the request); windows before $b, now $(python3 kb.py wins | wc -l)"
gsettings reset org.nemo.preferences confirm-trash; gio trash --empty; ps -C nemo -o pid= | xargs -r kill
echo "== launch animation"
K=org.compiz.unityshell:/org/compiz/profiles/unity/plugins/unityshell/
echo "  profile $(gsettings get org.compiz current-profile), launch-animation $(gsettings get $K launch-animation)"
for m in 0 2; do gsettings set $K launch-animation $m; sleep 40; echo -n "  mode $m: "; press; sleep 45; press; sleep 45; press; echo; done
gsettings reset $K launch-animation; echo "  reset: $(gsettings get $K launch-animation)"
