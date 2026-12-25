#!/bin/bash
# exact.sh - proof by construction for UNITY-20261224-006: on upstream's tag xorg-server-21.1.22, the 81 carried
# upstream patches (git apply, in series order) plus the commits of 21.1.22..21.1.26 that are NOT carried
# (cherry-picked afterwards, in upstream order) must give exactly the tree of tag xorg-server-21.1.26.
set -u
S=/srv/build/A-1224-006; P=/home/claude/work/a/unity-distro-1224-006/packages/xorg-server/debian/patches
rm -rf -- "${S:?}/exact"; git clone -q "$S/xserver.git" "$S/exact" || exit 1; cd "$S/exact" || exit 1
git checkout -q -b t xorg-server-21.1.22; git config user.email a@invalid; git config user.name a
n=0; : > "$S/exact-taken.txt"
for f in $(grep -E "^upstream-21\.1" "$P/series"); do
	sha=$(sed -n '1s/^From \([0-9a-f]\{40\}\) .*/\1/p' "$P/$f")
	if ! git apply --index "$P/$f" 2> "$S/exact-err.txt"; then echo "DOES NOT APPLY on upstream's tree: $f: $(head -2 "$S/exact-err.txt" | tr '\n' ' ')"; exit 1; fi
	git commit -q -m "carried $f"; n=$((n+1)); echo "${sha:-none:$f}" >> "$S/exact-taken.txt"
done
echo "carried patches applied on tag xorg-server-21.1.22: $n ($(grep -c '^none' "$S/exact-taken.txt") without a commit id in their first line)"
echo "difference to tag xorg-server-21.1.26 with the carried patches only:"
git diff --stat HEAD xorg-server-21.1.26 | tail -1
git diff --name-only HEAD xorg-server-21.1.26 | tr '\n' ' '; echo
echo "adding the commits of the range that are not carried:"
for c in $(git rev-list --reverse xorg-server-21.1.22..xorg-server-21.1.26); do
	grep -q "^$c$" "$S/exact-taken.txt" && continue
	if git cherry-pick --allow-empty --keep-redundant-commits "$c" > /dev/null 2>&1; then echo "  added    $(git log -1 --format='%h %s' "$c" | cut -c1-90)"
	else echo "  CONFLICT $(git log -1 --format='%h %s' "$c" | cut -c1-90)"; git cherry-pick --abort 2> /dev/null; fi
done
echo "difference to tag xorg-server-21.1.26 after that:"
git diff --stat HEAD xorg-server-21.1.26 | tail -3
if git diff --quiet HEAD xorg-server-21.1.26; then echo "RESULT: the tree equals xorg-server-21.1.26"; else echo "RESULT: the tree DIFFERS"; fi
