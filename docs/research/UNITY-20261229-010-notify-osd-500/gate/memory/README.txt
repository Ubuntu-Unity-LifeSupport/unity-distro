Measured 2026-12-29, 18:17-19:24Z, target-desktop, on a test build made for it: +unity2 with patch 0003 and DEFAULT_ON_SCREEN_TIMEOUT 300
instead of 10000 (notify-osd-measure1.deb, sha256 8ed6e8c8d834d933eea609926ba28f5b00e30810f25c507d7d94342597b157a0). Not a release build.
The first 100 plain notifications were a run of their own; its first line was: "plain pid 4805 start Rss 31.2 MB Private_Dirty 7.3 MB",
its last: "100 number 100 after 49 s Rss 63.9 MB Private_Dirty 28.7 MB".

The last series (leak-sync.txt) ended in a crash, 19:24:09Z. Journal: "fade_cb: assertion 'IS_BUBBLE (bubble)' failed" seven times and more,
then "Main process exited, code=dumped, status=11/SEGV". Core, frames of notify-osd without symbols:
#0  0x0000613c5a0ada77 in ?? ()
#1  g_closure_invoke () from libgobject-2.0.so.0
#5  g_signal_emit () from libgobject-2.0.so.0
#6  0x0000613c5a0be374 in ?? ()
#7  0x0000613c5a0ba734 in ?? ()
#10 g_main_loop_run () from libglib-2.0.so.0
#12 main ()
