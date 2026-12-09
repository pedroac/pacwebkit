/* PAC_JS=0 turns JavaScript off. Loads a URL headlessly and saves what was rendered. */
#include <png.h>
#include <stdlib.h>
#include <wpe/webkit.h>
#include <wpe/headless/wpe-headless.h>

static GMainLoop *loop;
static const char *output;
static int status = 1;

static void snapshot_ready(GObject *object, GAsyncResult *result, gpointer data)
{
    GError *error = NULL;
    WebKitImage *image = webkit_web_view_get_snapshot_finish(WEBKIT_WEB_VIEW(object), result, &error);
    if (!image) {
        g_printerr("snapshot failed: %s\n", error->message);
    } else {
        GBytes *bytes = webkit_image_as_bytes(image);
        png_image png = { .version = PNG_IMAGE_VERSION, .format = PNG_FORMAT_BGRA,
            .width = webkit_image_get_width(image), .height = webkit_image_get_height(image) };
        if (png_image_write_to_file(&png, output, 0, g_bytes_get_data(bytes, NULL),
                webkit_image_get_stride(image), NULL)) {
            g_print("rendered %ux%u\n", png.width, png.height);
            status = 0;
        }
    }
    g_main_loop_quit(loop);
}

static gboolean take_snapshot(gpointer view)
{
    webkit_web_view_get_snapshot(view, WEBKIT_SNAPSHOT_REGION_VISIBLE,
        WEBKIT_SNAPSHOT_OPTIONS_NONE, NULL, snapshot_ready, NULL);
    return G_SOURCE_REMOVE;
}

static void load_changed(WebKitWebView *view, WebKitLoadEvent event, gpointer data)
{
    const char *wait = g_getenv("PAC_WAIT"); /* seconds to wait after loading */
    if (event == WEBKIT_LOAD_FINISHED)
        g_timeout_add_seconds(wait ? atoi(wait) : 0, take_snapshot, view);
}

static gboolean timed_out(gpointer data)
{
    g_printerr("timed out\n");
    g_main_loop_quit(loop);
    return G_SOURCE_REMOVE;
}

int main(int argc, char **argv)
{
    if (argc != 3) {
        g_printerr("usage: %s URL OUTPUT.png\n", argv[0]);
        return 2;
    }
    output = argv[2];
    loop = g_main_loop_new(NULL, FALSE);
    WebKitSettings *settings = webkit_settings_new_with_settings("enable-javascript", g_strcmp0(g_getenv("PAC_JS"), "0") != 0, NULL);
    WebKitWebView *view = g_object_new(WEBKIT_TYPE_WEB_VIEW,
        "display", wpe_display_headless_new(), "settings", settings, NULL);
    g_signal_connect(view, "load-changed", G_CALLBACK(load_changed), NULL);
    webkit_web_view_load_uri(view, argv[1]);
    g_timeout_add_seconds(30, timed_out, NULL);
    g_main_loop_run(loop);
    return status;
}
