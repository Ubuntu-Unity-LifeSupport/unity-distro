# UNITY-20261214-004 Design Challenger, packaging round for the first publication (2026-12-19)

Reviewed read-only:
- notify-osd b/UNITY-20261214-004 at 8bea43c (the manifest's source_commit);
- sbuild run 5 (build-unity1-c);
- the stock resolute 0.9.35+20.04.20191129-3 .deb, fetched with `apt-get download`;
- rmadison, and the live publication files.

**APPROVE.** No finding blocks the first publication. The notes are not required changes.

1. **Version.** rmadison lists -3 in resolute and -4 in the next Ubuntu series (stonking, tenacious) and in Debian
   unstable. `dpkg --compare-versions` gives -3 < -3+unity1 < -4. apt prefers ours on resolute, and a later series' -4
   replaces it cleanly; -4 changes only debian/tests, and the fix would have to be carried forward. As with any +unityN
   version, ours also outranks a resolute -3ubuntu0.1 / -3build1, which is monitoring under §6, not a gate condition.
   The version_safety SAFE measurement is a gate step.
2. **Build-Depends.**
   - autopoint is required: AM_GNU_GETTEXT makes autoreconf run `autopoint --force`, which copies
     `po/Makefile.in.in`.
   - gettext supplies msgfmt; intltool already pulls it in, but declaring it directly is correct.
   - Both are 0.23.2-1 from resolute/main.
   - Binary relationships match stock exactly, with no Breaks or Conflicts.
   - notify-osd-dbgsym is the automatic debhelper .ddeb; we already publish .ddebs.
3. **debian/rules.** The nocheck guard is correct, a test failure fails the build, and the sbuild log shows test-held
   PASS. Overriding dh_auto_test skips its own cross-build check, so a cross build without nocheck would try to run a
   host-arch binary. This does not affect our native amd64 builds; not changed.
4. **Contents.** The only addition to stock is `usr/share/locale/ru/LC_MESSAGES/notify-osd.mo`; Installed-Size goes
   from 745 to 766. Conffiles, maintainer scripts and the autostart file are byte-identical. No other resolute package
   ships notify-osd.mo.
5. **Headers and changelog.** Patch 0002 has a Description, Forwarded: no and Assisted-by, with no Signed-off-by and no
   LP: closer. The changelog is for resolute, with a UTC trailer and bullets that match the diff.
6. **Lintian.**
   - `build-depends-on-obsolete-package gnome-common` and `killall-is-dangerous` come from stock.
   - `no-qa-in-changelog` is new and cosmetic: Maintainer stays "Debian QA Group", as our other carried Debian packages
     keep their original Maintainer.
7. **Risk.**
   - Upgrade from stock adds one file. The stock postinst kills running notify-osd, so anything held in memory at
     upgrade time is lost; this comes from stock.
   - Downgrade to -3 removes only the .mo.
   - ubuntu-unity-desktop depends on notify-osd without a version, and notify-osd still Provides notification-daemon.
   - The docs/PATCHES.md row is to be added in the task branch before the merge request.
