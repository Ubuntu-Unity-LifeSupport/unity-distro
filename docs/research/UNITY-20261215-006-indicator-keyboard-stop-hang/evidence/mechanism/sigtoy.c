/* sigtoy - UNITY-20261215-006 test program (never the service): a GLib main loop that ends on SIGTERM.
 *   sigtoy signal   SIGTERM handler installed with signal(), calling g_main_loop_quit() (indicator-keyboard's pattern)
 *   sigtoy unix     SIGTERM handled with g_unix_signal_add(), quitting from the main loop
 *   sigtoy default  no handler: SIGTERM's default action
 * A 1 ms timeout keeps the loop iterating. Prints its pid, then "loop ended" when the loop returns. */
#include <glib.h>
#include <glib-unix.h>
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

static GMainLoop *loop;

static void on_term (int sig) { (void) sig; g_main_loop_quit (loop); }
static gboolean on_term_unix (gpointer data) { (void) data; g_main_loop_quit (loop); return G_SOURCE_REMOVE; }
static gboolean tick (gpointer data) { (void) data; return G_SOURCE_CONTINUE; }

int main (int argc, char **argv)
{
  const char *mode = argc > 1 ? argv[1] : "signal";
  loop = g_main_loop_new (NULL, FALSE);
  if (!strcmp (mode, "signal"))
    signal (SIGTERM, on_term);
  else if (!strcmp (mode, "unix"))
    g_unix_signal_add (SIGTERM, on_term_unix, NULL);
  g_timeout_add (1, tick, NULL);
  printf ("sigtoy %s pid %d\n", mode, (int) getpid ());
  fflush (stdout);
  g_main_loop_run (loop);
  printf ("loop ended\n");
  return 0;
}
