/* Thunar plugin: icons keep their colours in the icon and compact views, where
 * Thunar tints a selected file's with the selection colour. The ground behind it
 * already shows it's selected, as in the list view.
 *
 * Thunar's icon renderer does it when its "follow-state" property is set, and
 * the views don't give their renderers out, so the class's render is wrapped to
 * turn it off. If a later Thunar has no such renderer or property, nothing
 * happens.
 *
 * Built by thunar.sh.
 */
#include <gtk/gtk.h>
#include <thunarx/thunarx.h>

G_MODULE_EXPORT void thunar_extension_initialize (ThunarxProviderPlugin *plugin);
G_MODULE_EXPORT void thunar_extension_shutdown (void);
G_MODULE_EXPORT void thunar_extension_list_types (const GType **types, gint *n_types);

static gulong hook;
static void (*render) (GtkCellRenderer *, cairo_t *, GtkWidget *, const GdkRectangle *,
                       const GdkRectangle *, GtkCellRendererState);

static void
render_plain (GtkCellRenderer *cell, cairo_t *cr, GtkWidget *widget,
              const GdkRectangle *background_area, const GdkRectangle *cell_area,
              GtkCellRendererState flags)
{
  gboolean follow;

  g_object_get (cell, "follow-state", &follow, NULL);
  if (follow)
    g_object_set (cell, "follow-state", FALSE, NULL);
  render (cell, cr, widget, background_area, cell_area, flags);
}

/* The renderer's class exists once a view does: the first icon or compact view
 * to be realized is the time to wrap it. */
static gboolean
realized (GSignalInvocationHint *hint, guint n_values, const GValue *values, gpointer unused)
{
  GType         type;
  GObjectClass *klass;

  if (!g_str_equal (G_OBJECT_TYPE_NAME (g_value_get_object (&values[0])), "ExoIconView"))
    return TRUE;   /* stay hooked */

  type = g_type_from_name ("ThunarIconRenderer");
  if (type != 0 && g_type_is_a (type, GTK_TYPE_CELL_RENDERER))
    {
      klass = g_type_class_ref (type);   /* kept: the class must stay loaded */
      if (g_object_class_find_property (klass, "follow-state") != NULL)
        {
          render = GTK_CELL_RENDERER_CLASS (klass)->render;
          GTK_CELL_RENDERER_CLASS (klass)->render = render_plain;
        }
    }
  return FALSE;
}

/* Runs as the first window is built, before it has a view. */
void
thunar_extension_initialize (ThunarxProviderPlugin *plugin)
{
  /* GTK keeps a pointer into this library from here on */
  thunarx_provider_plugin_set_resident (plugin, TRUE);

  if (hook != 0)
    return;
  g_type_class_ref (GTK_TYPE_WIDGET);   /* its signals exist only once it's loaded */
  hook = g_signal_add_emission_hook (g_signal_lookup ("realize", GTK_TYPE_WIDGET), 0, realized, NULL, NULL);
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
