#!/usr/bin/env python3
"""Has Ubuntu moved past the versions our published packages are based on?

Read-only (UNITY-20261222-005). For every source package in our served
Packages index it takes the newest published version, strips our `+unityN`
suffix to get the base version, and compares that base with the version of
the same source in the target series' pockets of the Ubuntu archive
(release, -updates, -security, -proposed), read from the archive's public
Sources indexes.

  security_base_check.py                    # the live repository, resolute
  security_base_check.py --index-dir DIR    # Sources files fetched before
  security_base_check.py --debian           # also: newer upstream in Debian

A source whose -updates or -security version is newer than our base is
printed as MOVED with the places to read: Ubuntu's CVE tracker for the
source, the Launchpad page of the newer upload and its changelog. A newer
version in -proposed alone is printed as PROPOSED. The script decides
nothing and changes nothing; what a newer upload means for us is judged by
a person (docs/TESTING.md, "Ubuntu's updates of our bases").

With --debian it also reads Debian unstable's Sources index and prints, as
DEBIAN-NEWER, every source whose upstream version there is newer than the
upstream version of our base. That is a hint to read Debian's changelog and
security tracker, nothing more; it matters most where we carry upstream
fixes ahead of Ubuntu (xorg-server) and so depend on upstream's releases.

Not covered: upstream releases that Debian has not packaged, and sources
that are neither in the target series nor in Debian; the latter are listed
so that they are looked at by hand.

Exit status: 0 nothing moved, 1 at least one MOVED, 2 an index could not be
read (the answer is then incomplete and says so).
"""

import argparse
import gzip
import lzma
import os
import re
import subprocess
import sys
import urllib.request

DEFAULT_PACKAGES = "/srv/aptly/public/dists/resolute/main/binary-amd64/Packages.gz"
DEFAULT_ARCHIVE = "http://archive.ubuntu.com/ubuntu"
DEFAULT_DEBIAN = "http://deb.debian.org/debian"
COMPONENTS = ("main", "universe", "restricted", "multiverse")
POCKETS = ("", "-updates", "-security", "-proposed")
SUFFIX = re.compile(r"\+unity\d+$")


def newer(a, b):
    """True if Debian version a is strictly newer than b."""
    return subprocess.call(["dpkg", "--compare-versions", a, "gt", b]) == 0


def newest(versions):
    best = None
    for version in versions:
        if best is None or newer(version, best):
            best = version
    return best


def paragraphs(text):
    for block in text.split("\n\n"):
        fields = {}
        for line in block.split("\n"):
            if line and not line[0].isspace() and ":" in line:
                key, value = line.split(":", 1)
                fields[key] = value.strip()
        if fields:
            yield fields


def published_sources(packages_text):
    """{source: newest published source version} from a binary Packages index."""
    found = {}
    for fields in paragraphs(packages_text):
        if "Package" not in fields or "Version" not in fields:
            continue
        source, version = fields["Package"], fields["Version"]
        if "Source" in fields:
            match = re.match(r"(\S+)(?:\s+\((\S+)\))?$", fields["Source"])
            if match:
                source = match.group(1)
                version = match.group(2) or version
        found.setdefault(source, set()).add(version)
    return {source: newest(versions) for source, versions in found.items()}


def base_version(version):
    """(base, carried): our version without the +unityN suffix."""
    base = SUFFIX.sub("", version)
    return base, base != version


def archive_versions(sources_text, names):
    """{source: [versions]} for the named sources in one Sources index."""
    found = {}
    for fields in paragraphs(sources_text):
        name = fields.get("Package")
        if name in names and "Version" in fields:
            found.setdefault(name, []).append(fields["Version"])
    return found


def upstream_part(version):
    """The upstream version: no epoch, no Debian revision."""
    version = version.split(":", 1)[-1]
    return version.rsplit("-", 1)[0] if "-" in version else version


def debian_newer(ours, debian):
    """Rows for sources whose upstream version in Debian is newer than our base's.
    debian: {source: version}."""
    rows = []
    for source in sorted(ours):
        if source not in debian:
            continue
        base, _ = base_version(ours[source])
        if newer(upstream_part(debian[source]), upstream_part(base)):
            rows.append((source, "DEBIAN-NEWER", base, f"unstable has {debian[source]}", [
                f"https://security-tracker.debian.org/tracker/source-package/{source}",
                f"https://tracker.debian.org/pkg/{source}",
            ]))
    return rows


def pool_prefix(source):
    return source[:4] if source.startswith("lib") else source[:1]


def links(source, version, component):
    plain = version.split(":", 1)[-1]
    return [
        f"https://ubuntu.com/security/cves?package={source}",
        f"https://launchpad.net/ubuntu/+source/{source}/{version}",
        f"https://changelogs.ubuntu.com/changelogs/pool/{component}/{pool_prefix(source)}/{source}/"
        f"{source}_{plain}/changelog",
    ]


