#!/usr/bin/env python3
# Installs icon sets in ~/.local/share/icons and fills their gaps: every app
# here that a set has no icon for gets a tile in that set's own style.
#
#   icon-sets.py install [SET ...]   download and install (default: all of them)
#   icon-sets.py tiles [--redo]      add tiles to the installed sets for apps added since
#                                    (game-tiles.sh runs this); --redo draws them all again
#   icon-sets.py remove SET ...      delete an installed set
#
# A tile is, in order: another name the set has the icon under (ALIASES), a glyph
# from tools/icon-glyphs (GLYPHS), else the app's own icon, cut to the tile's shape
# if it fills its square and placed on a plain tile if not. Steam games use their
# Rounded tile (tools/game-tile.py). Most glyphs are from Simple Icons (CC0).
#
# Needs git, ImageMagick and rsvg-convert.

import argparse
import base64
import colorsys
import glob
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HOME = Path.home()
ICONS = HOME / ".local/share/icons"
HERE = Path(__file__).resolve().parent
ROUNDED = HERE.parent / "dotfiles/singularity/.local/share/icons/Rounded/apps/256"
# in an installed set: the names of the tiles made here
MANIFEST = ".singularity-tiles"

# url, commit, the apps folder and the tile: its shape, box (of 64) and corner radius
SETS = {
    "Reversal": dict(url="https://github.com/yeyushengfan258/Reversal-icon-theme",
                     commit="2c8122287e3bad5a6bf860ddd8c7e3b78cf4d451",
                     apps="apps/scalable", box=(4, 56), radius=13),
    "Papirus": dict(url="https://github.com/PapirusDevelopmentTeam/papirus-icon-theme",
                    commit="e37bfc3183379430e26bf46769c7e8cd715a8c10",
                    apps="64x64/apps", box=(4, 56), radius=28),
    "Zafiro": dict(url="https://github.com/zayronxio/Zafiro-icons",
                   commit="5c7f38ca3b01194104481ffb803111e31851cf5d",
                   apps="apps/scalable", box=(1.8, 60.4), radius=30.2),
    "Delta": dict(url="https://github.com/Delta-Icons/linux",
                  commit="af8b5bbdcf8b2c4abe0c912433dd5a1821c9765f",
                  apps="scalable/apps", box=(2.7, 58.6), radius=29.3),
}

ALIASES = {
    "org.xfce.thunar": ["thunar", "Thunar", "system-file-manager"],
    "org.pwmt.zathura": ["zathura"],
    "org.pulseaudio.pavucontrol": ["pavucontrol", "multimedia-volume-control"],
    "xarchiver": ["file-roller", "ark"],
    "nvim": ["neovim"],
    "org.xfce.volman": ["drive-removable-media"],
    "com.anthropic.Claude": ["claude-desktop"],
    "helium": ["helium-browser"],
}

GLYPHS = {
    "claude-desktop": ("claude", "#d97757"),
    "equicord": ("discord", "#5865f2"),
    "modrinth-app": ("modrinth", "#1bb35c"),
    "scrcpy": ("android", "#2fa866"),
    "vkcube": ("cube", "#a4242e"),
    "vkcubepp": ("cube", "#7d2a52"),
    "helium-browser": ("helium", "#3450d0"),
    "java25-openjdk": ("java", "#d9622b"),
    "nwg-look": ("brush", "#1f8fb8"),
    "preferences-desktop-theme": ("palette", "#8a56c2"),
    "localsend": ("localsend", "#0f8a80"),
    "proton-pass": ("pass", "#6d4aff"),
    "zed": ("zed", "#3a3d45"),
    "zen-browser": ("zen", "#45413d"),
    "com.mitchellh.ghostty": ("ghostty", "#2f4bb8"),
    "floorp": ("floorp", "#4a1fd6"),
    "betterbird": ("betterbird", "#e8561f"),
    "com.rtosta.zapzap": ("chat-z", "#28a745"),
    "hwloc": ("chip", "#2e8f57"),
    "ipython": ("ipython", "#3a74a8"),
    "org.pwmt.zathura": ("hash", "#454a52"),
    "org.xfce.about": ("xfce", "#1b9ed8"),
    "org.xfce.thunar": ("folder", "#2b8fd0"),
    "org.xfce.volman": ("usb", "#5b6b7d"),
    "nvim": ("neovim", "#4f9a3c"),
    "xarchiver": ("archive", "#c98a2e"),
    "org.pulseaudio.pavucontrol": ("sliders", "#c2477f"),
    "r": ("r", "#276dc3"),
    "satty": ("satty", "#1fa98f"),
    "org.quickshell": ("quickshell", "#359757"),
    "qemu": ("qemu", "#f07018"),
    "pinentry": ("lock", "#c79a1e"),
    "multimedia-photo-viewer": ("image", "#b5509c"),
}

