#!/usr/bin/python3
"""rows13.py CASE SECONDS - target, session of mike: ordinary notifications for the rows after the code review; prints every signal with its time.
CASE: update (one with buttons, new text five times a second) | resident (buttons, stays after an answer) | title (a very long title, buttons) | longdef (long text with a
default action) | names (the same picture under each of the three names, windows and bubbles) | queued (two plain ones, the second replaced by one with a button while it waits)"""
import sys
import time
from gi.repository import Gio, GLib

case, secs = sys.argv[1], int(sys.argv[2])
b = Gio.bus_get_sync(Gio.BusType.SESSION)
P = ('org.freedesktop.Notifications', '/org/freedesktop/Notifications', 'org.freedesktop.Notifications')
t0 = time.time()
closed = set()


def say(*a):
    print('%5.1f' % (time.time() - t0), *a, flush=True)


def send(old, title, body, actions=(), hints=None, icon='x-office-calendar', timeout=-1, app='Проверка'):
    return b.call_sync(*P, 'Notify', GLib.Variant('(susssasa{sv}i)', (app, old, icon, title, body, list(actions), hints or {}, timeout)), None, 0, 5000).unpack()[0]


def signal(conn, sender, path, iface, name, params):
    say(name, params.unpack())
    if name == 'NotificationClosed':
        closed.add(params.unpack()[0])


b.signal_subscribe(None, P[2], None, P[1], None, 0, signal)
loop = GLib.MainLoop()
LONG = ' '.join('Строка %d длинного текста, который не помещается в окне.' % i for i in range(1, 25))
if case == 'update':
    state = {'n': 0, 'id': send(0, 'Загрузка', '0 %', ('cancel', 'Отмена', 'pause', 'Пауза'))}
    say('number', state['id'])

    def tick():
        if state['id'] in closed:
            return False
        state['n'] += 1
        i = send(state['id'], 'Загрузка', '%d %%' % (state['n'] % 100), ('cancel', 'Отмена', 'pause', 'Пауза'))
        if i != state['id']:
            say('NEW NUMBER', i)
            state['id'] = i
        return True
    GLib.timeout_add(200, tick)
    GLib.timeout_add_seconds(secs - 1, lambda: say('updates sent', state['n']))
elif case == 'resident':
    say('number', send(0, 'Проигрыватель', 'Кнопки остаются после ответа', ('prev', 'Назад', 'next', 'Дальше'), {'resident': GLib.Variant('b', True)}))
elif case == 'title':
    say('number', send(0, 'Очень длинный заголовок, ' * 14 + 'конец', 'Текст под ним.\nВторая строка.', ('yes', 'Да', 'no', 'Нет'), app='Программа с длинным именем ' * 5))
elif case == 'longdef':
    say('number', send(0, 'Письмо', LONG, ('default', 'Открыть', 'del', 'Удалить')))
elif case == 'names':
    px = bytes(v for y in range(64) for x in range(64) for v in ((255, 180, 0, 255) if (x // 16 + y // 16) % 2 else (0, 120, 255, 255)))
    pic = GLib.Variant('(iiibiiay)', (64, 64, 256, True, 8, 4, px))
    for n in ('image-data', 'image_data', 'icon_data'):
        say(n, 'window', send(0, n, 'окно', ('a', 'Да'), {n: pic}, ''))
    for n in ('image-data', 'image_data', 'icon_data'):
        say(n, 'bubble', send(0, n, 'пузырь', (), {n: pic}, ''))
elif case == 'icondata':
    px = bytes(v for y in range(64) for x in range(64) for v in ((255, 180, 0, 255) if (x // 16 + y // 16) % 2 else (0, 120, 255, 255)))
    say('bubble', send(0, 'icon_data', 'пузырь', (), {'icon_data': GLib.Variant('(iiibiiay)', (64, 64, 256, True, 8, 4, px))}, ''))
elif case == 'queued':
    say('number', send(0, 'Первый', 'обычный пузырь'))
    two = send(0, 'Второй', '10 %')
    say('number', two)
    say('replaced', send(two, 'Второй', 'Готово', ('open', 'Открыть')))
GLib.timeout_add_seconds(secs, loop.quit)
loop.run()
say('end')
