#!/bin/bash
# run.sh SELECTOR - stub harness for compiz-profile-selector (UNITY-20261129-003). Runs a copy of SELECTOR with the
# probe and the session tools replaced by stubs, a fake X server lock (/tmp/.X$N-lock pointing at a live process) and a
# private XDG_RUNTIME_DIR. Prints PASS/FAIL per case.
set -u
SEL=$1
H=$(mktemp -d)
trap 'rm -rf -- "${H:?}"; [ -n "${XPID:-}" ] && kill $XPID 2>/dev/null; rm -f -- "${XLOCK:?}"' EXIT
mkdir -p $H/bin $H/run
for N in $(seq 90 199); do [ -e /tmp/.X$N-lock ] || [ -e /tmp/.X11-unix/X$N ] || break; done; XLOCK=/tmp/.X$N-lock
[ -e $XLOCK ] && { XLOCK=/nonexistent; echo "FAIL harness: no free display number"; exit 1; }
sleep 1000 & XPID=$!
printf '%10d\n' $XPID > $XLOCK
cat > $H/bin/probe <<'EOF'
#!/bin/bash
echo call >> "$PROBE_LOG"
case "$PROBE_MODE" in
  ok) exit 0 ;; no) exit 1 ;; nodisplay) exit 5 ;;
  segv) kill -SEGV $$ ;; hang) sleep ${PROBE_HANG:-100} ;;
esac
EOF
for t in gsettings dbus-update-activation-environment setter safety; do printf '#!/bin/sh\nexit 0\n' > $H/bin/$t; done
cat > $H/bin/loginctl <<'EOF'
#!/bin/sh
[ "$STUB_LOGINCTL" = fail ] && exit 1
case "$*" in
  *show-user*Display*) [ "$STUB_LOGINCTL" = nodisplay ] || echo 3 ;;
  *show-session*LockedHint*) echo "${STUB_LOCKED:-no}" ;;
esac
EOF
cat > $H/bin/gdbus <<'EOF'
#!/bin/sh
echo "(${STUB_OWNER:-false},)"
EOF
chmod +x $H/bin/*
sed -e "s#/usr/lib/nux/unity_support_test#$H/bin/probe#" \
    -e "s#/usr/lib/x86_64-linux-gnu/unity/compiz-config-profile-setter#$H/bin/setter#" \
    -e "s#/usr/lib/x86_64-linux-gnu/unity/unity-active-plugins-safety-check#$H/bin/safety#" \
    -e "s#timeout -k 5 30#timeout -k 1 2#" "$SEL" > $H/sel
grep -q "$H/bin/probe" $H/sel || { echo "FAIL harness: probe path not replaced"; exit 1; }
fails=0; total=0
run() { # mode -> sets OUT, RC, CALLS
  : > $H/log
  OUT=$(PATH=$H/bin:$PATH PROBE_HANG=${HANG:-100} STUB_LOGINCTL=${LOGINCTL:-} STUB_LOCKED=${LOCKED:-no} STUB_OWNER=${OWNER:-false} PROBE_MODE=$1 PROBE_LOG=$H/log DISPLAY=:$N XDG_RUNTIME_DIR=$H/run HOME=$H UNITY_LOW_GFX_MODE= bash $H/sel 2>&1); RC=$?
  CALLS=$(wc -l < $H/log)
}
check() { # name cond
  total=$((total+1))
  if eval "$2"; then echo "PASS $1"; else echo "FAIL $1 (rc=$RC calls=$CALLS out=$(echo "$OUT" | head -1) cache=$(cat $H/run/unity/compiz-supports-3d 2>/dev/null))"; fails=$((fails+1)); fi
}
C=$H/run/unity/compiz-supports-3d
XID="$(cat /proc/sys/kernel/random/boot_id) :$N $XPID $(awk '{print $22}' /proc/$XPID/stat)"

rm -rf $H/run/unity; run ok;   check "rc0 probed and stored true"        '[ $RC = 0 ] && [ $CALLS = 1 ] && [ "$(cat $C)" = "$XID true" ]'
run hang;                      check "restart reuses stored value"       '[ $RC = 0 ] && [ $CALLS = 0 ] && echo "$OUT" | grep -q "ubuntu:unity'"'"'"'
rm -rf $H/run/unity; run no;   check "rc1 stored false, low-gfx"         '[ $RC = 0 ] && [ "$(cat $C)" = "$XID false" ] && echo "$OUT" | grep -q unity-lowgfx'
run ok;                        check "stored false reused"               '[ $CALLS = 0 ] && echo "$OUT" | grep -q unity-lowgfx'
rm -rf $H/run/unity; run nodisplay; check "rc5 not stored, low-gfx"      '[ $RC = 0 ] && [ ! -e $C ] && echo "$OUT" | grep -q unity-lowgfx'
rm -rf $H/run/unity; run segv; check "probe killed by SIGSEGV not stored" '[ $RC = 0 ] && [ ! -e $C ]'
rm -rf $H/run/unity; run hang; check "timeout not stored, low-gfx"       '[ $RC = 0 ] && [ ! -e $C ] && echo "$OUT" | grep -q unity-lowgfx'
mkdir -p $H/run/unity; echo "garbage" > $C; run ok; check "garbage content re-probed" '[ $CALLS = 1 ] && [ "$(cat $C)" = "$XID true" ]'
: > $C; run ok;                check "empty file re-probed"              '[ $CALLS = 1 ] && [ "$(cat $C)" = "$XID true" ]'
echo "$XID maybe" > $C; run ok; check "bad value re-probed"              '[ $CALLS = 1 ] && [ "$(cat $C)" = "$XID true" ]'
echo "other-boot :$N 1 2 true" > $C; run no; check "other X server re-probed" '[ $CALLS = 1 ] && [ "$(cat $C)" = "$XID false" ]'
rm -rf $H/run/unity; mkdir -p $H/run/unity; chmod 0555 $H/run/unity; run ok
check "read-only cache dir: starts, 3D, nothing stored" '[ $RC = 0 ] && [ ! -e $C ] && echo "$OUT" | grep -q "ubuntu:unity'"'"'"'
chmod 0755 $H/run/unity
rm -f $XLOCK; rm -rf $H/run/unity; run ok; check "no X lock file: probes, stores nothing" '[ $RC = 0 ] && [ $CALLS = 1 ] && [ ! -e $C ]'
rm -rf $H/run/unity; printf '%10d\n' $XPID > $XLOCK; run ok
t0=$(date +%s); HANG=6 LOCKED=yes OWNER=false run hang; el=$(($(date +%s)-t0))
check "locked, no locker owns the name: stored value ignored, unbounded probe as before" '[ $CALLS = 1 ] && [ $el -ge 6 ] && [ "$(cat $C)" = "$XID true" ]'
LOCKED=yes OWNER=true run hang;  check "locked, another locker owns the name: stored value used" '[ $CALLS = 0 ] && [ $RC = 0 ]'
LOCKED=no OWNER=false run hang;  check "unlocked: stored value used" '[ $CALLS = 0 ] && [ $RC = 0 ]'
t0=$(date +%s); HANG=6 LOGINCTL=fail run hang; el=$(($(date +%s)-t0))
check "loginctl fails: guarded, unbounded probe as before" '[ $CALLS = 1 ] && [ $el -ge 6 ]'
t0=$(date +%s); HANG=6 LOGINCTL=nodisplay run hang; el=$(($(date +%s)-t0))
check "no Display session: guarded, unbounded probe as before" '[ $CALLS = 1 ] && [ $el -ge 6 ]'
echo "checks: $total"
echo "failures: $fails"
