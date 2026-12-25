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
  security_base_check.py --debian --alert   # the timer's run: report, no action

States, one row per source:

  MOVED          the release pocket, -updates or -security has a version
                 newer than our base. Printed with the places to read:
                 Ubuntu's CVE tracker for the source, the Launchpad page of
                 the newer upload and its changelog. Exit status 1.
  PROPOSED       only -proposed has a newer version.
  BY-HAND        the comparison would mislead: our version has `+unity`
                 inside it and not as its suffix, or the epochs of our base
                 and of the archive's version differ. Compare by hand.
                 Exit status 1 as well: it needs a person.
  NOT-IN-SERIES  the source is in no pocket of the series.
  OK             none of the above; printed only with --all or with a note.

With --debian it also reads Debian unstable's Sources index and prints, as
DEBIAN-NEWER, every source whose upstream version there is newer than the
upstream version of our base. That is a hint to read Debian's changelog and
security tracker, nothing more; it matters most where we carry upstream
fixes ahead of Ubuntu (xorg-server) and so depend on upstream's releases.

Where we carry upstream's releases beyond our base, docs/apt/
carried-upstream.json says up to which upstream version, and for which
version of ours that was written. Debian is then compared with that
version: level is silent, Debian ahead is DEBIAN-NEWER. An entry is
believed only for the base it was written for: if its `since` is newer than
what we publish, if our base version is no longer the base of `since` (a
rebase: the carried patches have to be checked again and the entry written
anew), or if we do not publish the source, it is printed as STALE-CARRIED
and the comparison falls back to the base.

With --alert every MOVED, BY-HAND, PROPOSED, DEBIAN-NEWER and STALE-CARRIED
row is also raised as a coordinator alert (scripts/alerts.py), keyed by
source, state and the other side's version, so that each is raised once and
again only when that version changes. A run that ends with exit status 2,
for whatever reason, counts as failed; three failed runs in a row raise
"base-check-failing". Nothing else is done.

