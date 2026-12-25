"""security_base_check.py: read-only comparison of our bases with the archive's pockets (UNITY-20261222-005)."""

import lzma
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import security_base_check as check  # noqa: E402

PACKAGES = """\
Package: alpha
Version: 1.0-1ubuntu1+unity2
Architecture: amd64

Package: alpha
Version: 1.0-1ubuntu1+unity10
Architecture: amd64

Package: libbeta0
Source: libbeta (2:3.4-1ubuntu2+unity1)
Version: 3.4-1ubuntu2+unity1
Architecture: amd64

Package: gamma-bin
Source: gamma
Version: 5.0-0ubuntu3+unity1
Architecture: all

Package: delta
Version: 0.15
Architecture: amd64

Package: epsilon
Version: 7.1-0ubuntu8~26.04.1
Architecture: amd64

Package: zeta
Version: 2.2-1ubuntu1.3+unity1
Architecture: amd64
"""


def sources(*entries):
    return "".join(f"Package: {name}\nVersion: {version}\nBinary: x\n\n" for name, version in entries)


def write_indexes(directory, content):
    """content: {(pocket, component): Sources text}; every other index of the series is written empty."""
    for pocket in check.POCKETS:
        for component in check.COMPONENTS:
            text = content.get((pocket, component), "")
            (directory / f"resolute{pocket}_{component}_Sources.xz").write_bytes(lzma.compress(text.encode()))


def rows_by_source(tmp_path, content):
    write_indexes(tmp_path, content)
    ours = check.published_sources(PACKAGES)
    pockets, errors = check.load_pockets(set(ours), "resolute", "unused", str(tmp_path))
    assert errors == []
    return {row[0]: row for row in check.judge(ours, pockets)}


def test_published_sources_takes_the_newest_version_and_the_source_field():
    ours = check.published_sources(PACKAGES)
    assert ours["alpha"] == "1.0-1ubuntu1+unity10"        # +unity10 is newer than +unity2
    assert ours["libbeta"] == "2:3.4-1ubuntu2+unity1"     # the Source field's own version, with its epoch
    assert ours["gamma"] == "5.0-0ubuntu3+unity1"         # Source without a version: the binary's
    assert "gamma-bin" not in ours and "libbeta0" not in ours


def test_base_version_strips_only_our_suffix():
    assert check.base_version("1.0-1ubuntu1+unity10") == ("1.0-1ubuntu1", True)
    assert check.base_version("7.1-0ubuntu8~26.04.1") == ("7.1-0ubuntu8~26.04.1", False)
    assert check.base_version("1.0+unity7-1") == ("1.0+unity7-1", False)


def test_nothing_moved(tmp_path):
    rows = rows_by_source(tmp_path, {("", "main"): sources(("alpha", "1.0-1ubuntu1"), ("gamma", "5.0-0ubuntu3")),
                                     ("", "universe"): sources(("libbeta", "2:3.4-1ubuntu2"))})
    assert rows["alpha"][1] == "OK" and rows["alpha"][3] == ""
    assert rows["libbeta"][1] == "OK"
    assert rows["delta"][1] == "NOT-IN-SERIES"


def test_security_pocket_moved_past_the_base(tmp_path):
    rows = rows_by_source(tmp_path, {("", "main"): sources(("alpha", "1.0-1ubuntu1")),
                                     ("-security", "main"): sources(("alpha", "1.0-1ubuntu1.1")),
                                     ("-updates", "main"): sources(("alpha", "1.0-1ubuntu1.2"))})
    source, state, base, detail, links = rows["alpha"]
    assert state == "MOVED" and base == "1.0-1ubuntu1"
    assert "-security has 1.0-1ubuntu1.1" in detail and "-updates has 1.0-1ubuntu1.2" in detail
    assert links[0] == "https://ubuntu.com/security/cves?package=alpha"
    assert links[1].endswith("/+source/alpha/1.0-1ubuntu1.2")             # the newest of the two
    assert links[2].endswith("/pool/main/a/alpha/alpha_1.0-1ubuntu1.2/changelog")


def test_an_update_we_are_based_on_is_not_moved(tmp_path):
    rows = rows_by_source(tmp_path, {("", "main"): sources(("zeta", "2.2-1ubuntu1")),
                                     ("-updates", "main"): sources(("zeta", "2.2-1ubuntu1.3"))})
    assert rows["zeta"][1] == "OK" and rows["zeta"][3] == ""


def test_epoch_and_lib_prefix_in_the_links(tmp_path):
    rows = rows_by_source(tmp_path, {("", "universe"): sources(("libbeta", "2:3.4-1ubuntu2")),
                                     ("-security", "universe"): sources(("libbeta", "2:3.4-1ubuntu2.1"))})
    state, links = rows["libbeta"][1], rows["libbeta"][4]
    assert state == "MOVED"
    assert links[1].endswith("/+source/libbeta/2:3.4-1ubuntu2.1")
    assert links[2].endswith("/pool/universe/libb/libbeta/libbeta_3.4-1ubuntu2.1/changelog")   # no epoch in the path


