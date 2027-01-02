cd ~/p4; export XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu
ps -eo pid=,args= | grep "[u]nity-tweak-tool" | awk '{print $1}' | xargs -r kill; sleep 1
mkdir -p /tmp/utt && cp -r /usr/lib/python3/dist-packages/UnityTweakTool /tmp/utt/ && sed -i "s/required=\['gtk-2.0',/required=[/" /tmp/utt/UnityTweakTool/section/spaghetti/theme.py; grep -n "required=" /tmp/utt/UnityTweakTool/section/spaghetti/theme.py
(PYTHONPATH=/tmp/utt setsid bash s.sh unity-tweak-tool -a > /tmp/utt.log 2>&1 &); sleep 10
(setsid bash s.sh nemo /usr/share/themes > /dev/null 2>&1 &); sleep 4; LC_ALL=C.UTF-8 bash s.sh python3 kb.py wins | tail -4; tail -3 /tmp/utt.log
