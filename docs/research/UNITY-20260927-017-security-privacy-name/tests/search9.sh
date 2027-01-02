#!/bin/bash
# search9.sh - target: whole words typed into the search of System Settings, in English, Russian, Ukrainian; what the list shows
cd ~/p4 || exit 1; export XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu
echo "$(date -u +%FT%TZ) $(dpkg-query -W unity-control-center)"
for x in en_US:sharing en_US:security en_US:sound ru:конфиденциальность ru:безопасность ru:доступ uk:конфіденційність uk:безпека; do
  bash rows14.sh open "${x%%:*}" >/dev/null; bash s.sh python3 title14.py find "${x#*:}" >/dev/null; sleep 2
  echo "$x -> $(bash rows14.sh names | grep '^table cell' | sed 's/table cell *//' | paste -sd'|')"
done; bash rows14.sh close
