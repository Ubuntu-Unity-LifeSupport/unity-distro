cd ~/p4; export XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu
T() { bash s.sh gsettings set org.gnome.desktop.interface gtk-theme $1; bash s.sh gsettings set org.gnome.desktop.wm.preferences theme $1; sleep 4; }
case $1 in
open) bash s.sh gsettings set org.gnome.desktop.session idle-delay 0; ps -C update-notifier,nemo -o pid= | xargs -r kill
  mkdir -p /tmp/utt && cp -r /usr/lib/python3/dist-packages/UnityTweakTool /tmp/utt/ && sed -i "s/required=\['gtk-2.0',/required=[/" /tmp/utt/UnityTweakTool/section/spaghetti/theme.py
  T Ambiance; (PYTHONPATH=/tmp/utt setsid bash s.sh unity-tweak-tool -a > /dev/null 2>&1 &); sleep 9; (setsid bash s.sh nemo /home/mike > /dev/null 2>&1 &); sleep 4; command -v wmctrl xdotool; echo 2020 | sudo -S -p "" python3 - <<'P'
P
  ;;
radiance) T Radiance;;
end) ps -C nemo -o pid= | xargs -r kill; ps -eo pid=,args= | grep "[u]nity-tweak-tool" | awk '{print $1}' | xargs -r kill
  for k in "interface icon-theme" "wm.preferences theme" "interface gtk-theme"; do bash s.sh gsettings reset org.gnome.desktop.$k; bash s.sh gsettings get org.gnome.desktop.$k; done
  bash s.sh gsettings set org.gnome.desktop.session idle-delay 300; rm -rf /tmp/utt pic.sh;;
esac