# the tile behind an app's own art, where the art doesn't fill it, and behind
# a one-colour logo, drawn in white
ART = {"yazi": "#f08c3a"}
LOGOS = {"ai.storyteller.artcraft-launcher": "#3f6fe8", "lbszui": "#5a4f9c"}


def run(*cmd, **kw):
    return subprocess.run([str(c) for c in cmd], check=True, capture_output=True, **kw).stdout


# --- colours --------------------------------------------------------------

def shade(color, light=0.0, sat=1.0, at=None):
    r, g, b = (int(color[i:i + 2], 16) / 255 for i in (1, 3, 5))
    h, l, s = colorsys.rgb_to_hls(r, g, b)
    l = min(1, max(0, (l if at is None else at) + light))
    return "#" + "".join(f"{round(v * 255):02x}" for v in colorsys.hls_to_rgb(h, l, min(1, s * sat)))


def muted(name, color):
    # the set's own palette: Zafiro is greyed, Delta pastel
    r, g, b = (int(color[i:i + 2], 16) for i in (1, 3, 5))
    grey = max(r, g, b) - min(r, g, b) < 24
    if name == "Zafiro":
        return "#5f6873" if grey else shade(color, sat=.5, at=.5)
    if name == "Delta":
        return "#56595b" if grey else shade(color, sat=.62, at=.68)
    return color


# --- tiles ----------------------------------------------------------------

def svg(body, defs=""):
    return ('<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
            f'width="64" height="64" viewBox="0 0 64 64">{defs and f"<defs>{defs}</defs>"}{body}</svg>\n')


def plate(name, color):
    """The empty tile: its SVG body, its defs and its colour."""
    (at, size), r = SETS[name]["box"], SETS[name]["radius"]
    color = muted(name, color)

    def rect(fill, dy=0, extra=""):
        return f'<rect x="{at}" y="{at + dy}" width="{size}" height="{size}" rx="{r}" fill="{fill}"{extra}/>'
    if name == "Reversal":
        defs = ('<linearGradient id="g" x1="0" x2="0" y1="4" y2="60" gradientUnits="userSpaceOnUse">'
                f'<stop offset="0" stop-color="{shade(color, .07)}"/>'
                f'<stop offset="1" stop-color="{shade(color, -.07)}"/></linearGradient>')
        return rect("url(#g)"), defs, color
    if name == "Papirus":
        rim = '<path fill="#fff" opacity=".1" d="M32 4A28 28 0 0 0 4 32v.5a28 28 0 0 1 56 0V32A28 28 0 0 0 32 4z"/>'
        return rect("#000", 1, ' opacity=".2"') + rect(color) + rim, "", color
    return rect(color), "", color


def glyph_tile(name, glyph, color):
    body, defs, color = plate(name, color)
    source = (HERE / "icon-glyphs" / f"{glyph}.svg").read_text()
    inner = re.search(r"<svg[^>]*>(.*)</svg>", source, re.S).group(1)
    # Reversal's square has more room than a circle
    size = 34 if name == "Reversal" else 32
    place = f'translate({32 - size / 2} {{y}}) scale({size / 24:.4f})'

    def draw(paint, cut, dy=0, extra=""):
        art = inner.replace("#000", cut).replace("#fff", paint)
        return f'<g transform="{place.format(y=32 - size / 2 + dy)}" fill="{paint}"{extra}>{art}</g>'
    if name == "Papirus":
        body += draw("#000", "none", 1, ' opacity=".2"')
    return svg(body + draw("#fff", color), defs)


