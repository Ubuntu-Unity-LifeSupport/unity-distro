#!/bin/bash
# tapread.sh TAG - builder: fetch the pictures of tapdigit.py and say per kind how often the Dash area changed against
# the first tap picture's window state (the Dash covers the left part of the screen) - read as: mean brightness of the
# launcher-side strip; the sheet rows/TAG.png is for the eye.
cd /home/claude/work/a/1225-008 || exit 1; T=$1
scp -q "target:p4/$T-quick*.png" "target:p4/$T-tap*.png" pics/
montage pics/$T-quick?.png pics/$T-tap?.png -resize 320x -tile 6x2 -geometry +2+2 rows/$T.png
