UNITY-20261226-002: Launchpad pages read on 2026-12-26 at 07:02Z through the web-fetch agent (public pages).
- LP #851964 "Can't access minimized window after Unity restarts", 2011-09-16; Unity and unity (Ubuntu): Fix Released, Medium.
  Steps: minimize a window, run "unity --replace", try to switch to it by launcher, spread or Alt+Tab: "You can't."
  Branch lp:~smspillaz/unity/unity.fix_851964, lp:unity r3161, released in unity 6.12.0daily13.02.19.1-0ubuntu1.
  Comment #4 of 2013-03-02: "Still not working as far as I can see, clicking the icon for a minimized window after unity is
  replaced makes the icon dissapear and nothing more happen." Last activity 2013-04-09 (status set).
- LP #986260 "after restarting compiz, minimized windows no longer interactive from tasklist / launchers
  (AWN/dockbarX/Cairo-Dock)", 2012-04-20; Compiz: Confirmed, High, milestone 0.9.11.0; Compiz Core: New. No branch or patch.
  Workaround given: minimize all windows by hand, then the launcher works again.
- LP #932189 "Minimized windows are empty frames on restarting Unity", 2012-02-14; Compiz, Unity and both Ubuntu tasks:
  Fix Released, Medium; 5 duplicates (#976302, #1000745, #1030480, #1061383, #1062190); comments say it also happens after
  a Unity crash with a minimized window; last comment 2014-01-21 "This seems fixed in current trunk". No branch linked.
- LP #976302 "Minimized windows becomes unresponsive when Unity is restarted", 2012-04-08; Confirmed; duplicate of #932189:
  "The minimized window becomes unusable by becoming transparent."
- LP #1091600 "Unity unnecessarily clears the ShapeBounding shape of windows on minimize", 2012-12-18; Fix Released; lp:unity
  r3162, same upload as #851964's fix.