def picture(path, size):
    """An icon file as a PNG with its empty margin trimmed, `size` pixels at most."""
    out = tempfile.NamedTemporaryFile(suffix=".png", delete=False).name
    src = path
    if str(path).endswith((".svg", ".svgz")):
        run("rsvg-convert", "-w", 512, "-h", 512, "--keep-aspect-ratio", path, "-o", out)
        src = out
    run("magick", src, "-background", "none", "-trim", "+repage", "-resize", f"{size}x{size}",
        "-gravity", "center", "-extent", f"{size}x{size}", f"PNG32:{out}")
    return out


def embed(png, at, size):
    data = base64.b64encode(Path(png).read_bytes()).decode()
    return f'<image x="{at}" y="{at}" width="{size}" height="{size}" xlink:href="data:image/png;base64,{data}"/>'


def tone(name):
    return {"Zafiro": ["-modulate", "100,65"], "Delta": ["-modulate", "108,60"]}.get(name, [])


def art_tile(name, path, color):
    """The app's own picture, cut to the tile's shape."""
    (at, size), r = SETS[name]["box"], SETS[name]["radius"]
    px, pr = 256, r / size * 256
    png = picture(path, px)
    mask = png + ".mask.png"
    run("magick", "-size", f"{px}x{px}", "xc:none", "-fill", "white", "-draw",
        f"roundrectangle 0,0 {px - 1},{px - 1} {pr},{pr}", f"PNG32:{mask}")
    run("magick", png, *tone(name), mask, "-compose", "DstIn", "-composite", f"PNG32:{png}")
    if color:
        body, defs, _ = plate(name, color)
    else:
        body, defs = "", ""
    out = svg(body + embed(png, at, size), defs)
    os.unlink(png)
    os.unlink(mask)
    return out


def logo_tile(name, path, color=None):
    """The app's own logo on a plain tile: white on `color`, else as it is."""
    png = picture(path, 256)
    if color:
        run("magick", png, "-fill", "white", "-colorize", "100", f"PNG32:{png}")
    else:
        level = float(run("magick", png, "-background", "none", "-alpha", "on", "-colorspace", "Gray",
                          "-format", "%[fx:mean.r]", "info:") or 0)
        solid = float(run("magick", png, "-alpha", "extract", "-format", "%[fx:mean]", "info:") or 1)
        color = "#3a3d45" if level / max(solid, .01) > .55 else "#e6e9ec"
        run("magick", png, *tone(name), f"PNG32:{png}")
        if color == "#e6e9ec":
            # a light tile stays light in every set
            body, defs, _ = plate(name, color)
            body = body.replace(muted(name, color), color)
            out = svg(body + embed(png, 14, 36), defs)
            os.unlink(png)
            return out
    body, defs, _ = plate(name, color)
    out = svg(body + embed(png, 15, 34), defs)
    os.unlink(png)
    return out


def fills_square(path):
    png = picture(path, 64)
    solid = float(run("magick", png, "-alpha", "extract", "-format", "%[fx:mean]", "info:"))
    os.unlink(png)
    return solid > .88


# --- what's installed -----------------------------------------------------

def own_icon(name):
    """The app's own icon file: its SVG, else its largest PNG."""
    found = []
    for root in (ICONS / "hicolor", Path("/usr/share/icons/hicolor")):
        for ext in ("svg", "png"):
            found += glob.glob(f"{root}/*/apps/{glob.escape(name)}.{ext}")
    found += [str(p) for e in ("svg", "png") if (p := Path(f"/usr/share/pixmaps/{name}.{e}")).exists()]

    def rank(p):
        size = re.search(r"/(\d+)x\d+/", p)
        return (int(size.group(1)) if size else 0, os.path.getsize(p))
    pngs = [p for p in found if p.endswith(".png")]
    if pngs and max(map(rank, pngs))[0] >= 128:
        return max(pngs, key=rank)
    svgs = [p for p in found if p.endswith(".svg")]
    return svgs[0] if svgs else max(pngs, key=rank, default=None)


