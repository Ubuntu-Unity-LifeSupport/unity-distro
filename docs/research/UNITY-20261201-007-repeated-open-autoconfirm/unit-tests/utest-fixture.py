#!/usr/bin/python3
"""utest-fixture.py TEST_CPP - UNITY-20261201-007 test-run-only change to
tests/test_gnome_session_manager.cpp, applied identically to both trees.

Without it the suite never runs: GnomeManager calls CanShutdown on the test
bus name from its constructor, before its own server has acquired that name,
dbus answers ServiceUnknown, EXPECT_TRUE(shutdown_called) fails in
SetUpTestCase and gtest 1.17 skips every test of the suite. The fixture now
owns the test name itself (on the same shared session connection) before the
manager is created; GDBus reports ALREADY_OWNER as acquired, so the manager's
own server still gets it. Nothing else in the test or the code changes.
"""
import sys

p = sys.argv[1]
s = open(p).read()

old = "    manager = std::make_shared<MockGnomeSessionManager>();\n"
assert s.count(old) == 1, "manager construction not found exactly once"
new = (
    "    bool test_name_owned = false;\n"
    "    test_name_owner_ = std::make_shared<DBusServer>(TEST_SERVER_NAME);\n"
    "    test_name_owner_->name_acquired.connect([&test_name_owned] { test_name_owned = true; });\n"
    "    Utils::WaitUntilMSec(test_name_owned);\n"
    "    ASSERT_TRUE(test_name_owned);\n"
    + old
)
s = s.replace(old, new)

decl = "  static DBusProxy::Ptr shell_proxy_;\n"
assert s.count(decl) == 1, "shell_proxy_ declaration not found"
s = s.replace(decl, decl + "  static DBusServer::Ptr test_name_owner_;\n")

defn = "DBusProxy::Ptr TestGnomeSessionManager::shell_proxy_;\n"
assert s.count(defn) == 1, "shell_proxy_ definition not found"
s = s.replace(defn, defn + "DBusServer::Ptr TestGnomeSessionManager::test_name_owner_;\n")

open(p, "w").write(s)
