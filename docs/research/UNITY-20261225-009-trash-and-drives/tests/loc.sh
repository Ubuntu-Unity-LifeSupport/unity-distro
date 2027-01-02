cd ~/p4; export LC_ALL=C.UTF-8
P() { bash s.sh gdbus call --session -d org.freedesktop.FileManager1 -o /org/freedesktop/FileManager1 -m org.freedesktop.DBus.Properties.GetAll org.freedesktop.FileManager1 2>&1 | cut -c1-400; }
bash s.sh gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.GetNameOwner org.freedesktop.FileManager1
echo "owner pid: $(bash s.sh gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.GetConnectionUnixProcessID org.freedesktop.FileManager1)"; ps -eo pid,args | grep "[n]emo\|[n]autilus" | cut -c1-100
echo "no window: $(P)"
(bash s.sh gio open trash: >/dev/null 2>&1 &); sleep 4; echo "trash open: $(P)"
ps -eo pid,args | grep "[n]emo" | cut -c1-100
bash s.sh xprop -root _NET_CLIENT_LIST | cut -c1-200
for w in $(bash s.sh xprop -root _NET_CLIENT_LIST | grep -o "0x[0-9a-f]*"); do bash s.sh xprop -id $w WM_CLASS _GTK_WINDOW_OBJECT_PATH _GTK_UNIQUE_BUS_NAME WM_NAME | tr '\n' ';' | cut -c1-260; echo; done
bash s.sh gdbus call --session -d com.canonical.Unity -o /com/canonical/Unity/Debug/Introspection -m com.canonical.Unity.Debug.Introspection.GetState "//TrashLauncherIcon" 2>&1 | tr ',' '\n' | grep -i "'quirks'\|'starting'\|'running'\|'active'\|monitors_" | head
bash s.sh python3 kb.py key alt+f4
