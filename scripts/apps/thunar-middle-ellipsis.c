/* Thunar plugin: names too long for the list view lose their middle, not their
 * end, so the extension stays readable.
 *
 * Thunar's plugin API doesn't reach how names are drawn. The view asks its name
 * renderer to cut the end through the "ellipsize" property, which belongs to
 * GtkCellRendererText, so that class's setter is wrapped here and the request
 * changed. Only Thunar's own renderer type is touched; if a later Thunar has no
 * such type, or asks for something else, nothing happens.
 *
 * Pango pads its "…" until the line fills the column, and keeps a space it cut
 * next to. So the class's render is wrapped too, and draws a name shortened here,
 * with nothing around the "…".
 *
 * Thunar cuts the middle itself from 4.21.4; only the render part matters there.
 *
 * Built by thunar.sh.
 */
#include <gtk/gtk.h>
#include <thunarx/thunarx.h>

G_MODULE_EXPORT void thunar_extension_initialize (ThunarxProviderPlugin *plugin);
G_MODULE_EXPORT void thunar_extension_shutdown (void);
G_MODULE_EXPORT void thunar_extension_list_types (const GType **types, gint *n_types);

static GParamSpec *ellipsize;
static void (*set_property) (GObject *, guint, const GValue *, GParamSpec *);
static void (*render) (GtkCellRenderer *, cairo_t *, GtkWidget *, const GdkRectangle *,
                       const GdkRectangle *, GtkCellRendererState);

static gboolean
is_thunar_renderer (gpointer object)
{
  return g_str_equal (G_OBJECT_TYPE_NAME (object), "ThunarTextRenderer");
}

static void
set_property_middle (GObject *object, guint id, const GValue *value, GParamSpec *pspec)
{
  if (pspec == ellipsize
      && g_value_get_enum (value) == PANGO_ELLIPSIZE_END
      && is_thunar_renderer (object))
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

/* A layout that measures text as the renderer draws it. */
static PangoLayout *
measuring_layout (GtkCellRenderer *cell, GtkWidget *widget, const gchar *text)
{
  PangoLayout          *layout = gtk_widget_create_pango_layout (widget, text);
  PangoFontDescription *font = NULL;
  PangoAttrList        *given = NULL, *attrs;
  gboolean              scale_set;
  gdouble               scale;

  g_object_get (cell, "font-desc", &font, "attributes", &given,
                "scale-set", &scale_set, "scale", &scale, NULL);
  attrs = given != NULL ? pango_attr_list_copy (given) : pango_attr_list_new ();
  if (font != NULL)
    pango_attr_list_insert_before (attrs, pango_attr_font_desc_new (font));
  if (scale_set)
    pango_attr_list_insert (attrs, pango_attr_scale_new (scale));
  pango_layout_set_attributes (layout, attrs);
  pango_layout_set_single_paragraph_mode (layout, TRUE);

  pango_attr_list_unref (attrs);
  g_clear_pointer (&given, pango_attr_list_unref);
  g_clear_pointer (&font, pango_font_description_free);
  return layout;
}

/* The first and last characters of text, keep in all, around a "…". Cuts only
 * where a cursor could stand, so accents and joined emoji stay whole. */
static gchar *
shorten (const gchar *text, const PangoLogAttr *at, gint length, gint keep)
{
  gint         head = (keep + 1) / 2, tail = length - keep / 2;
  const gchar *end, *start;

  while (head > 0 && (!at[head].is_cursor_position || at[head - 1].is_white))
    head--;
  while (tail < length && (!at[tail].is_cursor_position || at[tail].is_white))
    tail++;

  end = g_utf8_offset_to_pointer (text, head);
  start = g_utf8_offset_to_pointer (end, tail - head);
  return g_strdup_printf ("%.*s…%s", (gint) (end - text), text, start);
}

/* The longest shortened text that fits width (in Pango units); NULL when all of
 * it does, or nothing would. */
static gchar *
fit (GtkCellRenderer *cell, GtkWidget *widget, const gchar *text, gint width)
{
  PangoLayout  *layout = measuring_layout (cell, widget, text);
  PangoLogAttr *at = NULL;
  gchar        *best = NULL, *attempt;
  gint          full, n_attrs, length, low, high, keep, got;

  pango_layout_get_size (layout, &full, NULL);
  if (full > width)
    {
      pango_layout_get_log_attrs (layout, &at, &n_attrs);
      length = n_attrs - 1;
      for (low = 1, high = length - 1; low <= high;)
        {
          keep = (low + high) / 2;
          attempt = shorten (text, at, length, keep);
          pango_layout_set_text (layout, attempt, -1);
          pango_layout_get_size (layout, &got, NULL);
          if (got <= width)
            {
              g_free (best);
              best = attempt;
              low = keep + 1;
            }
          else
            {
              g_free (attempt);
              high = keep - 1;
            }
        }
      g_free (at);
    }

  g_object_unref (layout);
  return best;
}

static void
render_middle (GtkCellRenderer *cell, cairo_t *cr, GtkWidget *widget,
               const GdkRectangle *background_area, const GdkRectangle *cell_area,
               GtkCellRendererState flags)
{
  PangoEllipsizeMode mode = PANGO_ELLIPSIZE_NONE;
  gchar             *text = NULL, *shorter = NULL;
  gint               xpad;

  if (is_thunar_renderer (cell))
    g_object_get (cell, "ellipsize", &mode, NULL);
  if (mode == PANGO_ELLIPSIZE_MIDDLE)
    {
      g_object_get (cell, "text", &text, NULL);
      gtk_cell_renderer_get_padding (cell, &xpad, NULL);
      if (text != NULL)
        shorter = fit (cell, widget, text, (cell_area->width - 2 * xpad) * PANGO_SCALE);
    }

  if (shorter != NULL)
    g_object_set (cell, "text", shorter, "ellipsize", PANGO_ELLIPSIZE_NONE, NULL);
  render (cell, cr, widget, background_area, cell_area, flags);
  if (shorter != NULL)
    g_object_set (cell, "text", text, "ellipsize", mode, NULL);

  g_free (shorter);
  g_free (text);
}

/* Runs as the first window is built, before it has a view. */
void
thunar_extension_initialize (ThunarxProviderPlugin *plugin)
{
  GObjectClass         *klass;
  GtkCellRendererClass *cell_class;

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

  cell_class = GTK_CELL_RENDERER_CLASS (klass);
  render = cell_class->render;
  cell_class->render = render_middle;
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
