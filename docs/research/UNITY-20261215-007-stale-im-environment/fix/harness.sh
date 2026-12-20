#!/bin/sh
# harness.sh RUN-SYSTEMD-SESSION - UNITY-20261215-007 unit harness for the input-method block of unity-session's
# run-systemd-session. Runs the script under /bin/sh with stub systemctl and dbus-update-activation-environment on
# PATH that log their arguments (and fail when FAIL=1), in several environments, and prints what was called. The
# stubs (FAIL=1: only the calls of the input-method block fail) make `systemctl --user show -p ActiveState --value ...` print "inactive" and `start --wait` return at once.
set -u
S=${1:?path to run-systemd-session}
T=$(mktemp -d); trap 'rm -rf -- "${T:?}"' EXIT
cat > "$T/systemctl" <<'EOF'
#!/bin/sh
echo "systemctl $*" >> "$LOG"
case "$*" in *"show -p ActiveState"*) echo inactive;; *list-units*|*list-unit-files*) :;; esac
[ "${FAIL:-0}" = 1 ] && case "$*" in *IM_MODULE*) exit 1;; esac
exit 0
EOF
cat > "$T/dbus-update-activation-environment" <<'EOF'
#!/bin/sh
printf 'dbus-uae' >> "$LOG"; for a in "$@"; do printf ' [%s]' "$a" >> "$LOG"; done; echo >> "$LOG"
[ "${FAIL:-0}" = 1 ] && case "$*" in *--all*|*IM_MODULE*) exit 1;; esac
exit 0
EOF
chmod 755 "$T/systemctl" "$T/dbus-update-activation-environment"
run() {  # run NAME VAR=VALUE...
  n=$1; shift; LOG="$T/$n.log"; : > "$LOG"
  env -i PATH="$T:/usr/bin:/bin" XDG_RUNTIME_DIR="$T/rt" LOG="$LOG" FAIL="${FAIL:-0}" "$@" /bin/sh "$S" unity-session.target
  rc=$?
  echo "== $n (rc $rc)"; grep -E 'environment|dbus-uae' "$LOG" | sed 's/^/  /'
}
mkdir -p "$T/rt"
run none
run ibus GTK_IM_MODULE=ibus QT_IM_MODULE=ibus XMODIFIERS=@im=ibus CLUTTER_IM_MODULE=ibus
run fcitx5 GTK_IM_MODULE=fcitx QT_IM_MODULE=fcitx XMODIFIERS=@im=fcitx CLUTTER_IM_MODULE=xim SDL_IM_MODULE=fcitx
run spaces "GTK_IM_MODULE=a b" XMODIFIERS="@im=x y"
run empty GTK_IM_MODULE= QT_IM_MODULE=ibus
FAIL=1 run failing GTK_IM_MODULE=ibus
