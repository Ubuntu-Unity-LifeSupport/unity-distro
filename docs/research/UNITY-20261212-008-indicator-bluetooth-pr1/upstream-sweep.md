# Existing-fix and expectations sweep (UNITY-20261212-008, 2026-12-12)

A bounded subagent sweep, about 4 minutes. Read-only, nothing was posted anywhere. Summary of its report.

**Result: NOT_FIXED.** No fix in Ubuntu, Debian or upstream; the only fix is Ayatana PR #62, which is the same change, open
with no review.

## LP #1557331
https://bugs.launchpad.net/ubuntu/+source/indicator-bluetooth/+bug/1557331

- "[xenial] bluetooth inidcator menu is listing all scanned devices", filed 2016-03-15 against 0.0.6+16.04.20160214.
- After a scan from Bluetooth Settings, many unknown devices appear in the indicator menu.
- The reporter's expectation: "Compared to 14.04, 12.04, only connected devices will be listed under bluetooth indicator
  menu". The menu goes back to paired devices after about 2 minutes.
- New / Undecided, no comments, no duplicates, no fix.
- Related:
  - LP #1325766 "The bluetooth tab in menu should display the list of paired devices" (2014, New).
  - LP #1465664 "gradual/exponential increase in memory use of indicator-bluetooth" (2015, Confirmed, no root cause).

## AyatanaIndicators/ayatana-indicator-bluetooth
- **PR #62** (sanchox, 2026-11-07): open, not merged, no reviews or comments.
  - Two commits: 8caed04b113b (property churn) and 4801fd9395bd (list only paired, trusted or connected devices).
  - The PR says the filter commit "can be dropped if you prefer to list all devices (see #54)".
- **Issue #54** "[feature request] Enumerate bluetooth devices": open since 2024-10-14, no replies. The requester
  writes that "paired bluetooth devices might be easier".
- **Current code** (tag 26.6.1 a4c9d40d00c2, main af7af21f1be7): src/bluez.vala is the same as Ubuntu's.
  - Every Device1 PropertiesChanged runs update_device(), and every update_device() emits devices_changed.
  - get_devices() returns every device BlueZ knows.
  - device_removed() keeps the proxy.

## Ubuntu, Debian, upstream
- Ubuntu resolute, stonking and tenacious all carry 0.0.6+17.10.20170605-0ubuntu7.
  - git.launchpad.net/ubuntu/+source/indicator-bluetooth ubuntu/devel 3540ba215ffb: bluez.vala unchanged since
    0ubuntu1; no debian/patches.
  - 0ubuntu4-6 are no-change rebuilds; 0ubuntu7 changes a dependency only.
- Debian: no indicator-bluetooth package.
- Upstream lp:indicator-bluetooth (bzr trunk.16.10): 111 revisions, last activity 2017, no merge proposals.
- No Launchpad bug ties unity-panel-service memory growth to Bluetooth scans. The nearest are LP #1465664 (above) and
  LP #1644543 "unity-panel-service uses absurd amounts of memory" (2016; commenters blamed other applications).

## Other desktops
- **GNOME Shell quick settings** (js/ui/status/bluetooth.js, main 43f2d828db60 and tag 49.2):
  - lists devices that are `paired || trusted`;
  - updates only on notify::alias, ::paired, ::trusted and ::connected, batched in one idle callback.
- **KDE bluedevil applet** (src/applet/devicesproxymodel.cpp, master 233590da332b): "Only show paired and connected
  devices in the KCM and applet".
- **blueman** (2.4.6): the tray menu lists only recent connections it made; discovered devices only in the manager
  window.

## Gaps
- The bazaar.launchpad.net browser returned 404, so the last trunk revision message was not read.
- Launchpad search is keyword-based, so a memory bug worded differently could be missed.
- No maintainer has said anything on Ayatana #62 or #54.
