/* Opens a page headlessly with pacweb's memory settings and prints each title it
 * takes, until the title is "done". PAC_LIMIT is the web process limit in MB. */
#include <stdio.h>
#include <stdlib.h>
#include <wpe/webkit.h>
#include <wpe/headless/wpe-headless.h>

static GMainLoop *loop;

static void title_changed(WebKitWebView *view)
{
    const char *title = webkit_web_view_get_title(view);
    if (!title || !*title)
        return;
    puts(title);
    fflush(stdout);
    if (g_str_equal(title, "done"))
        g_main_loop_quit(loop);
}

static gboolean timed_out(gpointer data)
{
    g_main_loop_quit(loop);
    return G_SOURCE_REMOVE;
}

int main(int argc, char **argv)
{
    if (argc != 2) {
        g_printerr("usage: %s URL\n", argv[0]);
        return 2;
    }
    const char *limit = g_getenv("PAC_LIMIT");
    WebKitMemoryPressureSettings *pressure = webkit_memory_pressure_settings_new();
    webkit_memory_pressure_settings_set_memory_limit(pressure, limit ? atoi(limit) : 2048);
    WebKitWebContext *context = g_object_new(WEBKIT_TYPE_WEB_CONTEXT, "memory-pressure-settings", pressure, NULL);
    webkit_web_context_set_cache_model(context, WEBKIT_CACHE_MODEL_DOCUMENT_BROWSER);
    WebKitWebView *view = g_object_new(WEBKIT_TYPE_WEB_VIEW,
        "display", wpe_display_headless_new(), "web-context", context, NULL);
    g_signal_connect(view, "notify::title", G_CALLBACK(title_changed), NULL);
    loop = g_main_loop_new(NULL, FALSE);
    webkit_web_view_load_uri(view, argv[1]);
    g_timeout_add_seconds(300, timed_out, NULL);
    g_main_loop_run(loop);
    return 0;
}
