#define _GNU_SOURCE
#include <dlfcn.h>
#include <stddef.h>

/* Hace que la selección de wofi siga al puntero del ratón.
 *
 * wofi usa un GtkFlowBox, que en GTK3 no mueve la selección al pasar el
 * ratón. Este pequeño LD_PRELOAD comprueba periódicamente qué fila hay
 * bajo el puntero y la selecciona.
 *
 * A propósito no se enlaza contra GTK/GLib: los símbolos se resuelven en
 * tiempo de ejecución desde el propio proceso de wofi, así que sigue
 * funcionando aunque cambie la versión de GTK en el sistema.
 */

typedef struct _GtkWidget GtkWidget;
typedef struct _GtkFlowBox GtkFlowBox;
typedef struct _GtkFlowBoxChild GtkFlowBoxChild;
typedef struct _GtkContainer GtkContainer;
typedef struct _GdkWindow GdkWindow;
typedef struct _GdkDisplay GdkDisplay;
typedef struct _GdkSeat GdkSeat;
typedef struct _GdkDevice GdkDevice;

typedef struct _GList {
    void *data;
    struct _GList *next;
    struct _GList *prev;
} GList;

typedef struct {
    int x, y, width, height;
} GdkRectangle;

typedef unsigned int guint;
typedef int gboolean;

extern GtkWidget *gtk_widget_get_toplevel(GtkWidget *widget);
extern GdkWindow *gtk_widget_get_window(GtkWidget *widget);
extern gboolean gtk_widget_get_mapped(GtkWidget *widget);
extern void gtk_widget_get_allocation(GtkWidget *widget, GdkRectangle *allocation);
extern gboolean gtk_widget_translate_coordinates(GtkWidget *src, GtkWidget *dest, int src_x, int src_y, int *dest_x, int *dest_y);
extern GList *gtk_container_get_children(GtkContainer *container);
extern GList *gtk_flow_box_get_selected_children(GtkFlowBox *box);
extern void gtk_flow_box_select_child(GtkFlowBox *box, GtkFlowBoxChild *child);
extern void g_list_free(GList *list);
extern GdkDisplay *gdk_display_get_default(void);
extern GdkSeat *gdk_display_get_default_seat(GdkDisplay *display);
extern GdkDevice *gdk_seat_get_pointer(GdkSeat *seat);
extern void gdk_device_get_position(GdkDevice *device, void **screen, int *x, int *y);
extern int gdk_window_get_origin(GdkWindow *window, int *x, int *y);
extern guint g_timeout_add(guint interval, int (*function)(void *), void *data);

static gboolean select_child_under_pointer(void *data) {
    GtkFlowBox *box = data;
    GtkWidget *toplevel = gtk_widget_get_toplevel((GtkWidget *) box);
    if (!toplevel)
        return 1;

    GdkWindow *window = gtk_widget_get_window(toplevel);
    if (!window)
        return 1;

    GdkDisplay *display = gdk_display_get_default();
    GdkSeat *seat = display ? gdk_display_get_default_seat(display) : NULL;
    GdkDevice *pointer = seat ? gdk_seat_get_pointer(seat) : NULL;
    if (!pointer)
        return 1;

    int gx = 0, gy = 0;
    gdk_device_get_position(pointer, NULL, &gx, &gy);

    int wx = 0, wy = 0;
    if (!gdk_window_get_origin(window, &wx, &wy))
        return 1;

    const int px = gx - wx;
    const int py = gy - wy;

    GList *children = gtk_container_get_children((GtkContainer *) box);
    GList *selected = gtk_flow_box_get_selected_children(box);
    GtkWidget *current = selected ? (GtkWidget *) selected->data : NULL;
    GtkWidget *hit = NULL;

    for (GList *item = children; item; item = item->next) {
        GtkWidget *child = item->data;
        if (!gtk_widget_get_mapped(child))
            continue;

        int cx = 0, cy = 0;
        if (!gtk_widget_translate_coordinates(child, toplevel, 0, 0, &cx, &cy))
            continue;

        GdkRectangle allocation;
        gtk_widget_get_allocation(child, &allocation);
        if (px >= cx && px < cx + allocation.width && py >= cy && py < cy + allocation.height) {
            hit = child;
            break;
        }
    }

    if (hit && hit != current)
        gtk_flow_box_select_child(box, (GtkFlowBoxChild *) hit);

    g_list_free(children);
    g_list_free(selected);
    return 1; /* G_SOURCE_CONTINUE */
}

GtkWidget *gtk_flow_box_new(void) {
    static GtkWidget *(*real)(void) = NULL;
    if (!real)
        real = dlsym(RTLD_NEXT, "gtk_flow_box_new");

    GtkWidget *box = real();
    g_timeout_add(25, select_child_under_pointer, box);
    return box;
}
