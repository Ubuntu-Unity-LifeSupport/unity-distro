#!/bin/bash
# vrow.sh - builder (UNITY-20261225-008): the 32-press row "Super, then the letter after D" (noswitch-shot.py, us
# layout, no switch, no tracer) on older unity versions on target, then back to +unity28.
# For each version: stop if ~/coordinator/PAUSE exists; simulate and show the summary line; install with --no-remove;
# new login; row; fetch the pictures; read them.
cd /home/claude/work/a/1225-004/t8 || exit 1
B=7.7.1+26.04.20260306-0ubuntu3
m() { compare -metric RMSE \( "$1" -crop $3 \) \( "$2" -crop $3 \) null: 2>&1 | sed 's/.*(\(.*\))/\1/'; }
inst() {
  test ! -e /home/claude/coordinator/PAUSE || { echo "PAUSE file present, stopping before $1"; exit 3; }
  V=$B+$1
  ssh target "sudo apt-get install -s --no-remove --allow-downgrades unity=$V unity-services=$V unity-schemas=$V libunity-core-6.0-9=$V unity-uwidgets=$V 2>&1 | LC_ALL=C grep -i 'remov\|удал' | tail -2"
  ssh target "sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-remove --allow-downgrades unity=$V unity-services=$V unity-schemas=$V libunity-core-6.0-9=$V unity-uwidgets=$V 2>&1 | tail -1; dpkg-query -W -f '\${Package} \${Version}\n' unity libunity-core-6.0-9"
  ssh target "bash ~/p4/relogin.sh 2>&1 | tail -3"
}
row() {
  T=$1
  ssh target "cd ~/p4; I=\$(loginctl list-sessions --no-legend | awk '\$3==\"mike\" && \$4==\"seat0\"{print \$1}'); echo \"locked \$(loginctl show-session \$I -p LockedHint --value)\"; python3 noswitch-shot.py $T 8 2>&1 | tail -3"
  scp -q "target:p4/$T-*.png" pics/; echo "pictures $(ls pics/$T-*.png | wc -l)"
  for d in 0.02 0.05 0.15 0.3; do n=0; k=0; b=0
    for f in pics/$T-$d-*.png; do k=$((k+1)); v=$(m pics/$T-ref.png $f 500x300+80+60); w=$(m pics/$T-ref.png $f 260x60+1020+740)
      awk "BEGIN{exit !($v > 0.05)}" && n=$((n+1)); awk "BEGIN{exit !($w > 0.05)}" && b=$((b+1)); done
    echo "$T: us, no switch, no tracer, letter $d s after Super: Dash opened $n of $k; letter in the desktop's box $b of $k"
  done
}
ssh target 'touch ~/.dirty; sleep 1; pidof bpftrace || echo "no tracer running"'
for u in unity27 unity25; do echo "=== $u $(date -u +%FT%TZ)"; inst $u; row v$u; done
echo "=== back to unity28 $(date -u +%FT%TZ)"; inst unity28; row vunity28b
echo "=== done $(date -u +%FT%TZ)"
