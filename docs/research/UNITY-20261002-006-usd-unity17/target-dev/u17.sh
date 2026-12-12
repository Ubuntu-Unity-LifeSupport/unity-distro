#!/bin/bash
# u17.sh STEP - UNITY-20261002-006 target checks of unity-settings-daemon +unity17 on target-desktop (as mike over ssh).
# Each step appends to ~/u17/STEP.txt: what it did, u-s-d PID before/after, owners of the ScreenSaver names, the
# u-s-d objects, and the journal of u-s-d / light-locker for the step (warnings included).
set -u
step=$1
o=~/u17/$step.txt; mkdir -p ~/u17
c=$(pgrep -nx compiz)
mapfile -t envs < <(tr '\0' '\n' < /proc/$c/environ)
export $(printf '%s\n' "${envs[@]}" | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS)=')
sid=$(loginctl list-sessions --no-legend | awk '$3 == "mike" && $4 == "seat0" {print $1}' | head -1)
P=com.canonical.unity.settings-daemon.plugins
usd() { pgrep -x unity-settings- | head -1; }
owner() { local p; p=$(gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.GetConnectionUnixProcessID $1 2>/dev/null | grep -oE '[0-9]+,\)' | tr -d ',)'); echo "${p:-none}:$( [ -n "$p" ] && ps -o comm= -p $p)"; }
obj() { gdbus introspect --session -d org.gnome.SettingsDaemon.$1 -o /org/gnome/SettingsDaemon/$2 2>&1 | grep -cE "interface org.gnome.SettingsDaemon"; }
state() {
  echo "-- $(date +%T.%3N) $1: usd $(usd); gnome.ScreenSaver $(owner org.gnome.ScreenSaver); freedesktop.ScreenSaver $(owner org.freedesktop.ScreenSaver); XRANDR names $(owner org.gnome.SettingsDaemon.XRANDR) obj $(obj XRANDR XRANDR); Housekeeping obj $(gdbus introspect --session -d org.gnome.SettingsDaemon -o /org/gnome/SettingsDaemon/Housekeeping 2>&1 | grep -c 'interface org.gnome.SettingsDaemon.Housekeeping'); session Active $(loginctl show-session $sid -p Active --value) LockedHint $(loginctl show-session $sid -p LockedHint --value) VT $(sudo fgconsole)" >> $o
}
t0=$(date '+%F %T')
echo "== $step at $(date -u +%FT%TZ) (EET $(date +%T)); session $sid" >> $o
state before
case $step in
  t0-boot)
    echo "boot $(uptime -s); usd exe $(readlink /proc/$(usd)/exe) sha $(sha256sum < /usr/lib/unity-settings-daemon/unity-settings-daemon | cut -c1-16)" >> $o
    dpkg-query -W libunity-settings-daemon1 unity-settings-daemon unity-settings-daemon-schemas light-locker unity >> $o
    for k in power xrandr housekeeping screensaver-proxy; do echo "$k active $(gsettings get $P.$k active)" >> $o; done
    journalctl -b --no-pager -o short-precise | grep -E "unity-settings|gsd-|light-locker" | grep -iE "warn|crit|error|invalid" >> $o ;;
  t3-ssproxy-off)  gsettings set $P.screensaver-proxy active false; sleep 4 ;;
  t3-ssproxy-on)   gsettings set $P.screensaver-proxy active true; sleep 6 ;;
  t4-power-off)    gsettings set $P.power active false; sleep 4 ;;
  t4-power-on)     gsettings set $P.power active true; sleep 4 ;;
  t5-xrandr-off)   gsettings set $P.xrandr active false; sleep 4 ;;
  t5-xrandr-on)    gsettings set $P.xrandr active true; sleep 4 ;;
  t5-xrandr-apply) gdbus call --session -d org.gnome.SettingsDaemon.XRANDR -o /org/gnome/SettingsDaemon/XRANDR -m org.gnome.SettingsDaemon.XRANDR_2.ApplyConfiguration 0 0 >> $o 2>&1; sleep 3 ;;
  t6-hk-ignore)    gsettings set $P.housekeeping ignore-paths "['/tmp/u17-ignore', '/media/u17']"; echo "ignore-paths $(gsettings get $P.housekeeping ignore-paths)" >> $o ;;
  t6-hk-cycle)     for i in 1 2; do gsettings set $P.housekeeping active false; sleep 3; state "hk off $i"; gsettings set $P.housekeeping active true; sleep 3; state "hk on $i"; done ;;
  t6-hk-reset)     gsettings reset $P.housekeeping ignore-paths ;;
  *) echo "unknown step" >> $o ;;
esac
state after
journalctl --since "$t0" --no-pager -o short-precise | grep -E "unity-settings|gsd-|light-locker|GLib" >> $o
ls -la /var/crash >> $o 2>&1
tail -n 4 $o | grep -E "^--" | tail -2
