# UNITY-20261229-015: notify-osd grows with each picture

Status: published 2026-12-30. notify-osd 0.9.35+20.04.20191129-3+unity4
(`218d9bf`), on top of +unity3 (UNITY-20261229-010).

A program can send a picture with a notification, for example the portrait of
the person who wrote. notify-osd kept the data of every such picture until the
end of the session. Found while reading the code for UNITY-20261223-013.

## Measured

On the test machine, 2026-12-29, one notification updated twice a second, each
time with another picture of 128x128 (64 KB), `tests/picmem.py`, one run each,
private memory of notify-osd in MB:

| pictures | published +unity2 | test build of this change |
|---|---|---|
| 0 | 8.3 | 7.8 |
| 100 | 14.8 | 8.0 |
| 200 | 21.4 | 8.0 |
| 300 | 28.1 | 8.0 |
| 15 s after the last one | 28.1 | 8.0 |

That is 68 KB for each picture of 64 KB: the picture itself and a little more.

Pictures sent under the name `image-data` are not read by this version, so they
were not kept either; `image_data` and `icon_data` are read.

## Change

`debian/patches/0005-Check-the-size-of-a-picture-and-free-it-after-use.patch`:

- the data are freed after the picture was made;
- the size of a picture is checked before it is used, in a small file of its
  own, `src/picture.c`, which needs GLib only. A notification whose picture
  does not pass is shown without it; a bubble that is updated with such a
  picture keeps the one it had (by reading, no row on the test machine).

`debian/rules` runs the new unit test `test-picture` in the package build,
beside `test-held`. The test also passes with the address and
undefined-behaviour sanitizers (`gate/unit-test-sanitizers.txt`).

## Tests

See `gate/target-test.txt`.
