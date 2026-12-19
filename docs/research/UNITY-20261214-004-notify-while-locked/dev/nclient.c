/* nclient STEP... - UNITY-20261214-004, test-only client for the dev chroot and target smoke runs. One session-bus
 * connection runs the steps in order and prints, with times since start, every Notify reply and every
 * NotificationClosed it receives (so closes for its own ids are seen, which notify-send cannot do). Steps:
 *   n:APP:SUMMARY[:critical|:replace=ID|:sync]   Notify (expire -1); prints the returned id
 *   c:ID                                          CloseNotification(ID); ID "last" = the last returned id
 *   (replace=last likewise)
 *   lock / unlock                                 org.gnome.ScreenSaver.SetActive(true/false) on ss-stub
 *   s:SECONDS                                     wait, dispatching signals
 *   x:COMMAND                                     run a shell command line (lock/unlock with loginctl, chvt,
 *                                                 a screenshot) without dropping this connection
 * Ordinary notifications only; nothing malformed is sent. */
#include <gio/gio.h>
#include <stdlib.h>
#include <string.h>

static gint64 t0;
static guint  last_id;

static void
on_signal (GDBusConnection* c, const gchar* sender, const gchar* path, const gchar* iface,
           const gchar* name, GVariant* params, gpointer data)
{
  guint id, reason;

  g_variant_get (params, "(uu)", &id, &reason);
  g_print ("%7.3f closed id=%u reason=%u\n", (g_get_monotonic_time () - t0) / 1e6, id, reason);
}

static void
wait_s (double s)
{
  gint64 end = g_get_monotonic_time () + (gint64) (s * 1e6);

  while (g_get_monotonic_time () < end)
    {
      g_main_context_iteration (NULL, FALSE);
      g_usleep (10000);
    }
}

int
main (int argc, char** argv)
{
  GError* err = NULL;
  GDBusConnection* bus = g_bus_get_sync (G_BUS_TYPE_SESSION, NULL, &err);

  if (!bus)
    {
      g_printerr ("no bus: %s\n", err->message);
      return 1;
    }
  t0 = g_get_monotonic_time ();
  g_dbus_connection_signal_subscribe (bus, NULL, "org.freedesktop.Notifications", "NotificationClosed",
                                      "/org/freedesktop/Notifications", NULL, G_DBUS_SIGNAL_FLAGS_NONE,
                                      on_signal, NULL, NULL);
  for (int i = 1; i < argc; i++)
    {
      gchar** f = g_strsplit (argv[i], ":", -1);

      if (g_strcmp0 (f[0], "n") == 0 && f[1] && f[2])
        {
          GVariantBuilder hints;
          guint replaces = 0;

          g_variant_builder_init (&hints, G_VARIANT_TYPE ("a{sv}"));
          for (int k = 3; f[k]; k++)
            {
              if (g_strcmp0 (f[k], "critical") == 0)
                g_variant_builder_add (&hints, "{sv}", "urgency", g_variant_new_byte (2));
              else if (g_strcmp0 (f[k], "sync") == 0)
                g_variant_builder_add (&hints, "{sv}", "x-canonical-private-synchronous",
                                       g_variant_new_string ("volume"));
              else if (g_str_has_prefix (f[k], "replace="))
                replaces = g_strcmp0 (f[k] + 8, "last") == 0 ? last_id : (guint) atoi (f[k] + 8);
            }
          GVariant* r = g_dbus_connection_call_sync (bus, "org.freedesktop.Notifications",
                                                     "/org/freedesktop/Notifications",
                                                     "org.freedesktop.Notifications", "Notify",
                                                     g_variant_new ("(susssasa{sv}i)", f[1], replaces, "", f[2],
                                                                    "body", NULL, &hints, -1),
                                                     G_VARIANT_TYPE ("(u)"), G_DBUS_CALL_FLAGS_NONE, 5000,
                                                     NULL, &err);
          guint id = 0;
          if (r)
            {
              g_variant_get (r, "(u)", &id);
              g_variant_unref (r);
              last_id = id;
            }
          g_print ("%7.3f notify %s/%s -> id=%u%s%s\n", (g_get_monotonic_time () - t0) / 1e6, f[1], f[2], id,
                   err ? " ERROR " : "", err ? err->message : "");
          g_clear_error (&err);
        }
      else if (g_strcmp0 (f[0], "c") == 0 && f[1])
        {
          g_dbus_connection_call_sync (bus, "org.freedesktop.Notifications", "/org/freedesktop/Notifications",
                                       "org.freedesktop.Notifications", "CloseNotification",
                                       g_variant_new ("(u)", g_strcmp0 (f[1], "last") == 0 ? last_id : (guint) atoi (f[1])), NULL,
                                       G_DBUS_CALL_FLAGS_NONE, 5000, NULL, NULL);
          g_print ("%7.3f close-call id=%s\n", (g_get_monotonic_time () - t0) / 1e6, f[1]);
        }
      else if (g_strcmp0 (f[0], "lock") == 0 || g_strcmp0 (f[0], "unlock") == 0)
        {
          g_dbus_connection_call_sync (bus, "org.gnome.ScreenSaver", "/org/gnome/ScreenSaver",
                                       "org.gnome.ScreenSaver", "SetActive",
                                       g_variant_new ("(b)", g_strcmp0 (f[0], "lock") == 0), NULL,
                                       G_DBUS_CALL_FLAGS_NONE, 5000, NULL, NULL);
          g_print ("%7.3f %s\n", (g_get_monotonic_time () - t0) / 1e6, f[0]);
        }
      else if (g_strcmp0 (f[0], "x") == 0 && strlen (argv[i]) > 2)
        {
          gint status = 0;

          g_spawn_command_line_sync (argv[i] + 2, NULL, NULL, &status, NULL);
          g_print ("%7.3f ran '%s' status %d\n", (g_get_monotonic_time () - t0) / 1e6, argv[i] + 2, status);
        }
      else if (g_strcmp0 (f[0], "s") == 0 && f[1])
        wait_s (g_ascii_strtod (f[1], NULL));
      wait_s (0.05);
      g_strfreev (f);
    }
  return 0;
}
