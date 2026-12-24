#!/bin/bash
# cmpdeb.sh OLD_DIR NEW_DIR - compare the debs of two builds by content: every file's sha256 and mode, the control
# fields and the maintainer scripts. Prints only what differs.
set -u
T=$(mktemp -d /tmp/claude-1000/-home-claude/d31cb586-8594-4ec3-b37b-c4e4bf6e105b/scratchpad/cmp.XXXXXX)
for f in "$2"/*.deb "$2"/*.ddeb; do
	n=$(basename "$f"); o="$1/$n"
	echo "== $n"
	[ -e "$o" ] || { echo "   not in the old build"; continue; }
	echo "   old $(sha256sum < "$o" | cut -c1-16)  new $(sha256sum < "$f" | cut -c1-16)"
	for s in old new; do
		[ $s = old ] && p=$o || p=$f
		mkdir -p "$T/$n/$s/data" "$T/$n/$s/ctl"
		dpkg-deb -x "$p" "$T/$n/$s/data"; dpkg-deb -e "$p" "$T/$n/$s/ctl"
		(cd "$T/$n/$s/data" && find . \( -type f -o -type l \) -printf '%M %p ' -exec sh -c 'if [ -L "$1" ]; then readlink "$1"; else sha256sum < "$1" | cut -c1-64; fi' _ {} \; | sort -k2) > "$T/$n/$s.files"
		(cd "$T/$n/$s/ctl" && for c in *; do [ "$c" = md5sums ] && continue; echo "--- $c"; cat "$c"; done) > "$T/$n/$s.ctl"
	done
	echo "   files: old $(wc -l < "$T/$n/old.files"), new $(wc -l < "$T/$n/new.files"); differing:"
	diff "$T/$n/old.files" "$T/$n/new.files" | grep '^[<>]' | awk '{print "     " $1 " " $3}' | sort -u
	echo "   control files differing:"
	diff "$T/$n/old.ctl" "$T/$n/new.ctl" | grep '^[<>]' | sed 's/^/     /'
done
rm -rf -- "${T:?}"