The script decides nothing and changes nothing; what a newer upload means
for us is judged by a person (docs/TESTING.md, "Ubuntu's updates of our
bases").

An index fetched from an archive is accepted only if its size and sha256
are the ones the suite's InRelease file lists, and only if it parses as a
Sources index. That catches a cut-off or replaced answer, not a forged
archive: InRelease's signature is not checked here. Files given with
--index-dir are checked for their form only.

Not covered: upstream releases that Debian has not packaged; notices that
never lead to an upload; a source that Debian has removed or renamed (it is
simply not compared); and whether a later version of ours on the same base
still carries what its carried-upstream entry says, which is the release
verifier's check.

Exit status: 0 nothing moved, 1 at least one MOVED or BY-HAND, 2 the answer
is incomplete or the script itself failed (an index could not be read or was refused, our own index is
empty, dpkg is missing) and says so.
"""

import argparse
import datetime
import fcntl
import gzip
import hashlib
import json
import lzma
import os
import re
import shutil
import subprocess
import sys
import traceback
import urllib.request

DEFAULT_PACKAGES = "/srv/aptly/public/dists/resolute/main/binary-amd64/Packages.gz"
DEFAULT_ARCHIVE = "https://archive.ubuntu.com/ubuntu"
DEFAULT_DEBIAN = "https://deb.debian.org/debian"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEFAULT_CARRIED = os.path.join(ROOT, "docs", "apt", "carried-upstream.json")
ALERT_STATES = ("MOVED", "BY-HAND", "PROPOSED", "DEBIAN-NEWER", "STALE-CARRIED")
FAIL_LIMIT = 3
COMPONENTS = ("main", "universe", "restricted", "multiverse")
POCKETS = ("", "-updates", "-security", "-proposed")
SUFFIX = re.compile(r"\+unity\d+$")
VERSION = re.compile(r"^(?:\d+:)?\d[A-Za-z0-9.+~-]*$")
FIELD = re.compile(r"^[A-Za-z][A-Za-z0-9-]*:")


class BadIndex(Exception):
    pass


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
        if not VERSION.fullmatch(version):
            raise BadIndex(f"our Packages index: {source} has a malformed version {version!r}")
        found.setdefault(source, set()).add(version)
    return {source: newest(versions) for source, versions in found.items()}


def base_version(version):
    """(base, carried): our version without the +unityN suffix."""
    base = SUFFIX.sub("", version)
    return base, base != version


def epoch(version):
    return version.split(":", 1)[0] if ":" in version else "0"


def upstream_part(version):
    """The upstream version: no epoch, no Debian revision."""
    version = version.split(":", 1)[-1]
    return version.rsplit("-", 1)[0] if "-" in version else version


def archive_versions(sources_text, names):
    """{source: [versions]} for the named sources in one Sources index. Raises
    BadIndex when the text is not a Sources index or a version is malformed."""
    stripped = sources_text.strip()
    if stripped and not FIELD.match(stripped.split("\n", 1)[0]):
        raise BadIndex("not a Sources index (first line: %r)" % stripped.split("\n", 1)[0][:60])
    found = {}
    for fields in paragraphs(sources_text):
        if "Package" not in fields or "Version" not in fields:
            raise BadIndex("a paragraph without Package or Version")
        name = fields["Package"]
        if name in names:
            if not VERSION.match(fields["Version"]):
                raise BadIndex(f"{name}: malformed version {fields['Version']!r}")
            found.setdefault(name, []).append(fields["Version"])
    return found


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
        moved = [(pocket, *seen[pocket]) for pocket in ("", "-updates", "-security")
                 if seen[pocket] and newer(seen[pocket][0], base)]
        proposed = seen["-proposed"] if seen["-proposed"] and newer(seen["-proposed"][0], base) else None
        by_hand = []
        if not carried and "+unity" in ours[source]:
            by_hand.append("ours has +unity inside the version, not as its suffix, so no base was derived")
        other_epochs = sorted({epoch(entry[0]) for entry in seen.values() if entry} - {epoch(base)})
        if other_epochs:
            by_hand.append(f"epoch {epoch(base)} in our base, {', '.join(other_epochs)} in the archive")
        notes = []
        if not carried and not by_hand:
            notes.append("ours has no +unity suffix")
        if not moved and base not in [entry[0] for entry in seen.values() if entry]:
            notes.append("base is in none of the series' pockets"
                         + (f" (release has {seen[''][0]})" if seen[""] else ""))
        if moved:
            version, component = moved[0][1], moved[0][2]
            for _, other, where in moved[1:]:
                if newer(other, version):
                    version, component = other, where
            detail = "; ".join(f"{p or 'release'} has {v}" for p, v, _ in moved)
            if proposed and newer(proposed[0], version):
                detail += f"; -proposed has {proposed[0]}"
            rows.append((source, "MOVED", base, "; ".join([detail] + by_hand), links(source, version, component)))
        elif by_hand:
            archive = "; ".join(f"{p or 'release'} has {seen[p][0]}" for p in POCKETS if seen[p])
            rows.append((source, "BY-HAND", base, "; ".join(by_hand + [archive]), []))
        elif proposed:
            rows.append((source, "PROPOSED", base, f"-proposed has {proposed[0]}",
                         links(source, proposed[0], proposed[1])))
        else:
            rows.append((source, "OK", base, "; ".join(notes), []))
    return rows


def load_carried(path):
    """{source: {"upstream": ..., "since": ...}} from the carried-upstream file; {} if there is none."""
    if not path or not os.path.exists(path):
        return {}
    with open(path, encoding="utf-8") as handle:
        data = json.load(handle)
    if not isinstance(data, dict):
        raise ValueError(f"{path}: not an object of sources")
    for source, entry in data.items():
        if not re.fullmatch(r"[a-z0-9][a-z0-9+.-]+", source):
            raise ValueError(f"{path}: {source!r} is not a source package name")
        if not isinstance(entry, dict) or not isinstance(entry.get("since"), str) \
                or not isinstance(entry.get("upstream"), str) or not VERSION.fullmatch(entry["since"]) \
                or not re.fullmatch(r"\d[A-Za-z0-9.+~]*", entry["upstream"]):
            raise ValueError(f"{path}: entry for {source} needs \"upstream\" and \"since\" version strings")
    return data


def debian_newer(ours, debian, carried=None):
    """Rows for sources whose upstream version in Debian is newer than what we have: our base's upstream
    version, or the upstream version the carried-upstream file says we carry. debian: {source: version}."""
    carried = carried or {}
    rows = []
    for source in sorted(set(carried) - set(ours)):
        rows.append((source, "STALE-CARRIED", "-", "carried-upstream names a source we do not publish", []))
    for source in sorted(ours):
        base, _ = base_version(ours[source])
        have, note = upstream_part(base), ""
        entry = carried.get(source)
        if entry:
            if newer(entry["since"], ours[source]) or base_version(entry["since"])[0] != base:
                rows.append((source, "STALE-CARRIED", base,
                             f"carried-upstream was written for {entry['since']}, we publish {ours[source]}; "
                             "the entry is not used", []))
            elif newer(entry["upstream"], have):
                have, note = entry["upstream"], f"; we carry upstream up to {entry['upstream']}"
        if source in debian and newer(upstream_part(debian[source]), have):
            rows.append((source, "DEBIAN-NEWER", base, f"unstable has {debian[source]}{note}", [
                f"https://security-tracker.debian.org/tracker/source-package/{source}",
                f"https://tracker.debian.org/pkg/{source}",
            ]))
    return rows


def alert_key(source, state, detail):
    """One key per source, state and the other side's version(s), without whitespace."""
    versions = [v for v in re.findall(r"has ((?:\d+:)?\d\S*?)[;,)]?(?:\s|$)", detail) if VERSION.fullmatch(v)] \
        or [v for v in re.findall(r"written for (\S+?),", detail) if VERSION.fullmatch(v)]
    return "base-check:%s:%s:%s" % (source, state, newest(versions) or "-")


def raise_alert(key, message):
    """True if the alert tool took it (newly raised or raised before)."""
    done = subprocess.run([sys.executable, os.path.join(ROOT, "scripts", "alerts.py"), "raise",
                           "--source", "base-check", "--key", key, "--message", message],
                          capture_output=True, text=True)
    return done.returncode == 0


def failure_streak(state_dir, failed, reason):
    """Counts incomplete runs in a row; returns the alert to raise, or None. A complete run resets it."""
    os.makedirs(state_dir, exist_ok=True)
    count_path, since_path = os.path.join(state_dir, "failures"), os.path.join(state_dir, "failures.since")
    lock = open(os.path.join(state_dir, "lock"), "w")
    fcntl.flock(lock, fcntl.LOCK_EX)          # released when the process ends
    if not failed:
        for path in (count_path, since_path):
            if os.path.exists(path):
                os.remove(path)
        return None
    try:
        count = int(open(count_path).read().strip())
    except (OSError, ValueError):
        count = 0
    count += 1
    with open(count_path, "w") as handle:
        handle.write(f"{count}\n")
    if not os.path.exists(since_path) or not open(since_path).read().strip():
        with open(since_path, "w") as handle:
            handle.write(datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%dT%H%M%SZ\n"))
    if count < FAIL_LIMIT:
        return None
    since = open(since_path).read().strip()
    return (f"base-check-failing:{since}",
            f"security_base_check.py gave an incomplete answer {count} runs in a row (last: {reason}); "
            "bases overtaken by Ubuntu or Debian are not being seen. journalctl --user -u base-check.service")


def read_bytes(path_or_url):
    if re.match(r"https?://", path_or_url):
        request = urllib.request.Request(path_or_url, headers={"User-Agent": "apt-index-reader"})
        with urllib.request.urlopen(request, timeout=60) as answer:
            return answer.read()
    with open(path_or_url, "rb") as handle:
        return handle.read()


def decompress(name, data):
    if name.endswith(".gz"):
        return gzip.decompress(data)
    if name.endswith(".xz"):
        return lzma.decompress(data)
    return data


def read_text(path_or_url):
    return decompress(path_or_url, read_bytes(path_or_url)).decode("utf-8", "replace")


def release_hashes(release_text):
    """{path: (size, sha256)} from the SHA256 section of a Release or InRelease text."""
    hashes, inside = {}, False
    for line in release_text.split("\n"):
        if line.startswith("SHA256:"):
            inside = True
        elif inside and line.startswith(" "):
            parts = line.split()
            if len(parts) == 3 and parts[1].isdigit():
                hashes[parts[2]] = (int(parts[1]), parts[0])
        elif inside:
            break
    return hashes


def checked_index(archive, suite, component, hashes):
    """The text of one Sources.xz of an archive, refused unless InRelease lists its size and sha256."""
    path = f"{component}/source/Sources.xz"
    if path not in hashes:
        raise BadIndex("InRelease does not list " + path)
    data = read_bytes(f"{archive}/dists/{suite}/{path}")
    size, digest = hashes[path]
    if len(data) != size or hashlib.sha256(data).hexdigest() != digest:
        raise BadIndex(f"{path} is not the file InRelease lists (got {len(data)} bytes, listed {size})")
    return lzma.decompress(data).decode("utf-8", "replace")


def load_suite(names, archive, suite, components, index_dir, prefix):
    """({source: (newest version, component)}, [errors]) for one suite."""
    found, errors, hashes = {}, [], None
    if not index_dir:
        try:
            hashes = release_hashes(read_text(f"{archive}/dists/{suite}/InRelease"))
            if not hashes:
                raise BadIndex("InRelease has no SHA256 section")
        except Exception as error:
            return found, [f"{suite}: {error}"]
    for component in components:
        try:
            if index_dir:
                text = read_text(os.path.join(index_dir, f"{prefix}{suite}_{component}_Sources.xz"))
            else:
                text = checked_index(archive, suite, component, hashes)
            versions_by_source = archive_versions(text, names)
        except Exception as error:  # an unread index makes the answer incomplete, never a guess
            errors.append(f"{suite}/{component}: {error}")
            continue
        for source, versions in versions_by_source.items():
            best = newest(versions)
            if source not in found or newer(best, found[source][0]):
                found[source] = (best, component)
    return found, errors


def load_pockets(names, series, archive, index_dir):
    """Returns ({pocket: {source: (version, component)}}, [errors])."""
    pockets, errors = {}, []
    for pocket in POCKETS:
        found, failed = load_suite(names, archive, series + pocket, COMPONENTS, index_dir, "")
        pockets[pocket] = found
        errors += failed
    return pockets, errors


def main(argv=None):
    """Runs the check. With --alert a run that ends in exit status 2, a crash included, counts toward the
    failure streak."""
    args = parse_args(argv)
    reason = []
    try:
        code = run(args, reason)
    except Exception as error:  # a crash must not look like "something moved" (exit 1) to the timer
        traceback.print_exc()
        reason.append(f"the script failed: {type(error).__name__}: {error}")
        code = 2
    if args.alert:
        try:
            streak = failure_streak(args.state_dir, code == 2, reason[0] if reason else "exit status 2")
            if streak and not raise_alert(*streak):
                print("ALERT NOT RAISED for the failure streak: the alert tool failed", file=sys.stderr)
                code = 2
        except OSError as error:
            print(f"security_base_check: cannot count failed runs in {args.state_dir}: {error}", file=sys.stderr)
            code = 2
    return code


def parse_args(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--packages", default=DEFAULT_PACKAGES,
                        help="our served binary Packages index, a file or a URL (default: the live repository)")
    parser.add_argument("--series", default="resolute")
    parser.add_argument("--archive", default=DEFAULT_ARCHIVE)
    parser.add_argument("--index-dir",
                        help="read <series><pocket>_<component>_Sources.xz (and debian_unstable_main_Sources.xz) "
                             "from this directory instead of the archives; checked for their form only")
    parser.add_argument("--debian", action="store_true",
                        help="also read Debian unstable and print sources with a newer upstream version there")
    parser.add_argument("--debian-archive", default=DEFAULT_DEBIAN)
    parser.add_argument("--carried", default=DEFAULT_CARRIED,
                        help="the carried-upstream file (default: docs/apt/carried-upstream.json)")
    parser.add_argument("--alert", action="store_true",
                        help="also raise one coordinator alert per row that needs a person (scripts/alerts.py)")
    parser.add_argument("--state-dir", default=os.path.expanduser("~/.local/state/base-check"),
                        help="where --alert counts incomplete runs in a row")
    parser.add_argument("--all", action="store_true", help="print the OK rows too")
    return parser.parse_args(argv)


def run(args, reason):
    """The check itself; returns the exit status and appends why to reason when it is 2."""
    if not shutil.which("dpkg"):
        print("security_base_check: dpkg is needed to compare versions", file=sys.stderr)
        reason.append("dpkg is missing")
        return 2
    try:
        ours = published_sources(read_text(args.packages))
    except Exception as error:
        print(f"security_base_check: cannot read {args.packages}: {error}", file=sys.stderr)
        reason.append(f"cannot read our Packages index: {error}")
        return 2
    if not ours:
        print(f"security_base_check: no package in {args.packages}", file=sys.stderr)
        reason.append("our Packages index is empty")
        return 2
    pockets, errors = load_pockets(set(ours), args.series, args.archive, args.index_dir)
    rows = judge(ours, pockets)
    extra = []
    if args.debian:
        found, failed = load_suite(set(ours), args.debian_archive, "unstable", ("main",), args.index_dir, "debian_")
        errors += [f"debian {error}" for error in failed]
        try:
            carried = load_carried(args.carried)
        except Exception as error:  # a broken file makes the answer incomplete, whatever is wrong with it
            carried = {}
            errors.append(f"carried-upstream file: {type(error).__name__}: {error}")
        extra = debian_newer(ours, {source: entry[0] for source, entry in found.items()}, carried)
    counts = {}
    for source, state, base, detail, where in rows + extra:
        if state not in ("DEBIAN-NEWER", "STALE-CARRIED"):
            counts[state] = counts.get(state, 0) + 1
        if state == "OK" and not args.all and not detail:
            continue
        print(f"{state:14s} {source}  base {base}" + (f"  ({detail})" if detail else ""))
        for link in where:
            print(f"               {link}")
    print(f"{len(ours)} published sources against {args.series}: "
          + ", ".join(f"{counts[state]} {state}" for state in sorted(counts))
          + (f"; in Debian unstable {sum(1 for row in extra if row[1] == 'DEBIAN-NEWER')} with a newer upstream "
             f"version than we have" if args.debian else "")
          + (f"; {sum(1 for row in extra if row[1] == 'STALE-CARRIED')} stale carried-upstream entries"
             if any(row[1] == "STALE-CARRIED" for row in extra) else ""))
    for error in errors:
        print(f"INCOMPLETE: index not read: {error}")
    if args.alert:
        unraised = 0
        for source, state, base, detail, where in rows + extra:
            if state in ALERT_STATES:
                message = f"{state} {source}, base {base}: {detail}" + (f"; read {where[0]}" if where else "")
                if not raise_alert(alert_key(source, state, detail), message):
                    unraised += 1
        if unraised:
            print(f"ALERT NOT RAISED for {unraised} row(s): the alert tool failed", file=sys.stderr)
            reason.append(f"the alert tool failed for {unraised} row(s)")
            return 2
    if errors:
        reason.append(errors[0])
        return 2
    return 1 if counts.get("MOVED") or counts.get("BY-HAND") else 0


if __name__ == "__main__":
    sys.exit(main())
