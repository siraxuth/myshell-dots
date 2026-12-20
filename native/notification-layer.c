#define _GNU_SOURCE
#include <dlfcn.h>
#include <string.h>
/* SwayNC 0.12 maps ignore-exclusive-zone to a positive zone. A negative
   zone is the layer-shell value for reaching the physical screen edges. */
void gtk_layer_set_exclusive_zone(void *window, int zone) {
    void (*set_zone)(void *, int) = dlsym(RTLD_NEXT, "gtk_layer_set_exclusive_zone");
    const char *(*get_namespace)(void *) = dlsym(RTLD_NEXT, "gtk_layer_get_namespace");
    const char *name = get_namespace ? get_namespace(window) : 0;
    if (set_zone) set_zone(window, name && !strcmp(name, "swaync-control-center") ? -1 : zone);
}
