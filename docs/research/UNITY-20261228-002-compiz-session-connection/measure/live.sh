#!/bin/bash
# live.sh: live check of the published compiz +unity5 on target. The tested files are installed already, so: update, candidate from our repository, the fetched files against the tested ones, reinstallation from the repository, new login, stack, smoke
test ! -e ~/coordinator/PAUSE || exit 3
W=~/work/a/1228-002; R=~/work/a/unity-distro-1228-002/docs/research/UNITY-20261228-002-compiz-session-connection/raw; P="compiz compiz-core compiz-gnome compiz-plugins-default libcompizconfig0 libdecoration0t64"
ssh target "S() { echo 2020 | sudo -S -p '' \"\$@\"; }; S apt-get update 2>&1 | tail -1; apt-cache policy compiz-core | sed -n 2,6p; mkdir -p ~/p9live && cd ~/p9live && apt-get download $P 2>&1 | tail -1; sha256sum *.deb; S apt-get install -s --reinstall --no-remove $P | grep -i 'upgraded\|^Remv'; S env DEBIAN_FRONTEND=noninteractive apt-get install -y --reinstall --no-remove $P 2>&1 | grep -i 'upgraded\|^E:\|^Get'; echo install rc=\${PIPESTATUS[0]}" > $R/live-install.txt 2>&1
cut -c1-170 $R/live-install.txt
echo "fetched files equal to the tested build: $(diff <(grep '^[0-9a-f]\{64\}' $R/live-install.txt | sed 's/  .*_[0-9]*%3a/&/; s/_1%3a/_/; s/%2b/+/g' | awk '{print $1}' | sort) <(awk '{print $1}' $R/debs-sha256-builder.txt | sort) > /tmp/claude-1000/-home-claude/d31cb586-8594-4ec3-b37b-c4e4bf6e105b/scratchpad/dl && echo yes || echo NO)"
ssh target 'S() { echo 2020 | sudo -S -p "" "$@"; }; S cp -p /root/50-autologin.conf.aside /etc/lightdm/lightdm.conf.d/50-autologin.conf; S systemctl restart lightdm; for i in $(seq 1 40); do pgrep -u mike -x compiz > /dev/null && break; sleep 1; done; sleep 28; p=$(pgrep -u mike -x compiz | head -1); echo "compiz $p $(dpkg-query -W -f "\${Version}" compiz-core), deleted libraries mapped: $(S grep "(deleted)" /proc/$p/maps | grep -c "\.so"); compiz crash files: $(ls /var/crash | grep -c compiz.1001)"'
python3 ~/coordinator/tools/stackcmp.py target | tail -2 | tee $R/live-stackcmp.txt
(cd ~/unity-distro && bash scripts/smoke.sh target > $R/live-smoke.txt 2>&1; echo "smoke rc $?"); diff $R/smoke-before.txt $R/live-smoke.txt && echo "smoke equal to the one before the release"
date -u +%T
