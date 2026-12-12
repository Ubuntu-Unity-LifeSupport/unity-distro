#!/bin/bash
# UNITY-20261212-014: Sound panel open, then card profile switches that drop and restore the input.
# Run as mike over ssh while the seat0 Unity session is active and unlocked. Uses only pactl, as the Sound
# panel's own Hardware tab would. After each step it prints the panel's state, the active profile, the sources,
# the default source and the panel's level-meter record streams (application.id org.gnome.VolumeControl).
# A crash shows as crash-file=1 at the step where apport wrote it (systemd keeps the unit active while the core is
# written); the result line is read after FINAL_WAIT seconds.
# Environment: SEQ (profile list), PERTURB (MALLOC_PERTURB_ for the panel), PANEL_WRAP (command prefix, e.g. valgrind).
export LANG=C LC_ALL=C XDG_RUNTIME_DIR=/run/user/$(id -u)
export DBUS_SESSION_BUS_ADDRESS=unix:path=$XDG_RUNTIME_DIR/bus
T0=$(date +%s)
date -u; dpkg-query -W -f '${Package} ${Version}\n' unity-control-center libunity-control-center1 pulseaudio
echo "seat0 session: $(loginctl show-session $(loginctl list-sessions --no-legend | awk '$4=="seat0" && $6=="user"{print $1}') -p Active -p LockedHint | tr '\n' ' ') vt=$(cat /sys/class/tty/tty0/active)"
C=$(pactl list cards short | awk 'NR==1{print $2}')
DUPLEX=output:analog-stereo+input:analog-stereo
pactl set-card-profile "$C" "$DUPLEX"; sleep 2
state() {
  echo "   profile $(pactl list cards | awk '/Active Profile:/{print $3; exit}'); default source $(pactl get-default-source)"
  echo "   sources: $(pactl list sources short | awk '{print $1":"$2}' | tr '\n' ' ')"
  echo "   level-meter streams: $(pactl list source-outputs | awk '/^Source Output #/{id=$3} /Source: /{src=$2} /application.id = "org.gnome.VolumeControl"/{printf "%s@%s ", id, src}')"
}
echo "card $C"; state
echo "MALLOC_PERTURB_=${PERTURB:-unset} PANEL_WRAP=${PANEL_WRAP:-none}"
systemd-run --user --collect --unit=ucc-014 ${PERTURB:+-E MALLOC_PERTURB_=$PERTURB} -E G_SLICE=always-malloc \
  -E DISPLAY=:0 -E XAUTHORITY=$HOME/.Xauthority -E XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu \
  ${PANEL_WRAP} /usr/bin/unity-control-center sound
sleep ${OPEN_WAIT:-6}
P=$(systemctl --user show ucc-014 -p MainPID --value); echo "panel pid $P"; state
step() { pactl set-card-profile "$C" "$1"; sleep ${STEP_WAIT:-4}
  echo "-- profile $1: panel $(systemctl --user show ucc-014 -p ActiveState -p SubState -p MainPID | tr '\n' ' ')crash-file=$(ls /var/crash 2>/dev/null | grep -c control-center)"; state; }
SEQ=${SEQ:-input:analog-stereo output:analog-stereo $DUPLEX output:analog-surround-21 $DUPLEX}
echo "sequence: $SEQ"
for p in $SEQ; do step "$p"; done
sleep ${FINAL_WAIT:-20}
echo "== result (after ${FINAL_WAIT:-20} s): $(systemctl --user show ucc-014 -p ActiveState -p Result -p ExecMainCode -p ExecMainStatus | tr '\n' ' ')"
journalctl --user --no-pager -o short-monotonic -u ucc-014.service --since "@$T0" | grep -vE 'Started |Stopping |Stopped ' | cut -c1-200
systemctl --user stop ucc-014 2>/dev/null
pactl set-card-profile "$C" "$DUPLEX"
echo "crash files: $(ls /var/crash 2>/dev/null | grep -i control-center)"
