#!/bin/bash
# testtheme.sh make|remove - test machine, as mike (UNITY-20261225-003): a small icon theme in the user's directory as
# the control for the rule "a link to a generic picture counts as no icon":
#   indicator-keyboard-En-1.svg  a real file (copied from ubuntu-mono-dark)        -> must stay the theme's icon
#   indicator-keyboard-En-2.svg  a link to indicator-keyboard-En-1.svg (a letter)   -> must stay the theme's icon
#   indicator-keyboard-Ru.svg    a link to generic.svg (names no layout)            -> must be drawn by the indicator
T=/home/mike/.local/share/icons/p3-links
if [ "$1" = remove ]; then rm -rf -- "${T:?}"; echo "removed: $(ls -d $T 2>&1 | tail -1)"; exit 0; fi
mkdir -p $T/22x22/panel
printf '[Icon Theme]\nName=p3-links\nComment=test theme of UNITY-20261225-003\nInherits=Adwaita,hicolor\nDirectories=22x22/panel\n\n[22x22/panel]\nSize=22\nContext=Status\nType=Fixed\n' > $T/index.theme
cp /usr/share/icons/ubuntu-mono-dark/status/22/indicator-keyboard-En-1.svg $T/22x22/panel/
cp /usr/share/icons/Yaru/22x22/panel/language.svg $T/22x22/panel/generic.svg
ln -sf indicator-keyboard-En-1.svg $T/22x22/panel/indicator-keyboard-En-2.svg
ln -sf generic.svg $T/22x22/panel/indicator-keyboard-Ru.svg
ls -la $T/22x22/panel | awk 'NR>1{print "  " $9, $10, $11}'
