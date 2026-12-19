#!/bin/sh
# probe.sh LABEL - verifier: list notify-osd windows with map state and geometry, and take a screenshot
L=$1
echo "  [probe $L] $(date -u +%T.%N | cut -c1-12)Z"
for w in $(xwininfo -root -children | awk '/notify-osd/{print $1}'); do
  st=$(xwininfo -id $w | awk -F': *' '/Map State/{print $2}')
  geo=$(xwininfo -id $w | awk '/-geometry/{print $2}')
  echo "  [probe $L] window $w notify-osd map=$st geometry=$geo"
done
n=0; for w in $(xwininfo -root -children | awk '/notify-osd/{print $1}'); do xwininfo -id $w | grep -q IsViewable && n=$((n+1)); done
echo "  [probe $L] viewable notify-osd windows: $n"
/tmp/xshot /tmp/out/$L.ppm
