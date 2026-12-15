#!/bin/bash
# install.sh - UNITY-20261214-002: run trace/execs.bt as a system service from early boot (before lightdm), output to
# /var/log/t002/execs-<boot>.txt. Debug only; removed by restoring Clean-2.
set -u
sudo install -D -m644 ~/p1/execs.bt /usr/local/share/t002/execs.bt
sudo mkdir -p /var/log/t002
sudo tee /etc/systemd/system/t002-execs.service > /dev/null <<'U'
[Unit]
Description=UNITY-20261214-002 exec trace
DefaultDependencies=no
After=local-fs.target
Before=display-manager.service
[Service]
ExecStart=/bin/sh -c 'exec /usr/bin/bpftrace -B line /usr/local/share/t002/execs.bt > /var/log/t002/execs-$(date -u +%%Y%%m%%dT%%H%%M%%SZ).txt 2>&1'
[Install]
WantedBy=multi-user.target
U
sudo systemctl daemon-reload && sudo systemctl enable t002-execs.service && echo installed
