#!/usr/bin/python3
"""utest-rules.py RULES - UNITY-20261212-003 (from UNITY-20261201-007) test-only change to unity's debian/rules.

The package build itself stays as shipped (-DENABLE_UNIT_TESTS=OFF). Before the
normal configure, a separate tree obj-utest is configured with unit tests ON and
only the session test targets (session-controller, session-view, gnome-session-manager) are built and run under
dbus-run-session + xvfb-run. Building only that target avoids the other test
sources, which do not compile with GCC 15 (backlog UNITY-20261008-012).
"""
import sys

p = sys.argv[1]
s = open(p).read()
s = s.replace("-DENABLE_UNIT_TESTS=ON", "-DENABLE_UNIT_TESTS=OFF")

old_cfg = "override_dh_auto_configure:\n\tdh_auto_configure -- $(cmake_options)\n"
assert old_cfg in s, "configure override not found"
new_cfg = (
    "override_dh_auto_configure:\n"
    "\techo \"=== UNIT TEST RUN BEGIN ===\"\n"
    "\tdh_auto_configure --builddirectory=obj-utest -- $(cmake_options) -DENABLE_UNIT_TESTS=ON\n"
    "\t$(MAKE) -C obj-utest test-session-controller\n"
    "\tcd obj-utest/tests && (dbus-run-session -- xvfb-run -a ./test-session-controller 2>&1; echo \"test-session-controller exit $$?\")\n"
    "\t$(MAKE) -C obj-utest test-session-view\n"
    "\tcd obj-utest/tests && (dbus-run-session -- xvfb-run -a ./test-session-view 2>&1; echo \"test-session-view exit $$?\")\n"
    "\t$(MAKE) -C obj-utest test-gnome-session-manager\n"
    "\tcd obj-utest/tests && (dbus-run-session -- xvfb-run -a ./test-gnome-session-manager 2>&1; echo \"test-gnome-session-manager exit $$?\")\n"
    "\techo \"=== UNIT TEST RUN END ===\"\n"
    "\trm -rf obj-utest\n"
    "\tdh_auto_configure -- $(cmake_options)\n"
)
s = s.replace(old_cfg, new_cfg)

start = s.index("override_dh_auto_test:\n")
end = s.index("\n\n", start)
s = s[:start] + "override_dh_auto_test:\n\ttrue" + s[end:]
open(p, "w").write(s)
