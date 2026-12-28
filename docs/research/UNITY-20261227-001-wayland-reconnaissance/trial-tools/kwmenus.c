/* kwmenus - throw-away trial (UNITY-20261227-001): lists KWin's windows and the menu address it hands out
 * (org_kde_plasma_window_management). KWin restricts the protocol: start it with KWIN_WAYLAND_NO_PERMISSION_CHECKS=1. */
#include <stdio.h>
#include <string.h>
#include <wayland-client.h>
#include "pwm-client.h"
static struct org_kde_plasma_window_management *mgr;
struct w { char title[200], app[200], svc[200], path[200]; uint32_t state; };
static struct w W[64]; static int n;
#define F(name, field) static void name(void *d, struct org_kde_plasma_window *p, const char *s) { snprintf(((struct w*)d)->field, 200, "%s", s); }
F(title, title) F(app, app)
static void menu(void *d, struct org_kde_plasma_window *p, const char *s, const char *o) { struct w *w = d; snprintf(w->svc, 200, "%s", s); snprintf(w->path, 200, "%s", o); }
static void state(void *d, struct org_kde_plasma_window *p, uint32_t f) { ((struct w*)d)->state = f; }
static void nop() {}
static struct org_kde_plasma_window_listener wl;
static void add(uint32_t id, const char *uuid) {
    struct org_kde_plasma_window *p = uuid ? org_kde_plasma_window_management_get_window_by_uuid(mgr, uuid) : org_kde_plasma_window_management_get_window(mgr, id);
    if (n < 64) org_kde_plasma_window_add_listener(p, &wl, &W[n++]); }
static void m_window(void *d, struct org_kde_plasma_window_management *m, uint32_t id) { if (org_kde_plasma_window_management_get_version(m) < 13) add(id, 0); }
static void m_uuid(void *d, struct org_kde_plasma_window_management *m, uint32_t id, const char *u) { add(id, u); }
static struct org_kde_plasma_window_management_listener ml;
static void glob(void *d, struct wl_registry *r, uint32_t name, const char *i, uint32_t v) {
    if (!strcmp(i, org_kde_plasma_window_management_interface.name)) { mgr = wl_registry_bind(r, name, &org_kde_plasma_window_management_interface, v < 16 ? v : 16); org_kde_plasma_window_management_add_listener(mgr, &ml, 0); } }
static const struct wl_registry_listener rl = { glob, (void*)nop };
int main(void) {
    void (**f)(void) = (void*)&wl; for (unsigned i = 0; i < sizeof wl / sizeof *f; i++) f[i] = (void(*)(void))nop;
    f = (void*)&ml; for (unsigned i = 0; i < sizeof ml / sizeof *f; i++) f[i] = (void(*)(void))nop;
    wl.title_changed = title; wl.app_id_changed = app; wl.state_changed = state; wl.application_menu = menu;
    ml.window = m_window; ml.window_with_uuid = m_uuid;
    struct wl_display *dp = wl_display_connect(0); if (!dp) { puts("no display"); return 1; }
    wl_registry_add_listener(wl_display_get_registry(dp), &rl, 0);
    for (int i = 0; i < 4; i++) wl_display_roundtrip(dp);
    if (!mgr) { puts("KWin does not offer the window list here"); return 2; }
    for (int i = 0; i < n; i++) printf("%s\t%s\t%s\t%s\tactive=%d\n", W[i].app, W[i].title, W[i].svc, W[i].path, W[i].state & 1);
    return 0; }