def test_proposed_alone_is_not_moved(tmp_path):
    rows = rows_by_source(tmp_path, {("", "main"): sources(("gamma", "5.0-0ubuntu3")),
                                     ("-proposed", "main"): sources(("gamma", "5.0-0ubuntu3.1"))})
    assert rows["gamma"][1] == "PROPOSED" and "5.0-0ubuntu3.1" in rows["gamma"][3]


def test_a_base_from_elsewhere_is_named(tmp_path):
    rows = rows_by_source(tmp_path, {("", "universe"): sources(("epsilon", "7.1-0ubuntu7"))})
    source, state, base, detail, links = rows["epsilon"]
    assert state == "OK"
    assert "no +unity suffix" in detail and "none of the series' pockets" in detail and "7.1-0ubuntu7" in detail


def test_main_exit_codes_and_incomplete_answer(tmp_path, capsys):
    packages = tmp_path / "Packages"
    packages.write_text(PACKAGES)
    indexes = tmp_path / "idx"
    indexes.mkdir()
    write_indexes(indexes, {("", "main"): sources(("alpha", "1.0-1ubuntu1"))})
    assert check.main(["--packages", str(packages), "--index-dir", str(indexes)]) == 0
    write_indexes(indexes, {("", "main"): sources(("alpha", "1.0-1ubuntu1")),
                            ("-security", "main"): sources(("alpha", "1.0-1ubuntu1.1"))})
    assert check.main(["--packages", str(packages), "--index-dir", str(indexes)]) == 1
    assert "MOVED" in capsys.readouterr().out
    (indexes / "resolute-security_main_Sources.xz").unlink()
    assert check.main(["--packages", str(packages), "--index-dir", str(indexes)]) == 2
    out = capsys.readouterr().out
    assert "INCOMPLETE: index not read: resolute-security/main" in out and "MOVED" not in out
    assert check.main(["--packages", str(tmp_path / "missing"), "--index-dir", str(indexes)]) == 2


def test_upstream_part():
    assert check.upstream_part("2:21.1.22-1ubuntu1.3") == "21.1.22"
    assert check.upstream_part("0.15") == "0.15"
    assert check.upstream_part("1.0-rc1-2") == "1.0-rc1"


def test_debian_newer_compares_upstream_versions_only():
    ours = {"alpha": "1.0-1ubuntu1+unity2", "libbeta": "2:3.4-1ubuntu2+unity1", "gamma": "5.0-0ubuntu3+unity1"}
    rows = check.debian_newer(ours, {"alpha": "1.0-7", "libbeta": "2:3.6-1", "delta": "9-1"})
    assert [(row[0], row[1]) for row in rows] == [("libbeta", "DEBIAN-NEWER")]     # alpha: same upstream, newer revision
    assert "unstable has 2:3.6-1" in rows[0][3]
    assert rows[0][4][0].endswith("/source-package/libbeta")


def test_debian_option_reads_its_index_and_does_not_change_the_exit_status(tmp_path, capsys):
    packages = tmp_path / "Packages"
    packages.write_text(PACKAGES)
    indexes = tmp_path / "idx"
    indexes.mkdir()
    write_indexes(indexes, {("", "main"): sources(("alpha", "1.0-1ubuntu1"))})
    (indexes / "debian_unstable_main_Sources.xz").write_bytes(lzma.compress(sources(("alpha", "1.2-1")).encode()))
    assert check.main(["--packages", str(packages), "--index-dir", str(indexes), "--debian"]) == 0
    assert "DEBIAN-NEWER   alpha" in capsys.readouterr().out
    (indexes / "debian_unstable_main_Sources.xz").unlink()
    assert check.main(["--packages", str(packages), "--index-dir", str(indexes), "--debian"]) == 2
    assert "INCOMPLETE: index not read: debian unstable/main" in capsys.readouterr().out


def test_a_newer_version_in_the_release_pocket_is_moved_too(tmp_path):
    rows = rows_by_source(tmp_path, {("", "main"): sources(("alpha", "1.0-1ubuntu2"))})
    assert rows["alpha"][1] == "MOVED" and "release has 1.0-1ubuntu2" in rows["alpha"][3]


def test_a_source_in_two_components_takes_the_newest(tmp_path):
    rows = rows_by_source(tmp_path, {("-updates", "main"): sources(("alpha", "1.0-1ubuntu1.5")),
                                     ("-updates", "universe"): sources(("alpha", "1.0-1ubuntu1.2")),
                                     ("", "main"): sources(("alpha", "1.0-1ubuntu1"))})
    assert rows["alpha"][1] == "MOVED" and "-updates has 1.0-1ubuntu1.5" in rows["alpha"][3]
    assert "/pool/main/" in rows["alpha"][4][2]


def test_unity_inside_the_version_is_by_hand():
    ours = {"eta": "1.0+unity3-1"}
    rows = check.judge(ours, {"": {"eta": ("1.0-1", "main")}, "-security": {"eta": ("1.0-2", "main")}})
    assert rows[0][1] == "BY-HAND" and "not as its suffix" in rows[0][3] and "-security has 1.0-2" in rows[0][3]


