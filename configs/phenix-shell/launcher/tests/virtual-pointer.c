/* Actual compositor pointer events, not calls into QML delegates. */
#define _POSIX_C_SOURCE 200809L
#include <linux/input-event-codes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <wayland-client.h>
#include "virtual-pointer-client.h"

static struct zwlr_virtual_pointer_manager_v1 *manager;
static struct wl_seat *seat;

static void global(void *data, struct wl_registry *registry, uint32_t name,
                   const char *interface, uint32_t version) {
    (void)data; (void)version;
    if (!strcmp(interface, "zwlr_virtual_pointer_manager_v1"))
        manager = wl_registry_bind(registry, name, &zwlr_virtual_pointer_manager_v1_interface, 1);
    else if (!strcmp(interface, "wl_seat") && !seat)
        seat = wl_registry_bind(registry, name, &wl_seat_interface, 1);
}
static void removed(void *data, struct wl_registry *registry, uint32_t name) {
    (void)data; (void)registry; (void)name;
}
static const struct wl_registry_listener listener = { global, removed };
static uint32_t millis(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (uint32_t)(t.tv_sec * 1000ULL + t.tv_nsec / 1000000ULL);
}
static void pause_ms(long ms) {
    struct timespec t = { ms / 1000, (ms % 1000) * 1000000 };
    nanosleep(&t, NULL);
}
static void motion(struct zwlr_virtual_pointer_v1 *p, uint32_t x, uint32_t y, uint32_t w, uint32_t h) {
    zwlr_virtual_pointer_v1_motion_absolute(p, millis(), x, y, w, h);
    zwlr_virtual_pointer_v1_frame(p);
}
static void button(struct zwlr_virtual_pointer_v1 *p, uint32_t state) {
    zwlr_virtual_pointer_v1_button(p, millis(), BTN_LEFT, state);
    zwlr_virtual_pointer_v1_frame(p);
}
int main(int argc, char **argv) {
    int hover_only = argc == 6 && !strcmp(argv[5], "hover");
    if (argc != 5 && argc != 7 && !hover_only) {
        fprintf(stderr, "usage: pointer WIDTH HEIGHT X Y [END_X END_Y]\n");
        return 2;
    }
    int w = atoi(argv[1]), h = atoi(argv[2]), x = atoi(argv[3]), y = atoi(argv[4]);
    int ex = argc == 7 ? atoi(argv[5]) : x, ey = argc == 7 ? atoi(argv[6]) : y;
    if (w <= 0 || h <= 0 || x < 0 || x >= w || y < 0 || y >= h || ex < 0 || ex >= w || ey < 0 || ey >= h)
        return 2;
    struct wl_display *d = wl_display_connect(NULL);
    if (!d) return 1;
    struct wl_registry *registry = wl_display_get_registry(d);
    wl_registry_add_listener(registry, &listener, NULL);
    if (wl_display_roundtrip(d) < 0 || !manager || !seat) return 1;
    struct zwlr_virtual_pointer_v1 *p = zwlr_virtual_pointer_manager_v1_create_virtual_pointer(manager, seat);
    if (hover_only) {
        motion(p, 4, 4, w, h);
        if (wl_display_roundtrip(d) < 0) return 1;
        pause_ms(100);
    }
    motion(p, x, y, w, h);
    if (wl_display_roundtrip(d) < 0) return 1;
    pause_ms(80);
    if (hover_only) {
        // A motion stream also tests transitions when the compositor has
        // coalesced the initial absolute event.
        for (int i = 0; i < 30; ++i) {
            motion(p, x + (i % 2), y, w, h);
            if (wl_display_roundtrip(d) < 0) return 1;
            pause_ms(100);
        }
        motion(p, 4, 4, w, h);
        if (wl_display_roundtrip(d) < 0) return 1;
        pause_ms(100);
        zwlr_virtual_pointer_v1_destroy(p);
        wl_display_roundtrip(d);
        wl_display_disconnect(d);
        return 0;
    }
    button(p, WL_POINTER_BUTTON_STATE_PRESSED);
    if (wl_display_roundtrip(d) < 0) return 1;
    if (argc == 7) {
        for (int i = 1; i <= 16; ++i) {
            motion(p, x + (ex - x) * i / 16, y + (ey - y) * i / 16, w, h);
            if (wl_display_roundtrip(d) < 0) return 1;
            pause_ms(16);
        }
    }
    pause_ms(80);
    button(p, WL_POINTER_BUTTON_STATE_RELEASED);
    if (wl_display_roundtrip(d) < 0) return 1;
    zwlr_virtual_pointer_v1_destroy(p);
    wl_display_roundtrip(d);
    wl_display_disconnect(d);
    return 0;
}
