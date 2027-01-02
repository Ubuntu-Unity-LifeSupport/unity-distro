#!/bin/bash
# folders.sh - target: which folders each installed theme has
dpkg-query -W light-themes unity-tweak-tool
for d in /usr/share/themes/*/; do echo "$(basename "$d"): $(ls "$d" | tr '\n' ' ')"; done
