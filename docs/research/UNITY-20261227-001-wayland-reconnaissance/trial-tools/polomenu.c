/* polomenu - throw-away trial: prints what Polo tells a panel about the active window (mate_appmenu_manager_v1) */
#include <stdio.h>
#include <string.h>
#include <wayland-client.h>
#include "mam-client.h"
static struct mate_appmenu_manager_v1 *m;
static void act(void *d, struct mate_appmenu_manager_v1 *o, const char *a, const char *t, uint32_t p, const char *s, const char *q) { printf("active: %s | %s | pid %u | %s | %s\n", a, t, p, s ? s : "-", q ? q : "-"); fflush(stdout); }
static void none(void *d, struct mate_appmenu_manager_v1 *o) { puts("no active window"); fflush(stdout); }
static const struct mate_appmenu_manager_v1_listener l = { .active_window = act, .no_active_window = none };
static void g(void *d, struct wl_registry *r, uint32_t n, const char *i, uint32_t v) { if (!strcmp(i, "mate_appmenu_manager_v1")) { m = wl_registry_bind(r, n, &mate_appmenu_manager_v1_interface, 1); mate_appmenu_manager_v1_add_listener(m, &l, 0); } }
static void rm(void *d, struct wl_registry *r, uint32_t n) {}
static const struct wl_registry_listener rl = { g, rm };
int main(void) { struct wl_display *d = wl_display_connect(0); if (!d) return 1; wl_registry_add_listener(wl_display_get_registry(d), &rl, 0); wl_display_roundtrip(d); if (!m) { puts("not offered"); return 2; } while (wl_display_dispatch(d) != -1); return 0; }
