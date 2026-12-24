#!/bin/bash
# probe.sh TAG ADDR_CLOSED ADDR_END_PHASE [ADDR_IN_MAIN] - as mike on target: passive kernel uprobes (tracefs) on the session manager's
# "closed" handler and on end_phase(); a system unit copies the trace to disk and lives until the late shutdown.
S() { echo 2020 | sudo -S -p "" "$@"; }; B=/usr/lib/x86_64-linux-gnu/cinnamon-session/cinnamon-session-binary; O=/home/mike/c14/$1.probe; T=/sys/kernel/tracing
P=$(pgrep -u mike -x cinnamon-sessio | head -1); echo "$(date -u +%FT%TZ) $1 $(dpkg-query -W -f '${Version}' cinnamon-session) manager pid $P boot $(uptime -s)" > $O.head; : > $O
S sh -c "echo 0 > $T/events/c14/enable 2>/dev/null; echo > $T/uprobe_events 2>/dev/null; echo 'p:c14/closed $B:$2' >> $T/uprobe_events && echo 'p:c14/end_phase $B:$3' >> $T/uprobe_events && { [ -z "$4" ] || echo 'p:c14/inmain $B:$4' >> $T/uprobe_events; } && echo 1 > $T/options/record-tgid && echo 1 > $T/events/c14/enable && cat $T/uprobe_events | tr '\n' ' '"
S systemd-run --quiet --collect --unit=c14probe-$1 -p DefaultDependencies=no -p KillMode=mixed sh -c "exec cat $T/trace_pipe >> $O"
sleep 0.5; systemctl is-active c14probe-$1
