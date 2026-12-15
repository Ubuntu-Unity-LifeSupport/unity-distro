# Verifier, UNITY-20261212-022, unity 7.7.1+26.04.20260306-0ubuntu3+unity21

**Who.** An ephemeral general-purpose subagent following `.claude/agents/adversarial-verifier.md`. It was read-only and
had no VM access.

## Round 1: INCOMPLETE (REVIEWED), source e4cdfc1b, gate build build-gate

**What it reviewed:**
- the diff aad74fdf..e4cdfc1b;
- the manifest of build-gate, with its sha256 checked against the files;
- the gate debs, inspected with dpkg-deb, and the symbols of libunityshell.so;
- the card, DESIGN.md, dc-round1.md and logs 01-21;
- the PATCHES rows and the evidence JSON.

**Confirmed:**
- **Build.** The tree hash and all artifact hashes match the manifest.
- **Packaging and linking.**
  - The deb carries the Breaks and the versioned Recommends.
  - `libunityshell.so` imports `gnome_start_systemd_scope`.
  - There is no ABI change in libunity-core.
- **Launch sites.** No GIO launch site is left outside the helper. The remaining `g_spawn` calls are internal, as DC
  finding 2 says.
- **Signal handler.** Its signature and `pid` type match. Contexts are made per launch, and the bus fetch is async.
- **Timestamps.** Behaviour is unchanged at every site.
- **DashView.** The fallback matches `gtk_show_uri_on_window` without a portal, plus a warning.
- **Measurements.**
  - Snap placement held in all 10 test launches and in G1, G2 and G4.
  - Logout with the drop-in is clean.
  - apt/dpkg a, b and c behave as stated.
- **DC Required items.** Both are in the PATCHES Breaks row.

**Open:**
1. **G3.** The first two dash launches produced no process. U1 was unlikely on code grounds, but this was not proven.
2. **No unit tests.** `ENABLE_UNIT_TESTS=OFF` is an existing setting.
3. **DESIGN tests not recorded.** Test 3 (a reused user manager) and test 5 (startup notification) have no record.
4. **Not measured:** Electron, Steam, fork-and-exit launchers and flatpak.
5. **A's lock-guard check** is an external claim and was not verified.

**Nits:**
- `GNOME_DESKTOP_USE_UNSTABLE_API` is redefined, because CMake already passes it.
- `-Wdangling-else` from `if (...) LOG_WARN`.
- `session_bus` is never released (process lifetime).
- Plugin unload with a callback pending.
- Snap order under load.

**Wording:**
- **Cinnamon.** "As GNOME Shell and Cinnamon do": Cinnamon uses its own copy, and names its units `gnome-launched-*`.
- **Changelog against DC condition 5.** The changelog leaves out children forked before the move and snap/flatpak
  placement.
- **PATCHES row.**
  - "21/21 over 3" should say 3 of 4 boots.
  - "37 ms" was measured from outside Unity.
  - "the same source" for t022u3 should be exact.
- **Card header** is out of date.
- **Evidence.** `chosen_approach` still says Depends.

**Owner's actions:**
- **G3** was investigated on C's request and turned out to be pre-existing (UNITY-20261215-004; README "The G3 launch
  failure is pre-existing").
- **Changelog** corrected in 340dcc8b and the gate rebuilt (build-gate2).
- **PATCHES rows, card header, DESIGN line 33 and evidence** corrected.
- **Nits left as they are.** The redefine and the dangling-else are warnings only, and any code change would void the
  measured build. The other nits are stated as limits.
