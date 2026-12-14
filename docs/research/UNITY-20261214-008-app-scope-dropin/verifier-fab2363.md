# Verifier, UNITY-20261214-008, unity-session 49.4+unity6 (source fab2363)

**Who.** An ephemeral general-purpose subagent following `.claude/agents/adversarial-verifier.md`. It was read-only
and had no VM access.

**What it reviewed:**
- the diff b86d179..fab2363;
- the builds build-unity6 and build-unity6-gate, with their manifests;
- the card and logs 01-15;
- UNITY-20261212-022's DESIGN.md and dc-round1.md;
- gnome-session-common 50.1-0ubuntu0.2, downloaded and listed;
- the evidence JSON.

## Round 1: INCOMPLETE (REVIEWED)

The patch was confirmed correct:
- the original gap is shown in logs/01 and 08;
- the fix comes from the packaged file (logs/09 and 10);
- the syntax is valid against systemd 259, and the prefix drop-in rule holds;
- the deb adds only the new file, and the diff is minimal;
- `run-systemd-session:39` does the daemon-reload;
- the reasons for not using gnome-session-common are true;
- LibreOffice 5 s against 15 s holds, and logs/02 is correctly marked invalid.

**Missing proof:**
1. The snap-app half of DC condition 6.
2. DC condition 4 ("without daemon-reload") was met only from the next login; C or the DC had to accept this reading.

**Minor:**
- the logs/10 P3 journal line was missing;
- the gnome-session-common file list was incomplete (14 units, flatpak drop-in, xdg_dirs script);
- the changelog quoted the prototype's 0.1-0.2 s, while the packaged run took 1.0 s.

## Fixes

- **Changelog corrected** (fab2363) and rebuilt as build-unity6-gate.
- **Gated build tested** (logs/12-15):
  - scope at logout;
  - LibreOffice;
  - snap Firefox at logout: `snap run` moves all processes into its own snap scope, and 0 of 10 are left after logout.
- **DC note** (UNITY-20261212-022 dc-round1.md, "DC note on deviations"): the condition 4 reading is CONFIRMED WITH
  NOTE, and the condition 6 snap test here covers logout, with U1's placement tested in -022.
- **README completed.**

## Round 2: PASS (PATCH_CORRECT), REVIEWED

- fab2363 changes only the changelog, and its claims match logs/08, 09, 11 and 14.
- The gated deb (sha256 17c4902384c5…) matches its manifest and is the one installed in logs/12.
- Its file list equals the first build's, with only changelog.gz differing; the drop-in is byte-identical.
- logs/13 shows the packaged drop-in, PartOf and 5 s, and both journal lines.
- logs/14 and 15 support the README.
- The DC note's "Required" items fall on UNITY-20261212-022.
- No unit-test suite exists; the live runs with per-run results are the tests.

**Minor:** two evidence fields carried old text in front of the new; both were rewritten afterwards.