def wanted():
    """The icon names of the apps here, and those with a glyph."""
    names = set(GLYPHS) | set(LOGOS) | set(ART) | set(ALIASES)
    for root in ("/usr/share/applications", HOME / ".local/share/applications",
                 "/var/lib/flatpak/exports/share/applications"):
        for entry in glob.glob(f"{root}/*.desktop"):
            text = open(entry, errors="replace").read().split("\n[Desktop Action")[0]
            icon = re.search(r"^Icon=(.+)$", text, re.M)
            if icon and not re.search(r"^(NoDisplay|Hidden)=true", text, re.M | re.I):
                names.add(icon.group(1).strip())
    # an alias can point at a tile, so those come last
    return sorted((n for n in names if "/" not in n), key=lambda n: (n in ALIASES, n))


def names_in(theme):
    # a dead link or an icon only drawn small, for panels, isn't one an app can use
    small = re.compile(r"/(8|16|18|22|24)(x\d+)?(-[^/]*)?(@2x)?(/|$)|/symbolic|/panel")
    return {f.rsplit(".", 1)[0] for d, _, files in os.walk(theme, followlinks=True)
            if not small.search(d[len(str(theme)):])
            for f in files if f.endswith((".svg", ".png")) and os.path.exists(os.path.join(d, f))}


def fill(name, theme, redo=True):
    """Make the set's missing icons, and with `redo` its earlier tiles again."""
    apps, manifest = theme / SETS[name]["apps"], theme / MANIFEST
    before = manifest.read_text().split() if manifest.exists() else []
    if redo:
        for old in before:
            (apps / old).unlink(missing_ok=True)
        before = []
    have, made = names_in(theme), []

    def save(icon, text):
        (apps / f"{icon}.svg").write_text(text)
        made.append(f"{icon}.svg")
    for icon in wanted():
        if icon in have:
            continue
        alias = next((a for a in ALIASES.get(icon, []) if (apps / f"{a}.svg").exists()), None)
        own = own_icon(icon)
        try:
            if alias:
                (apps / f"{icon}.svg").symlink_to(f"{alias}.svg")
                made.append(f"{icon}.svg")
            elif icon in GLYPHS:
                save(icon, glyph_tile(name, *GLYPHS[icon]))
            elif own and icon in LOGOS:
                save(icon, logo_tile(name, own, LOGOS[icon]))
            elif own and (icon in ART or fills_square(own)):
                save(icon, art_tile(name, own, ART.get(icon)))
            elif own:
                save(icon, logo_tile(name, own))
        except (subprocess.CalledProcessError, OSError) as e:
            print(f"{name}: no tile for {icon}: {e}", file=sys.stderr)
    for tile in sorted(ROUNDED.glob("*.png")):
        if tile.stem in have or f"{tile.stem}.svg" in made:
            continue
        # the tile's 224px face, inside its 256 with the shadow
        face = tempfile.NamedTemporaryFile(suffix=".png", delete=False).name
        run("magick", tile, "-crop", "224x224+16+16", "+repage", f"PNG32:{face}")
        save(tile.stem, art_tile(name, face, None))
        os.unlink(face)
    if not made and manifest.exists():
        return made
    manifest.write_text("\n".join(before + made) + "\n")
    os.utime(theme)
    if shutil.which("gtk-update-icon-cache"):
        subprocess.run(["gtk-update-icon-cache", "-qtf", theme], capture_output=True)
    return made


# --- the sets -------------------------------------------------------------

