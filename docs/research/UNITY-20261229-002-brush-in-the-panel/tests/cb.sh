#!/bin/bash
# cb.sh N [off] - builder side of coldbrush.sh
until ssh -o ConnectTimeout=3 target true 2>/dev/null; do sleep 2; done
echo "cold start $1, boot $(ssh target uptime -s)"; ssh target 'bash p4/coldbrush.sh'
[ "$2" = off ] && { ssh target 'echo 2020 | sudo -S -p "" systemctl poweroff'; sleep 8; }; true
