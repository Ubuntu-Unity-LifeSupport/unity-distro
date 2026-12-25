#!/bin/bash
# extra-read.sh - on builder, in the directory of the fetched pictures (UNITY-20261225-004): the numbers of
# raw/extra-x1-read.txt. For us and ru: how far the "Dash open, then Super+F" picture is from the files lens picture of
# the lens run (g1-02) and from the Dash as the Super tap opened it, in the lens bar and search hint region; and for
# Super+D the change of the Dash area and of the desktop's type-ahead box against the reference picture.
R="330x75+110+48"; m() { compare -metric RMSE \( "$1" -crop $3 \) \( "$2" -crop $3 \) null: 2>&1 | sed 's/.*(\(.*\))/\1/'; }
for l in us ru; do echo "$l: dash-open then Super+F: files-lens distance $(m g1-02-us-key_f.png x1-$l-dashopen_f.png $R), home-view distance from the tap picture $(m x1-$l-dash.png x1-$l-dashopen_f.png $R); Super+D: dash area $(m x1-$l-ref.png x1-$l-super_d.png 500x300+80+60) desktop box $(m x1-$l-ref.png x1-$l-super_d.png 260x60+1020+740)"; done
