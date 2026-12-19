/* ss-stub.c ACTIVE - UNITY-20261214-004, test-only: a stand-in for a screen locker in the dev chroot. Owns
 * org.gnome.ScreenSaver on the session bus, answers GetActive with its state (ACTIVE 0 or 1 at start), and has a
 * test method SetActive(b) that changes the state and emits ActiveChanged(b), as light-locker and Unity do. */
#include <gio/gio.h>
#include <stdlib.h>

static gboolean active;
static GDBusConnection* bus;

static const gchar xml[] =
  "<node><interface name='org.gnome.ScreenSaver'>"
  "<method name='GetActive'><arg type='b' direction='out'/></method>"
  "<method name='SetActive'><arg type='b' direction='in'/></method>"
  "<signal name='ActiveChanged'><arg type='b'/></signal>"
  "</interface></node>";

static void
on_call (GDBusConnection* c, const gchar* sender, const gchar* path, const gchar* iface,
         const gchar* method, GVariant* params, GDBusMethodInvocation* inv, gpointer data)
{
  if (g_strcmp0 (method, "GetActive") == 0)
    g_dbus_method_invocation_return_value (inv, g_variant_new ("(b)", active));
  else
    {
      g_variant_get (params, "(b)", &active);
      g_dbus_connection_emit_signal (bus, NULL, "/org/gnome/ScreenSaver", "org.gnome.ScreenSaver",
                                     "ActiveChanged", g_variant_new ("(b)", active), NULL);
      g_dbus_method_invocation_return_value (inv, NULL);
    }
}

static const GDBusInterfaceVTable vtable = { on_call, NULL, NULL };

static void
on_bus (GDBusConnection* c, const gchar* name, gpointer data)
{
  GDBusNodeInfo* info = g_dbus_node_info_new_for_xml (xml, NULL);

  bus = c;
  g_dbus_connection_register_object (c, "/org/gnome/ScreenSaver", info->interfaces[0], &vtable,
                                     NULL, NULL, NULL);
}

int
main (int argc, char** argv)
{
  active = argc > 1 && atoi (argv[1]) != 0;
  g_bus_own_name (G_BUS_TYPE_SESSION, "org.gnome.ScreenSaver", G_BUS_NAME_OWNER_FLAGS_NONE,
                  on_bus, NULL, NULL, NULL, NULL);
  g_main_loop_run (g_main_loop_new (NULL, FALSE));
  return 0;
}
