#!/usr/bin/python3
"""utest-rules.py RULES - UNITY-20261212-023 (after UNITY-20261212-003): test-only change to unity's debian/rules.

The package build itself stays as shipped (-DENABLE_UNIT_TESTS=OFF) and is not
built at all here: the configure step builds a separate tree obj-utest with unit
tests ON, runs the listed test binaries under dbus-run-session + xvfb-run, and
then fails the build on purpose (exit 0 is not needed: this source is never
published). Building only the listed targets avoids the other test sources,
which do not compile with GCC 15 (backlog UNITY-20261008-012).
"""
import sys

TESTS = sys.argv[2].split(",")
p = sys.argv[1]
s = open(p).read()

old_cfg = "override_dh_auto_configure:\n\tdh_auto_configure -- $(cmake_options)\n"
assert old_cfg in s, "configure override not found"
lines = ["override_dh_auto_configure:\n",
         "\techo \"=== UNIT TEST RUN BEGIN ===\"\n",
         "\tdh_auto_configure --builddirectory=obj-utest -- $(cmake_options) -DENABLE_UNIT_TESTS=ON\n"]
for t in TESTS:
    lines.append("\t$(MAKE) -C obj-utest test-%s\n" % t)
    lines.append("\tcd obj-utest/tests && (dbus-run-session -- xvfb-run -a ./test-%s 2>&1; echo \"test-%s exit $$?\")\n" % (t, t))
lines.append("\techo \"=== UNIT TEST RUN END ===\"\n")
lines.append("\tfalse\n")
s = s.replace(old_cfg, "".join(lines))
open(p, "w").write(s)
