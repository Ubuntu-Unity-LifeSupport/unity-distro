#!/usr/bin/env python3
"""The signer keeps index files only as long as something can read them
(UNITY-20261229-005; test numbers from the task's design). The state goes
through the service's own Store, so through JSON on a disk, after every step.
Run: python3 -m unittest discover -s scripts/tests
"""

import contextlib
import copy
from datetime import timedelta
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import types
import unittest
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
from test_signer_core import (  # noqa: E402
    MappedDebs, POLICY, ROOT, SCRIPTS_A, T0, TEMPLATE, FakeBackend, aptly_release, core, deb_ok, files_for)
import aptly_signer  # noqa: E402

# signer_core.py as it ran before this change (1ac96f4b), for the way back
OLD_CORE_BLOB = "0fc6003c95fe25a3eccab5de4b59155e77adbea5"


def old_core():
    code = subprocess.run(["git", "-C", str(ROOT), "cat-file", "blob", OLD_CORE_BLOB],
                          check=True, capture_output=True, text=True).stdout
    module = types.ModuleType("old_signer_core")
    exec(compile(code, "old_signer_core.py", "exec"), module.__dict__)
    return module


def content(n):
    return files_for("""Package: demo
Version: 1.0+unity{n}
Architecture: amd64
Maintainer: t <t@example.com>
Filename: pool/main/d/demo/demo_1.0+unity{n}_amd64.deb
Size: {size}
SHA256: {sha}
Description: demo
""".format(n=n, size=1000 + n, sha=f"{n:064x}"))


class OldFilesTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.store = aptly_signer.Store(Path(tmp.name) / "state.json")
        with self.store.locked(create=True):
            pass
        self.backend = FakeBackend()
        self.now = T0

    # -- one step each: load, do, save, as the service does

    def step(self, call, *args, module=core):
        self.now += timedelta(minutes=20)
        with self.store.locked() as state:
            return call(module, state, *args)

    def approve(self, n, module=core):
        def do(c, state):
            pid = c.propose(state, TEMPLATE, content(n), None, deb_ok, self.now)
            c.approve(state, pid)
        self.step(do, module=module)

    def sign(self, n, module=core, date=None):
        files = content(n)
        return self.step(lambda c, state: c.sign(state, TEMPLATE, aptly_release(files, date or T0), files,
                                                 self.backend, self.now), module=module)

    def live(self, trio, module=core):
        return self.step(lambda c, state: c.live(state, trio["inrelease"]), module=module)

    def resign(self, module=core):
        return self.step(lambda c, state: c.resign(state, TEMPLATE, self.backend, self.now), module=module)

    def publish(self, n, module=core):
        self.approve(n, module)
        trio = self.sign(n, module)
        self.live(trio, module)
        return trio

    def state(self):
        with self.store.locked() as state:
            return copy.deepcopy(state)

    def with_files(self):
        return {k for k, done in self.state()["signed"].items() if done["files"]}

    def live_key(self):
        return self.state()["last_live"]["signed_key"]

    # -- the tests

    def test_01_only_the_live_set_has_files(self):
        trios = [self.publish(1), self.resign(), self.publish(2), self.resign(), self.publish(3)]
        state = self.state()
        self.assertEqual(self.with_files(), {self.live_key()})
        self.assertEqual({p: bytes.fromhex(d) for p, d in state["signed"][self.live_key()]["files"].items()}, content(3))
        stored = [{k: bytes.fromhex(done[k]) for k in trio} for done, trio in zip(state["signed"].values(), trios)]
        self.assertEqual(stored, trios)  # every Release and signature, byte for byte
        self.assertEqual(core.current_trio(state), trios[-1])

    def test_02_a_signed_set_that_is_not_live_keeps_its_files(self):
        self.publish(1)
        first = self.live_key()
        self.approve(2)
        trio = self.sign(2)
        self.resign()
        self.assertEqual(len(self.with_files()), 2)
        self.assertIn(first, self.with_files())
        self.live(trio)
        self.assertEqual(self.with_files(), {self.live_key()})
        self.assertIsNone(core.compare_release(aptly_release(content(2)), self.resign()["release"]))

    def test_03_refusals_as_before(self):
        def refused(call, *args):
            with self.assertRaises(core.Refused) as caught:
                call(*args)
            return str(caught.exception)

        def run(module):
            old = self.publish(1, module)
            self.approve(2, module), self.approve(3, module)
            new = self.sign(2, module)
            self.live(new, module)
            return [refused(self.live, old, module), refused(self.live, {"inrelease": b"foreign"}, module),
                    refused(self.sign, 1, module), refused(self.sign, 3, module)]
        now = run(core)
        before = old_core()
        before.Refused = core.Refused
        self.setUp()
        self.assertEqual(now, run(before))

    def adopt(self):
        files = files_for()
        self.step(lambda c, state: c.adopt_live(state, TEMPLATE, files, aptly_release(files),
                                                MappedDebs({"demo": SCRIPTS_A}), self.now))
        return self.live_key()

    def test_04_adopted_set_and_the_first_resigns(self):
        key = self.adopt()
        self.resign(), self.resign()
        self.assertEqual(self.with_files(), {key})

    def test_05_back_to_an_older_content(self):
        self.publish(1), self.publish(2)
        files = content(1)
        pid = self.step(lambda c, state: c.propose(state, TEMPLATE, files, "UNITY-20261229-005", MappedDebs({}),
                                                   self.now, policy=POLICY))
        self.assertIn(pid, self.state()["proposals"])  # versions go down: May decides at the console
        self.step(lambda c, state: c.approve(state, pid))
        self.live(self.sign(1, date=T0 + timedelta(hours=9)))
        self.assertIsNone(core.compare_release(aptly_release(files), self.resign()["release"]))

    def test_06_an_old_state_is_cleaned_by_the_first_resign(self):
        before = old_core()
        for n in (1, 2, 3):
            self.publish(n, before), self.resign(before)
        self.approve(4, before), self.sign(4, before)
        was = self.state()
        self.assertEqual(len(self.with_files()), 7)
        self.resign()
        state = self.state()
        self.assertEqual(len(self.with_files()), 2)
        for field in ("last_live", "approvals", "proposals"):
            self.assertEqual(state[field], was[field], field)
        for key, done in was["signed"].items():
            self.assertEqual({k: v for k, v in state["signed"][key].items() if k != "files"},
                             {k: v for k, v in done.items() if k != "files"})
        self.assertEqual(set(state["signed"]) - set(was["signed"]), {state["current"]})
        self.assertEqual(set(state), set(was))

    def test_07_the_old_code_on_a_cleaned_state(self):
        old_trio = self.publish(1)
        self.resign(), self.publish(2), self.resign()
        before = old_core()
        trio = self.resign(before)
        self.assertEqual(self.step(lambda c, state: c.current_trio(state), module=before), trio)
        self.approve(3, before)
        first = self.sign(3, before)
        self.assertEqual(self.sign(3, before), first)
        self.live(first, before)
        with self.assertRaises(before.Refused):
            self.live(old_trio, before)
        self.resign(before)

    def test_08_a_crash_around_the_rename(self):
        self.publish(1), self.publish(2)
        was = self.store.path.read_bytes()
        with mock.patch.object(aptly_signer.os, "replace", side_effect=OSError("crash")):
            with self.assertRaises(OSError):
                self.resign()
        self.assertEqual(self.store.path.read_bytes(), was)  # the step was not done
        real, calls = os.fsync, []

        def second_fails(fd):  # the file is synced, the directory is not
            calls.append(fd)
            if len(calls) == 2:
                raise OSError("crash")
            real(fd)
        with mock.patch.object(aptly_signer.os, "fsync", side_effect=second_fails):
            with self.assertRaises(OSError):
                self.resign()
        self.assertNotEqual(self.store.path.read_bytes(), was)
        self.assertEqual(self.with_files(), {self.live_key()})
        self.resign()

    def test_10_a_doubt_empties_nothing_and_stops_nothing(self):
        self.publish(1)
        with self.store.locked() as state:  # an entry without files: the others are still cleaned
            state["signed"]["odd"] = {"approval": None, "inrelease": ""}
        self.publish(2), self.resign()
        self.assertEqual({k for k, d in self.state()["signed"].items() if d.get("files")}, {self.live_key()})

        for label, damage in (("live key missing", lambda s: s["last_live"].update(signed_key="gone")),
                              ("live set without files", lambda s: s["signed"][s["last_live"]["signed_key"]].update(files={})),
                              ("an entry that is no object", lambda s: s["signed"].update(broken=None))):
            with self.subTest(case=label):
                state = self.state()
                state["signed"]["resign-x"] = {"files": {"a": "00"}}
                damage(state)
                signed = copy.deepcopy(state["signed"])
                core.drop_old_files(state)  # must not raise
                self.assertEqual(state["signed"], signed)
                self.assertIn("old index files kept", state["log"][-1])

    def test_09_a_resign_stores_no_files_even_when_nothing_is_cleaned(self):
        self.publish(1)
        with self.store.locked() as state:
            state["signed"]["broken"] = None  # a doubt: the cleaning step does nothing
        self.resign()
        state = self.state()
        self.assertIn("old index files kept", state["log"][-1])
        self.assertEqual(state["signed"][state["current"]]["files"], {})

    def test_10b_a_dictionary_shared_with_the_live_set(self):
        self.publish(1)
        state = self.state()
        live = state["signed"][state["last_live"]["signed_key"]]
        state["signed"]["resign-x"] = dict(live)  # as the code before this change left it in memory
        core.drop_old_files(state)
        self.assertEqual(state["signed"]["resign-x"]["files"], {})
        self.assertTrue(live["files"])

    def test_11_live_straight_after_the_adoption(self):
        key = self.adopt()
        self.publish(5)
        self.assertEqual(self.with_files(), {key, self.live_key()})

    def test_12_the_same_request_after_a_resign(self):
        self.publish(1)
        self.approve(2)
        trio = self.sign(2)
        self.resign()
        calls = self.backend.calls
        self.assertEqual(self.sign(2), trio)
        self.assertEqual(self.backend.calls, calls)  # the stored pair, no new signature
        self.live(trio)

    def test_13_the_file_does_not_grow_by_a_set_each_time(self):
        self.publish(1), self.publish(2)
        size = self.store.path.stat().st_size
        for _ in range(20):
            trio = self.resign()
            entry = sum(2 * len(d) for d in trio.values())
        self.assertLess(self.store.path.stat().st_size - size, 20 * (entry + 400))
        self.assertEqual(self.with_files(), {self.live_key()})


if __name__ == "__main__":
    unittest.main()