def judge(ours, pockets):
    """ours: {source: published version}; pockets: {pocket: {source: (version, component)}}.
    Returns rows (source, state, base, detail, links), sorted by source."""
    rows = []
    for source in sorted(ours):
        base, carried = base_version(ours[source])
        seen = {pocket: pockets.get(pocket, {}).get(source) for pocket in POCKETS}
        if not any(seen.values()):
            rows.append((source, "NOT-IN-SERIES", base, "not in the series' archive; look at its origin by hand", []))
            continue
        moved = [(pocket, *seen[pocket]) for pocket in ("-updates", "-security")
                 if seen[pocket] and newer(seen[pocket][0], base)]
        proposed = seen["-proposed"] if seen["-proposed"] and newer(seen["-proposed"][0], base) else None
        notes = []
        if not carried:
            notes.append("ours has no +unity suffix")
        release = seen[""]
        if not moved and base not in [entry[0] for entry in seen.values() if entry]:
            notes.append("base is in none of the series' pockets"
                         + (f" (release has {release[0]})" if release else ""))
        if moved:
            version, component = moved[0][1], moved[0][2]
            for _, other, where in moved[1:]:
                if newer(other, version):
                    version, component = other, where
            detail = "; ".join(f"{p or 'release'} has {v}" for p, v, _ in moved)
            rows.append((source, "MOVED", base, detail, links(source, version, component)))
        elif proposed:
            rows.append((source, "PROPOSED", base, f"-proposed has {proposed[0]}",
                         links(source, proposed[0], proposed[1])))
        else:
            rows.append((source, "OK", base, "; ".join(notes), []))
    return rows


def read_text(path_or_url):
    if re.match(r"https?://", path_or_url):
        request = urllib.request.Request(path_or_url, headers={"User-Agent": "apt-index-reader"})
        data = urllib.request.urlopen(request, timeout=120).read()
    else:
        with open(path_or_url, "rb") as handle:
            data = handle.read()
    if path_or_url.endswith(".gz"):
        data = gzip.decompress(data)
    elif path_or_url.endswith(".xz"):
        data = lzma.decompress(data)
    return data.decode("utf-8", "replace")


def load_pockets(names, series, archive, index_dir):
    """Returns ({pocket: {source: (version, component)}}, [errors])."""
    pockets, errors = {}, []
    for pocket in POCKETS:
        for component in COMPONENTS:
            name = f"{series}{pocket}_{component}_Sources.xz"
            where = (os.path.join(index_dir, name) if index_dir
                     else f"{archive}/dists/{series}{pocket}/{component}/source/Sources.xz")
            try:
                text = read_text(where)
            except Exception as error:  # a missing index makes the answer incomplete, never a guess
                errors.append(f"{series}{pocket}/{component}: {error}")
                continue
            for source, versions in archive_versions(text, names).items():
                best = newest(versions)
                old = pockets.setdefault(pocket, {}).get(source)
                if old is None or newer(best, old[0]):
                    pockets[pocket][source] = (best, component)
    return pockets, errors


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--packages", default=DEFAULT_PACKAGES,
                        help="our served binary Packages index, a file or a URL (default: the live repository)")
    parser.add_argument("--series", default="resolute")
    parser.add_argument("--archive", default=DEFAULT_ARCHIVE)
    parser.add_argument("--index-dir",
                        help="read <series><pocket>_<component>_Sources.xz from this directory instead of the archive")
    parser.add_argument("--debian", action="store_true",
                        help="also read Debian unstable and print sources with a newer upstream version there")
    parser.add_argument("--debian-archive", default=DEFAULT_DEBIAN)
    parser.add_argument("--all", action="store_true", help="print the OK rows too")
    args = parser.parse_args(argv)

    try:
        ours = published_sources(read_text(args.packages))
    except Exception as error:
        print(f"security_base_check: cannot read {args.packages}: {error}", file=sys.stderr)
        return 2
    pockets, errors = load_pockets(set(ours), args.series, args.archive, args.index_dir)
    rows = judge(ours, pockets)
    if args.debian:
        where = (os.path.join(args.index_dir, "debian_unstable_main_Sources.xz") if args.index_dir
                 else f"{args.debian_archive}/dists/unstable/main/source/Sources.xz")
        try:
            found = archive_versions(read_text(where), set(ours))
            rows += debian_newer(ours, {source: newest(versions) for source, versions in found.items()})
        except Exception as error:
            errors.append(f"debian unstable/main: {error}")
    counts = {}
    for source, state, base, detail, where in rows:
        counts[state] = counts.get(state, 0) + 1
        if state == "OK" and not args.all and not detail:
            continue
        print(f"{state:14s} {source}  base {base}" + (f"  ({detail})" if detail else ""))
        for link in where:
            print(f"               {link}")
    print(f"{len(ours)} published sources against {args.series}: "
          + ", ".join(f"{counts[state]} {state}" for state in sorted(counts)))
    for error in errors:
        print(f"INCOMPLETE: index not read: {error}")
    if errors:
        return 2
    return 1 if counts.get("MOVED") else 0


if __name__ == "__main__":
    sys.exit(main())
