# ask.sh no|yes - prototype of B by gdbus: nemo not running; wait for the interface by a harmless question, then ONE EmptyTrash
cd ~/p4; export LC_ALL=C.UTF-8
n() { bash s.sh gio list trash: | wc -l; }
ps -C nemo,update-notifier -o pid= | xargs -r kill; sleep 2
for i in 1 2 3; do echo x > ~/p9-t$i.txt; bash s.sh gio trash ~/p9-t$i.txt; done; echo "$1: files before $(n), nemo running: $(ps -C nemo -o pid= | wc -l)"
t=$(date +%s%N); k=0
while ! bash s.sh gdbus call --session -d org.Nemo -o /org/Nemo -m org.freedesktop.DBus.Introspectable.Introspect 2>/dev/null | grep -q org.Nemo.FileOperations; do k=$((k + 1)); [ $k -gt 60 ] && break; sleep 0.05; done
echo "  interface there after $(( ($(date +%s%N) - t) / 1000000 )) ms, $k questions in vain"
bash s.sh gdbus call --session -d org.Nemo -o /org/Nemo -m org.Nemo.FileOperations.EmptyTrash 2>&1 | head -2
sleep 2; python3 kb.py wins | tail -3; sleep 14; echo "  14 s later nemo running: $(ps -C nemo -o pid= | wc -l), windows $(python3 kb.py wins | grep -c '"nemo"\|Nemo\|Очистить\|Empty')"
