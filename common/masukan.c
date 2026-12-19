// Mouse dan keyboard virtual untuk layar tes. Membaca perintah dari stdin, satu per baris:
// a X Y (posisi mutlak 1280x720) | m DX DY (gerak relatif) | b TOMBOL 0/1 | w DY (roda) | k KODE 0/1 (evdev) | s MS (jeda)
#define _GNU_SOURCE
#include <stdio.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>
#include <xkbcommon/xkbcommon.h>
#include "keyboard.h"
#include "pointer.h"
static struct wl_seat *seat;
static struct zwlr_virtual_pointer_manager_v1 *pm;
static struct zwp_virtual_keyboard_manager_v1 *km;
static void add(void *d, struct wl_registry *r, uint32_t n, const char *i, uint32_t v) {
  if (!strcmp(i, "wl_seat")) seat = wl_registry_bind(r, n, &wl_seat_interface, 1);
  if (!strcmp(i, "zwlr_virtual_pointer_manager_v1")) pm = wl_registry_bind(r, n, &zwlr_virtual_pointer_manager_v1_interface, 1);
  if (!strcmp(i, "zwp_virtual_keyboard_manager_v1")) km = wl_registry_bind(r, n, &zwp_virtual_keyboard_manager_v1_interface, 1);
}
static void del(void *d, struct wl_registry *r, uint32_t n) {}
static const struct wl_registry_listener reg = {add, del};
static uint32_t now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1000 + t.tv_nsec / 1000000; }
int main(void) {
  struct wl_display *d = wl_display_connect(0);
  if (!d) return 1;
  wl_registry_add_listener(wl_display_get_registry(d), &reg, 0);
  wl_display_roundtrip(d);
  if (!seat || !pm || !km) return 2;
  struct zwlr_virtual_pointer_v1 *p = zwlr_virtual_pointer_manager_v1_create_virtual_pointer(pm, seat);
  struct zwp_virtual_keyboard_v1 *k = zwp_virtual_keyboard_manager_v1_create_virtual_keyboard(km, seat);
  struct xkb_context *c = xkb_context_new(0);
  struct xkb_keymap *m = xkb_keymap_new_from_names(c, &(struct xkb_rule_names){.layout = "us"}, 0);
  struct xkb_state *st = xkb_state_new(m);
  char *s = xkb_keymap_get_as_string(m, XKB_KEYMAP_FORMAT_TEXT_V1);
  int fd = memfd_create("keymap", 0);
  if (write(fd, s, strlen(s) + 1) < 0) return 3;
  zwp_virtual_keyboard_v1_keymap(k, 1, fd, strlen(s) + 1);
  wl_display_roundtrip(d);
  char line[128];
  while (fgets(line, sizeof line, stdin)) {
    double x = 0, y = 0;
    sscanf(line + 1, "%lf %lf", &x, &y);
    if (*line == 'a') zwlr_virtual_pointer_v1_motion_absolute(p, now(), x, y, 1280, 720);
    if (*line == 'm') zwlr_virtual_pointer_v1_motion(p, now(), wl_fixed_from_double(x), wl_fixed_from_double(y));
    if (*line == 'b') zwlr_virtual_pointer_v1_button(p, now(), 0x10f + (int)x, (int)y);
    if (*line == 'w') { zwlr_virtual_pointer_v1_axis_source(p, 0); zwlr_virtual_pointer_v1_axis_discrete(p, now(), 0, wl_fixed_from_double(x * 15), (int)x); }
    if (*line == 'k') {
      zwp_virtual_keyboard_v1_key(k, now(), (int)x, (int)y);
      xkb_state_update_key(st, (int)x + 8, y ? XKB_KEY_DOWN : XKB_KEY_UP);
      zwp_virtual_keyboard_v1_modifiers(k, xkb_state_serialize_mods(st, XKB_STATE_MODS_DEPRESSED), 0, 0, 0);
    } else if (*line != 's') zwlr_virtual_pointer_v1_frame(p);
    wl_display_roundtrip(d);
    if (*line == 's') usleep((useconds_t)(x * 1000));
  }
}
