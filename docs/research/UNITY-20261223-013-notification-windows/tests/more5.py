#!/usr/bin/python3
"""more5.py CASE SECONDS - target, session of mike: rows that the Verifier missed; ordinary notifications, prints signals and errors with their time.
CASE: height (one message, five updates a second, text of 1 to 4 lines in turn; buttons) | below (the same, and a second message below it) | grow (text short, long, short) |
foreign (a second program tries to replace and to close the message of the first; then the first closes it itself) | many (12 messages with a button, 0.2 s apart) |
urgent (6 messages that fill the column, then the last, waiting one becomes urgent) | limit (messages with a button until the daemon says no, then an update of the first)"""
import sys
import time
from gi.repository import Gio, GLib

case, secs = sys.argv[1], int(sys.argv[2])
P = ('org.freedesktop.Notifications', '/org/freedesktop/Notifications', 'org.freedesktop.Notifications')
FLAGS = Gio.DBusConnectionFlags.AUTHENTICATION_CLIENT | Gio.DBusConnectionFlags.MESSAGE_BUS_CONNECTION
ADDR = Gio.dbus_address_get_for_bus_sync(Gio.BusType.SESSION)
t0 = time.time()
closed = set()


def say(*a):
    print('%5.1f' % (time.time() - t0), *a, flush=True)


def program(name):
    b = Gio.DBusConnection.new_for_address_sync(ADDR, FLAGS, None, None)

    def signal(conn, sender, path, iface, sig, params):
        say(name, sig, params.unpack())
        if sig == 'NotificationClosed':
            closed.add(params.unpack()[0])
    b.signal_subscribe(None, P[2], None, P[1], None, 0, signal)
    return b


def send(b, old, title, body, actions=('yes', 'Да', 'no', 'Нет'), urgency=1):
    try:
        return b.call_sync(*P, 'Notify', GLib.Variant('(susssasa{sv}i)', ('Проверка', old, 'x-office-calendar', title, body, list(actions),
                           {'urgency': GLib.Variant('y', urgency)}, -1)), None, 0, 5000).unpack()[0]
    except GLib.Error as e:
        say('error', e.message[-60:])
        return 0


def close(b, n):
    b.call_sync(*P, 'CloseNotification', GLib.Variant('(u)', (n,)), None, 0, 5000)


one = program('one')
loop = GLib.MainLoop()
LINE = 'Строка текста, которая занимает почти всю ширину. '
if case in ('height', 'below'):
    st = {'n': 0, 'id': send(one, 0, 'Меняется', 'x', ('default', 'Открыть', 'yes', 'Да', 'no', 'Нет'))}
    say('number', st['id'])
    if case == 'below':
        say('below it', send(one, 0, 'Ниже', 'Стоит под ним'))

    def tick():
        if st['id'] in closed:
            return False
        st['n'] += 1
        send(one, st['id'], 'Меняется', LINE * (1 + st['n'] % 3), ('default', 'Открыть', 'yes', 'Да', 'no', 'Нет'))
        return True
    GLib.timeout_add(200, tick)
elif case == 'grow':
    n = send(one, 0, 'Растёт', 'коротко')
    say('number', n)
    GLib.timeout_add_seconds(3, lambda: say('long', send(one, n, 'Растёт', LINE * 20)) and False)
    GLib.timeout_add_seconds(7, lambda: say('short', send(one, n, 'Растёт', 'снова коротко')) and False)
elif case == 'foreign':
    two = program('two')
    n = send(one, 0, 'Первая программа', 'это её сообщение')
    say('one sent', n)
    say('two replaces it, gets', send(two, n, 'Вторая программа', 'чужое'))
    close(two, n)
    say('two closed', n)
    GLib.timeout_add_seconds(6, lambda: (close(one, n), say('one closed', n)) and False)
elif case == 'many':
    say('numbers', [send(one, 0, 'Сообщение %d' % i, 'текст', ('yes', 'Да')) for i in range(1, 13) if not time.sleep(0.2)])
elif case == 'urgent':
    ids = [send(one, 0, 'Сообщение %d' % i, 'текст', ('yes', 'Да')) for i in range(1, 7)]
    say('numbers', ids)
    GLib.timeout_add_seconds(4, lambda: say('the last one is urgent now', send(one, ids[-1], 'Сообщение 6', 'теперь срочное', ('yes', 'Да'), 2)) and False)
elif case == 'limit':
    ids = []
    while len(ids) < 60:
        i = send(one, 0, 'Сообщение %d' % (len(ids) + 1), 'текст', ('yes', 'Да'))
        if not i:
            break
        ids.append(i)
        time.sleep(0.1)
    say('accepted', len(ids))
    say('update of the first', send(one, ids[0], 'Сообщение 1', 'обновлено', ('yes', 'Да')))
GLib.timeout_add_seconds(secs, loop.quit)
loop.run()
say('end')
