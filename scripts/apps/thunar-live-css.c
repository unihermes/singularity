/* Thunar plugin: open windows follow the look. GTK reads the user's style sheet
 * only as an app starts, so this loads the one the shell writes (AppearanceSync's
 * gtk3.css) over it, again each time it changes.
 *
 * Built by thunar.sh.
 */
#include <gtk/gtk.h>
#include <thunarx/thunarx.h>

G_MODULE_EXPORT void thunar_extension_initialize (ThunarxProviderPlugin *plugin);
G_MODULE_EXPORT void thunar_extension_shutdown (void);
G_MODULE_EXPORT void thunar_extension_list_types (const GType **types, gint *n_types);

static GtkCssProvider *provider;
static GFileMonitor   *monitor;
static guint           pending;

static gboolean
load (gpointer file)
{
  gchar *css = NULL;

  pending = 0;
  if (g_file_load_contents (file, NULL, &css, NULL, NULL, NULL))
    gtk_css_provider_load_from_data (provider, css, -1, NULL);
  g_free (css);
  return G_SOURCE_REMOVE;
}

/* One write is several events. */
static void
changed (GFileMonitor *self, GFile *file, GFile *other, GFileMonitorEvent event, gpointer sheet)
{
  if (pending != 0)
    g_source_remove (pending);
  pending = g_timeout_add (50, load, sheet);
}

void
thunar_extension_initialize (ThunarxProviderPlugin *plugin)
{
  GdkScreen *screen = gdk_screen_get_default ();
  gchar     *path;
  GFile     *sheet;

  /* the watch outlives any window */
  thunarx_provider_plugin_set_resident (plugin, TRUE);

  if (provider != NULL || screen == NULL)
    return;

  path = g_build_filename (g_get_home_dir (), ".local/state/singularity/gtk3.css", NULL);
  sheet = g_file_new_for_path (path);   /* kept for the watch */
  g_free (path);

  provider = gtk_css_provider_new ();
  gtk_style_context_add_provider_for_screen (screen, GTK_STYLE_PROVIDER (provider),
                                             GTK_STYLE_PROVIDER_PRIORITY_USER + 1);
  monitor = g_file_monitor_file (sheet, G_FILE_MONITOR_NONE, NULL, NULL);
  if (monitor != NULL)
    g_signal_connect (monitor, "changed", G_CALLBACK (changed), sheet);
}

void
thunar_extension_shutdown (void)
{
}

/* It provides no menus, pages or renamers. */
void
thunar_extension_list_types (const GType **types, gint *n_types)
{
  *types = NULL;
  *n_types = 0;
}
