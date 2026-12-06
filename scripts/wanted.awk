# Singularity - a package list less what install.sh's choices leave out:
# packages tagged `#+` only when the choices file (-v choices=PATH) has
# +NAME, the rest unless it has -NAME. Comments and blank lines dropped.
BEGIN { if (choices != "") while ((getline line < choices) > 0) chosen[line] = 1 }
{
  optin = index($0, "#+") > 0
  sub(/#.*/, "")
  gsub(/^[ \t]+|[ \t]+$/, "")
}
$0 == "" { next }
optin ? ("+" $0) in chosen : !(("-" $0) in chosen)
