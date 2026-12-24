/* Thunar plugin: names too long for the list view lose their middle, not their
 * end, so the extension stays readable.
 *
 * Thunar's plugin API doesn't reach how names are drawn. The view asks its name
 * renderer to cut the end through the "ellipsize" property, which belongs to
 * GtkCellRendererText, so that class's setter is wrapped here and the request
 * changed. Only Thunar's own renderer type is touched; if a later Thunar has no
 * such type, or asks for something else, nothing happens.
 *
 * Built by thunar.sh, for Thunar before 4.21.4.
 */
#include <gtk/gtk.h>
#include <thunarx/thunarx.h>

G_MODULE_EXPORT void thunar_extension_initialize (ThunarxProviderPlugin *plugin);
G_MODULE_EXPORT void thunar_extension_shutdown (void);
G_MODULE_EXPORT void thunar_extension_list_types (const GType **types, gint *n_types);

static GParamSpec *ellipsize;
static void (*set_property) (GObject *, guint, const GValue *, GParamSpec *);

static void
set_property_middle (GObject *object, guint id, const GValue *value, GParamSpec *pspec)
{
  if (pspec == ellipsize
      && g_value_get_enum (value) == PANGO_ELLIPSIZE_END
      && g_str_equal (G_OBJECT_TYPE_NAME (object), "ThunarTextRenderer"))
    {
      GValue middle = G_VALUE_INIT;

      g_value_init (&middle, PANGO_TYPE_ELLIPSIZE_MODE);
      g_value_set_enum (&middle, PANGO_ELLIPSIZE_MIDDLE);
      set_property (object, id, &middle, pspec);
      g_value_unset (&middle);
      return;
    }

  set_property (object, id, value, pspec);
}

/* Runs as the first window is built, before it has a view. */
void
thunar_extension_initialize (ThunarxProviderPlugin *plugin)
{
  GObjectClass *klass;

  /* GTK keeps a pointer into this library from here on */
  thunarx_provider_plugin_set_resident (plugin, TRUE);

  if (set_property != NULL)
    return;

  klass = g_type_class_ref (GTK_TYPE_CELL_RENDERER_TEXT);   /* kept: the class must stay loaded */
  ellipsize = g_object_class_find_property (klass, "ellipsize");
  if (ellipsize == NULL)
    return;

  set_property = klass->set_property;
  klass->set_property = set_property_middle;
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
