/* Thunar plugin: a checkbox before each name in the list view, which adds its row
 * to the selection or takes it out, leaving the rest selected.
 *
 * Thunar's plugin API doesn't reach its views, so each list is caught as GTK
 * realizes it and given a column of its own. Only a GtkTreeView inside a
 * ThunarDetailsView is touched; if a later Thunar has none, nothing happens.
 *
 * Built by thunar.sh.
 */
#include <gtk/gtk.h>
#include <thunarx/thunarx.h>

G_MODULE_EXPORT void thunar_extension_initialize (ThunarxProviderPlugin *plugin);
G_MODULE_EXPORT void thunar_extension_shutdown (void);
G_MODULE_EXPORT void thunar_extension_list_types (const GType **types, gint *n_types);

#define COLUMN "singularity-checkboxes"   /* the list's checkbox column */
#define PRESSED "singularity-checkbox-pressed"   /* set while a checkbox is held down */

static gulong hook;

/* An open folder with nothing in it holds a row with no file. */
static gboolean
has_file (GtkTreeModel *model, GtkTreeIter *iter)
{
  gint i;

  for (i = 0; i < gtk_tree_model_get_n_columns (model); i++)
    if (g_strcmp0 (g_type_name (gtk_tree_model_get_column_type (model, i)), "ThunarFile") == 0)
      {
        GObject *file = NULL;

        gtk_tree_model_get (model, iter, i, &file, -1);
        if (file == NULL)
          return FALSE;
        g_object_unref (file);
        return TRUE;
      }
  return TRUE;
}

static void
draw_state (GtkTreeViewColumn *column, GtkCellRenderer *cell, GtkTreeModel *model,
            GtkTreeIter *iter, gpointer list)
{
  g_object_set (cell,
                "visible", has_file (model, iter),
                "active", gtk_tree_selection_iter_is_selected (gtk_tree_view_get_selection (list), iter),
                NULL);
}

/* GTK emits "event" before the button signals, where Thunar and GTK would
 * select the row alone or start a drag; its release would select it alone too.
 * Ctrl and Shift clicks stay theirs. */
static gboolean
list_event (GtkWidget *list, GdkEvent *event, gpointer unused)
{
  GtkTreeView       *view = GTK_TREE_VIEW (list);
  GtkTreeViewColumn *column = NULL;
  GtkTreeSelection  *selection;
  GtkTreePath       *path = NULL;
  gboolean           ours;

  if (event->type == GDK_BUTTON_RELEASE && event->button.button == GDK_BUTTON_PRIMARY)
    return g_object_steal_data (G_OBJECT (list), PRESSED) != NULL;

  if ((event->type != GDK_BUTTON_PRESS && event->type != GDK_2BUTTON_PRESS && event->type != GDK_3BUTTON_PRESS)
      || event->button.button != GDK_BUTTON_PRIMARY
      || (event->button.state & (GDK_CONTROL_MASK | GDK_SHIFT_MASK)) != 0
      || event->button.window != gtk_tree_view_get_bin_window (view)
      || !gtk_tree_view_get_path_at_pos (view, (gint) event->button.x, (gint) event->button.y,
                                         &path, &column, NULL, NULL))
    return FALSE;

  ours = column == g_object_get_data (G_OBJECT (list), COLUMN);
  if (ours)
    g_object_set_data (G_OBJECT (list), PRESSED, column);
  /* a fast second click is a press of its own too, before the double one */
  if (ours && event->type == GDK_BUTTON_PRESS)
    {
      selection = gtk_tree_view_get_selection (view);
      gtk_widget_grab_focus (list);
      if (gtk_tree_selection_path_is_selected (selection, path))
        gtk_tree_selection_unselect_path (selection, path);
      else
        gtk_tree_selection_select_path (selection, path);
    }
  gtk_tree_path_free (path);
  return ours;
}

/* Thunar puts its own columns in order from the first place on. */
static void
keep_first (GtkTreeView *view, gpointer unused)
{
  GtkTreeViewColumn *column = g_object_get_data (G_OBJECT (view), COLUMN);

  if (column != NULL && gtk_tree_view_get_column (view, 0) != column)
    gtk_tree_view_move_column_after (view, column, NULL);
}

static void
add_checkboxes (GtkTreeView *view)
{
  GtkTreeViewColumn *column = gtk_tree_view_column_new ();
  GtkTreeViewColumn *expander = gtk_tree_view_get_expander_column (view);
  GtkCellRenderer   *cell = gtk_cell_renderer_toggle_new ();

  g_object_set (cell, "xpad", 6, NULL);
  gtk_tree_view_column_pack_start (column, cell, TRUE);
  gtk_tree_view_column_set_cell_data_func (column, cell, draw_state, view, NULL);
  gtk_tree_view_column_set_sizing (column, GTK_TREE_VIEW_COLUMN_FIXED);
  gtk_tree_view_column_set_fixed_width (column, 30);

  g_object_set_data (G_OBJECT (view), COLUMN, column);
  gtk_tree_view_insert_column (view, column, 0);
  /* left unset, it's the first column: the arrows stay beside the names */
  if (expander != NULL)
    gtk_tree_view_set_expander_column (view, expander);

  g_signal_connect (view, "event", G_CALLBACK (list_event), NULL);
  g_signal_connect (view, "columns-changed", G_CALLBACK (keep_first), NULL);
}

static gboolean
realized (GSignalInvocationHint *hint, guint n_values, const GValue *values, gpointer unused)
{
  GtkWidget *widget = g_value_get_object (&values[0]), *parent;

  if (GTK_IS_TREE_VIEW (widget) && g_object_get_data (G_OBJECT (widget), COLUMN) == NULL)
    for (parent = gtk_widget_get_parent (widget); parent != NULL; parent = gtk_widget_get_parent (parent))
      if (g_str_equal (G_OBJECT_TYPE_NAME (parent), "ThunarDetailsView"))
        {
          add_checkboxes (GTK_TREE_VIEW (widget));
          break;
        }
  return TRUE;   /* stay hooked */
}

/* Runs as the first window is built, before it has a view. */
void
thunar_extension_initialize (ThunarxProviderPlugin *plugin)
{
  /* GTK keeps pointers into this library from here on */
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
