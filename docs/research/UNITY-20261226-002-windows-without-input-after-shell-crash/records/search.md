UNITY-20261226-002: is it stock, is it known - a delegated search, 2026-12-26 about 06:50-06:55Z (search only).
Result: KNOWN_NOT_FIXED (the symptom is reported; the cause is not named anywhere found). Launchpad pages not yet reread by me.
- Upstream today: GitLab ubuntu-unity/unity/unity, branch ubuntu/devel, head 6f01ccb7 (2026-04-21): inputremover.cpp still has
  both "if (!XGetWindowProperty(" in queryProperty, "(*input[i]).width / .height", and the unchecked second XQueryTree.
  Newest commit touching the file: 6ab9750d (2018-09-26, an import); the code came with lp:unity r3161, the merge of
  lp:~smspillaz/unity/unity.fix_851964 (proposed 2013-02-09), which already had both inverted tests.
- Correction to my brief: the first XQueryTree in sendShapeNotify (line 194) is checked and frees its list (240); only the
  second (244, the else branch) is unchecked and leaks.
- Bugs: LP #851964 "Can't access minimized window after Unity restarts" (2011, Fix Released in unity 6.12.0daily13.02.19.1 -
  the bug this code was written for; a comment of 2013-03-02 says the fix does not work, unanswered); LP #932189 "Minimized
  windows are empty frames on restarting Unity" (2012, Fix Released); LP #976302 (duplicate of #932189, Confirmed); LP #986260
  "after restarting compiz, minimized windows no longer interactive from tasklist / launchers" (2012, compiz Confirmed/High,
  no patch, no activity since 2013); LP #1091600 (bounding shape cleared on minimize, Fix Released, same upload).
- Newest versions: Ubuntu tenacious, stonking and resolute all 7.7.1+26.04.20260306-0ubuntu3 (ours); no Debian package.
- Other distributions: nothing found.
- Gaps: git.launchpad.net/unity and the bzr trunk not readable; other GitLab branches, merge requests and issues not checked;
  AUR blocked; Launchpad's own search gave one empty page.
