#!/bin/sh
# normalize a capture for comparison: inventory rows and failed units, PIDs removed
sed -n '/== failed user units/,/== app units/p;/== GetClients/,/== cinnamon-session journal/p;/== inventory/,$p' "$1" | sed -E 's/[0-9]+:([a-zA-Z])/P:\1/g; s/pid=[0-9]+/pid=N/; s/^[0-9]+ ppid/N ppid/'
