#!/usr/bin/env python3
"""inventory.py - UNITY-20261017-001: who launches each /etc/xdg/autostart entry in the Unity session (as mike, ~3 min
after a cold boot with cinnamon-session --debug). Prints a table:
  file | csm (cinnamon-session decision: started / not for / disabled / -) | csm if names were split |
  systemd unit state | running processes (pid:parent:cgroup unit) | AutoRestart | keys
"csm if split": cinnamon-session's is_disabled() rule (show_in("GNOME") or show_in(desktop)) applied per name of
XDG_CURRENT_DESKTOP ("Unity:Unity7:ubuntu") instead of to the whole string, i.e. after the quirk is fixed.
"""
import configparser, glob, os, re, subprocess

DESKTOP = 'Unity:Unity7:ubuntu'
journal = subprocess.run(['journalctl', '-b', '--no-pager', '-o', 'cat', '-t', 'cinnamon-session-binary'],
                         capture_output=True, text=True).stdout
units = subprocess.run(['systemctl', '--user', 'list-units', '--all', '--no-legend', '--plain', 'app-*@autostart.service'],
                       capture_output=True, text=True).stdout


def sd_escape(name):
    out = ''
    for ch in name:
        out += ch if (ch.isalnum() or ch in ':_.') else '\\x%02x' % ord(ch)
    return out


def show_in(entry, desk):
    only = [x for x in entry.get('OnlyShowIn', '').split(';') if x]
    notin = [x for x in entry.get('NotShowIn', '').split(';') if x]
    if only:
        return desk in only
    if notin:
        return desk not in notin
    return True


def csm_disabled_whole(entry):
    return not show_in(entry, 'GNOME') and not show_in(entry, DESKTOP)


def show_in_list(entry, names):
    """GLib g_desktop_app_info_get_show_in() with a desktop list: the first name found in OnlyShowIn shows, the first
    found in NotShowIn hides; no match -> shown unless OnlyShowIn is set."""
    only = [x for x in entry.get('OnlyShowIn', '').split(';') if x]
    notin = [x for x in entry.get('NotShowIn', '').split(';') if x]
    for n in names:
        if n in only:
            return True
        if n in notin:
            return False
    return not only


def csm_disabled_split(entry):
    return not show_in(entry, 'GNOME') and not show_in_list(entry, DESKTOP.split(':'))


def procs_for(execline):
    if not execline:
        return ''
    argv0 = os.path.basename(execline.split()[0])
    if argv0 in ('sh', 'bash', 'env'):
        parts = execline.split()
        argv0 = os.path.basename(parts[-1]) if len(parts) > 1 else argv0
    out = []
    for p in glob.glob('/proc/[0-9]*'):
        try:
            cmd = open(p + '/cmdline', 'rb').read().split(b'\0')
            if not cmd or not cmd[0]:
                continue
            names = [os.path.basename(c.decode(errors='replace')) for c in cmd[:3]]
            if argv0 not in names:
                continue
            stat = open(p + '/stat').read()
            ppid = stat.rsplit(')', 1)[1].split()[1]
            pcomm = open('/proc/%s/comm' % ppid).read().strip() if os.path.exists('/proc/%s/comm' % ppid) else '?'
            cg = open(p + '/cgroup').read().strip().split('/')[-1]
            out.append('%s:%s:%s' % (os.path.basename(p), pcomm, cg))
        except Exception:
            pass
    return ' '.join(sorted(out))


rows = []
for f in sorted(glob.glob('/etc/xdg/autostart/*.desktop')):
    name = os.path.basename(f)
    cp = configparser.RawConfigParser(strict=False, interpolation=None)
    cp.optionxform = str
    try:
        cp.read(f)
        e = dict(cp['Desktop Entry'])
    except Exception as ex:
        rows.append((name, 'parse error %s' % ex))
        continue
    if re.search(r'^app %s is disabled|app [^ ]+ .*%s' % (re.escape(name), re.escape(name)), journal, re.M):
        pass
    started = re.search(r'starting %s:' % re.escape(name), journal) is not None
    csm = 'started' if started else ('not-for' if csm_disabled_whole(e) else '-')
    split = 'off' if csm_disabled_split(e) else 'on'
    unit = 'app-%s@autostart.service' % sd_escape(name[:-8])
    m = re.search(r'^%s\s+(\S+)\s+(\S+)\s+(\S+)' % re.escape(unit), units, re.M)
    ustate = '%s/%s' % (m.group(2), m.group(3)) if m else 'none'
    keys = ' '.join('%s=%s' % (k, e[k]) for k in ('OnlyShowIn', 'NotShowIn', 'X-systemd-skip', 'X-GNOME-HiddenUnderSystemd',
                                                    'AutostartCondition', 'X-GNOME-Autostart-enabled', 'Hidden',
                                                    'X-GNOME-Autostart-Phase') if k in e)
    rows.append((name, csm, split, ustate, procs_for(e.get('Exec', '')), e.get('X-GNOME-AutoRestart', ''), keys,
                 e.get('Exec', '')))

for r in rows:
    print(' | '.join(r))