def overlay(src, dest):
    """Copy a tree over another, keeping links; a linked folder is left alone."""
    for entry in sorted(src.iterdir()):
        to = dest / entry.name
        if entry.is_dir() and not entry.is_symlink():
            to.mkdir(exist_ok=True)
            overlay(entry, to)
        elif entry.is_symlink() and to.is_dir() and not to.is_symlink():
            continue
        else:
            if to.is_symlink() or to.exists():
                to.unlink()
            shutil.copy2(entry, to, follow_symlinks=False)


def lay_out(name, src, to):
    """The set's dark variant, as one folder."""
    def tree(path):
        shutil.copytree(path, to, symlinks=True)
    if name == "Reversal":
        tree(src / "src")
        overlay(src / "links", to)
        places = to / "places/scalable"
        for trash in ("user-trash", "user-trash-full"):
            if (places / f"{trash}-dark.svg").exists():
                (places / f"{trash}-dark.svg").replace(places / f"{trash}.svg")
        for sub in ("actions", "devices", "places", "apps", "categories", "emblems", "mimes", "status"):
            for size in ("16", "22", "24", "32", "symbolic"):
                if (sub, size) in (("status", "16"), ("status", "22"), ("status", "24"), ("status", "32")):
                    continue
                for f in (to / sub / size).glob("*.svg"):
                    if not f.is_symlink() and "#363636" in (text := f.read_text(errors="surrogateescape")):
                        f.write_text(text.replace("#363636", "#dedede"), errors="surrogateescape")
        for d in [d for d in to.iterdir() if d.is_dir()]:
            (to / f"{d.name}@2x").symlink_to(d.name)
        shutil.copy2(src / "COPYING", to)
    elif name == "Papirus":
        tree(src / "Papirus")
        overlay(src / "Papirus-Dark", to)
        shutil.copy2(src / "LICENSE", to)
    elif name == "Zafiro":
        tree(src / "Dark")
        shutil.rmtree(to / "previews", ignore_errors=True)
        shutil.copy2(src / "LICENSE.md", to)
    elif name == "Delta":
        tree(src / "Delta")
    index = to / "index.theme"
    index.write_text(re.sub(r"^Name=.*$", f"Name={name}", index.read_text(), count=1, flags=re.M))


def install(name):
    dest = ICONS / name
    if dest.exists() and not (dest / MANIFEST).exists():
        sys.exit(f"{dest} wasn't installed by this script; move it away first")
    ICONS.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="icon-set-") as tmp, \
            tempfile.TemporaryDirectory(prefix=".icon-set-", dir=ICONS) as stage:
        print(f"{name}: downloading")
        run("git", "init", "-q", tmp)
        run("git", "-C", tmp, "fetch", "-q", "--depth", 1, SETS[name]["url"], SETS[name]["commit"])
        run("git", "-C", tmp, "checkout", "-q", "FETCH_HEAD")
        new = Path(stage) / name
        lay_out(name, Path(tmp), new)
        made = fill(name, new)
        if dest.exists():
            shutil.rmtree(dest)
        new.rename(dest)
    print(f"{name}: installed, with {len(made)} tiles for what it lacks")


def main():
    ap = argparse.ArgumentParser(description="Icon sets with tiles for the apps they lack.")
    ap.add_argument("action", choices=["install", "tiles", "remove"])
    ap.add_argument("sets", nargs="*", metavar="SET", help=", ".join(SETS))
    ap.add_argument("--redo", action="store_true", help="tiles: draw the existing ones again too")
    args = ap.parse_args()
    if unknown := set(args.sets) - set(SETS):
        ap.error(f"unknown set: {', '.join(sorted(unknown))}")
    if args.action == "remove" and not args.sets:
        ap.error("name the sets to remove")
    for name in args.sets or SETS:
        theme = ICONS / name
        if args.action == "install":
            install(name)
        elif not (theme / MANIFEST).exists():
            continue
        elif args.action == "tiles":
            print(f"{name}: {len(fill(name, theme, args.redo))} tiles made")
        else:
            shutil.rmtree(theme)
            print(f"{name}: removed")


if __name__ == "__main__":
    main()
