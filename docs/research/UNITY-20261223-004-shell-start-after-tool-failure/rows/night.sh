#!/bin/bash
# night.sh - builder: rows of UNITY-20261223-004 part 1 that name no lock, each one a fresh boot; results on builder as they come. Never stops for a bad login: that is what is asked. Ends with the drop-in gone.
RUN=n1223004; . ~/work/b/rows-ready/lib.sh; W=~/work/b/1223-004/rows; F=$OUT/results.txt
ssh $G 'mkdir -p ~/rows/sel'; scp -q $W/{old.sh,new.sh,stub,put.sh,state.sh} $G:rows/sel/
g() { ssh $G "export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus XDG_RUNTIME_DIR=/run/user/1000; $*"; }
boot() { local o; o=$(bootid); su_g systemctl reboot 2>/dev/null; sleep 4; newboot "$o"; sleep ${1:-75}; }
row() { local n=$1 v=$2 s=$3 c=$4 u=${5:-mike}; if [ $v = off ]; then su_g sh /home/mike/rows/sel/put.sh off; else su_g sh /home/mike/rows/sel/put.sh $v $s $c > /dev/null; fi; boot $6; say "row $n ($v, setter $s, check $c)"; ssh $G "bash ~/rows/sel/state.sh $u $n" 2>&1 | tee -a $F; su_g "journalctl -b --no-pager -o short-precise" > $OUT/$n-journal.txt; }
row plain off - -; row n-real new real real; row n-fail new fail real; row n-term new term real; row n-once new once real; row n-check new real fail
row o-real old real real; row o-once old once real; row o-fail old fail real mike 150; row o-check old real fail mike 150
g gsettings set com.canonical.Unity lowgfx true; sleep 5; row low-real new real real; g gsettings set com.canonical.Unity lowgfx false; sleep 5
for i in 1 2 3 4 5 6 7 8 9 10; do g gsettings set com.canonical.Unity lowgfx true; sleep 1; g '~/rows/setter-new unity'; g dconf write /org/compiz/current-profile "\"'unity'\""; sleep 1; row low-$i new fail real; g gsettings set com.canonical.Unity lowgfx false; sleep 4; done; g gsettings reset com.canonical.Unity lowgfx
# half-imported profile: kept as known, most of its keys gone
g 'dconf dump /org/compiz/profiles/ > ~/rows/sel/profiles.dconf; dconf reset -f /org/compiz/profiles/unity/plugins/unityshell/; dconf reset /org/compiz/profiles/unity/plugins/core/active-plugins'; row half-new new real real; row half-check new real fail; g 'dconf load /org/compiz/profiles/ < ~/rows/sel/profiles.dconf'
# the shell's plugin switched off by hand
P=/org/compiz/profiles/unity/plugins/core/active-plugins; g "dconf read $P > ~/rows/sel/active"; g "python3 -c \"import ast,os;l=ast.literal_eval(open(os.path.expanduser('~/rows/sel/active')).read());l.remove('unityshell');print(l)\" > ~/rows/sel/active-off; dconf write $P \"\$(cat ~/rows/sel/active-off)\""; row off-real new real real; g "dconf write $P \"\$(cat ~/rows/sel/active-off)\""; row off-check new real fail; g "dconf write $P \"\$(cat ~/rows/sel/active)\""
# a new user's first login, tool failing; automatic login changed for these boots only
su_g "useradd -m -s /bin/bash rowsnew"; ssh $G 'printf "[Seat:*]\nautologin-user=rowsnew\n" > /tmp/zz-rowsnew.conf'; su_g install -m 644 /tmp/zz-rowsnew.conf /etc/lightdm/lightdm.conf.d/zz-rowsnew.conf; row new-user new fail real rowsnew 120; row new-user2 new real real rowsnew 90
su_g rm -f /etc/lightdm/lightdm.conf.d/zz-rowsnew.conf; su_g sh /home/mike/rows/sel/put.sh off; boot; ssh $G 'bash ~/rows/sel/state.sh mike end' | tee -a $F; say "NIGHT 1223-004 DONE"