def test_different_epochs_are_by_hand():
    ours = {"theta": "1:1.0-1+unity1"}
    rows = check.judge(ours, {"": {"theta": ("1.0-1", "main")}, "-security": {"theta": ("2.0-1", "main")}})
    assert rows[0][1] == "BY-HAND" and "epoch 1 in our base, 0 in the archive" in rows[0][3]
    rows = check.judge({"theta": "1.0-1+unity1"}, {"-security": {"theta": ("1:0.5-1", "main")}})
    assert rows[0][1] == "MOVED" and "epoch 0 in our base, 1 in the archive" in rows[0][3]


def test_an_index_that_is_not_a_sources_index_makes_the_answer_incomplete(tmp_path, capsys):
    packages = tmp_path / "Packages"
    packages.write_text(PACKAGES)
    indexes = tmp_path / "idx"
    indexes.mkdir()
    write_indexes(indexes, {("", "main"): sources(("alpha", "1.0-1ubuntu1")),
                            ("-security", "main"): "<html><body>503 Service Unavailable</body></html>\n"})
    assert check.main(["--packages", str(packages), "--index-dir", str(indexes)]) == 2
    assert "INCOMPLETE: index not read: resolute-security/main: not a Sources index" in capsys.readouterr().out
    write_indexes(indexes, {("", "main"): sources(("alpha", "1.0-1ubuntu1")),
                            ("-security", "main"): sources(("alpha", "_bad"))})
    assert check.main(["--packages", str(packages), "--index-dir", str(indexes)]) == 2
    out = capsys.readouterr().out
    assert "malformed version" in out and "MOVED" not in out


def test_an_empty_packages_index_is_not_an_answer(tmp_path, capsys):
    packages = tmp_path / "Packages"
    packages.write_text("")
    indexes = tmp_path / "idx"
    indexes.mkdir()
    write_indexes(indexes, {})
    assert check.main(["--packages", str(packages), "--index-dir", str(indexes)]) == 2
    assert "no package in" in capsys.readouterr().err


def test_an_archive_index_must_be_the_file_its_inrelease_lists(monkeypatch):
    import hashlib
    good = lzma.compress(sources(("alpha", "1.0-1ubuntu1.1")).encode())
    release = ("Origin: Ubuntu\nSHA256:\n %s %d main/source/Sources.xz\n %s 5 main/source/Release\nSHA512:\n x 1 y\n"
               % (hashlib.sha256(good).hexdigest(), len(good), "0" * 64))
    hashes = check.release_hashes(release)
    assert hashes["main/source/Sources.xz"] == (len(good), hashlib.sha256(good).hexdigest()) and "y" not in hashes
    served = {"data": good}
    monkeypatch.setattr(check, "read_bytes", lambda url: release.encode() if url.endswith("/InRelease") else served["data"])
    found, errors = check.load_suite({"alpha"}, "https://example.invalid/ubuntu", "resolute-security", ("main",), None, "")
    assert errors == [] and found == {"alpha": ("1.0-1ubuntu1.1", "main")}
    served["data"] = lzma.compress(b"")                      # a well-formed xz file, but not the listed one
    found, errors = check.load_suite({"alpha"}, "https://example.invalid/ubuntu", "resolute-security", ("main",), None, "")
    assert found == {} and "is not the file InRelease lists" in errors[0]
    found, errors = check.load_suite({"alpha"}, "https://example.invalid/ubuntu", "resolute-security", ("universe",), None, "")
    assert "InRelease does not list universe/source/Sources.xz" in errors[0]
    other = bytearray(good)
    other[-1] ^= 1                                           # the listed size, another content
    served["data"] = bytes(other)
    found, errors = check.load_suite({"alpha"}, "https://example.invalid/ubuntu", "resolute-security", ("main",), None, "")
    assert found == {} and "is not the file InRelease lists" in errors[0]
    monkeypatch.setattr(check, "read_bytes", lambda url: b"<html>error</html>")
    found, errors = check.load_suite({"alpha"}, "https://example.invalid/ubuntu", "resolute-security", ("main",), None, "")
    assert found == {} and errors == ["resolute-security: InRelease has no SHA256 section"]


def test_a_paragraph_without_package_or_version_refuses_the_index():
    import pytest
    with pytest.raises(check.BadIndex):
        check.archive_versions("Package: alpha\nVersion: 1.0-1\n\nBinary: x\nDirectory: pool/main/a\n", {"alpha"})


def test_by_hand_is_not_a_clean_exit(tmp_path, capsys):
    packages = tmp_path / "Packages"
    packages.write_text("Package: theta\nVersion: 1:1.0-1+unity1\n")
    indexes = tmp_path / "idx"
    indexes.mkdir()
    write_indexes(indexes, {("-security", "main"): sources(("theta", "2.0-1"))})
    assert check.main(["--packages", str(packages), "--index-dir", str(indexes)]) == 1
    assert "BY-HAND" in capsys.readouterr().out
