logs/01-06 were run with the first +unity9 build (package f37833e; cinnamon-session_6.4.2-1+unity9_amd64.deb
sha256 f03fb4d6..., cinnamon-session-common c5b65e7f...). The final build (package 131b643) differs only in one log
line's level in csm-systemd.c (the session source, g_message -> g_warning, because the session manager's handler logs
WARNING and above by default, mdm-log.c:40). P6 is repeated on the final build; the other tests from 07 on run on it.
