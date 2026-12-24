#!/usr/bin/env python3
# A Steam game's tile for the tessera icon theme: the game's logo on a plain
# rounded-square tile (the theme's 224px squircle inside 256, with its drop
# shadow), saved as tessera/apps/256/steam_icon_APPID.png.
#
#   game-tile.py APPID                      wordmark from Steam's cache (else its CDN),
#                                           tile tinted from the game's hero art
#   game-tile.py APPID --logo PATH          another logo or emblem (transparent PNG)
#   game-tile.py APPID --emblem             the emblem Steam installs as steam_icon_APPID
#   game-tile.py APPID --stack              what follows the wordmark's widest gap on a line of its own
#   game-tile.py APPID --colors 3a4652 2c3640   tile gradient, top and bottom
#   game-tile.py APPID --fit 156x156        the box the logo is scaled to fit
#   game-tile.py APPID -o PATH              write elsewhere (to preview)
#   game-tile.py --icon NAME --logo PATH   a game outside Steam: saved as icon NAME, the
#                                           name its desktop entry's Icon= or its window
#                                           class uses (an APPID instead of --logo takes
#                                           the logo from Steam)
#   game-tile.py --all                      a default tile for every Steam game without one
#                                           (game-tiles.path runs this as Steam installs games)
#
# A wordmark alone reads poorly at bar size: prefer an emblem where the game has one.
# Needs Pillow, and the theme (install.sh's Tessera icon theme) unless -o is given.

import argparse
import colorsys
import glob
import io
import os
import re
import sys
import urllib.request

from PIL import Image, ImageDraw, ImageFilter, ImageStat

SIZE, T0, T1, SS = 256, 16, 240, 4
HOME = os.path.expanduser("~")
CACHE = os.path.join(HOME, ".local/share/Steam/appcache/librarycache")
HICOLOR = os.path.join(HOME, ".local/share/icons/hicolor/256x256/apps")
THEME = os.path.join(HOME, ".local/share/icons/tessera")
OUT_DIR = os.path.join(THEME, "apps/256")
TOOLS = re.compile(r"^(Proton|Steam Linux Runtime|Steamworks)", re.I)


def squircle(n=5.0):
    big = Image.new("L", (SIZE * SS, SIZE * SS), 0)
    draw = ImageDraw.Draw(big)
    c, r = (T0 + T1) / 2 * SS, (T1 - T0) / 2 * SS
    for y in range(SIZE * SS):
        dy = abs((y + .5 - c) / r)
        if dy < 1:
            w = (1 - dy ** n) ** (1 / n) * r
            draw.line([(c - w, y), (c + w, y)], fill=255)
    return big.resize((SIZE, SIZE), Image.LANCZOS)


def cached(appid, name):
    hits = glob.glob(os.path.join(CACHE, appid, "*", name)) + glob.glob(os.path.join(CACHE, appid, name))
    return hits[0] if hits else None


def download(appid, name):
    url = f"https://shared.steamstatic.com/store_item_assets/steam/apps/{appid}/{name}"
    try:
        with urllib.request.urlopen(url, timeout=15) as r:
            return io.BytesIO(r.read())
    except OSError:
        return None


def trimmed(im):
    box = im.split()[3].getbbox()
    return im.crop(box) if box else im


def stacked(logo):
    # the part after the widest clear gap moves under the rest, doubled
    alpha = logo.split()[3]
    cols = [alpha.crop((x, 0, x + 1, logo.height)).getextrema()[1] for x in range(logo.width)]
    gaps, start = [], None
    for x, v in enumerate(cols + [255]):
        if v < 10 and start is None:
            start = x
        elif v >= 10 and start is not None:
            gaps.append((start, x))
            start = None
    gaps = [g for g in gaps if g[0] > 0 and g[1] < logo.width]
    if not gaps:
        sys.exit("--stack: the logo has no gap to split at")
    a, b = max(gaps, key=lambda g: g[1] - g[0])
    head, tail = trimmed(logo.crop((0, 0, a, logo.height))), trimmed(logo.crop((b, 0, logo.width, logo.height)))
    tail = tail.resize((tail.width * 2, tail.height * 2), Image.LANCZOS)
    gap = max(4, head.height // 4)
    out = Image.new("RGBA", (max(head.width, tail.width), head.height + gap + tail.height), (0, 0, 0, 0))
    out.alpha_composite(head, ((out.width - head.width) // 2, 0))
    out.alpha_composite(tail, ((out.width - tail.width) // 2, head.height + gap))
    return out


def tint(appid, logo):
    # the hero art's mean hue (else the logo's), dark: lighter at the top
    src = appid and (cached(appid, "library_hero.jpg") or cached(appid, "library_header.jpg"))
    if src:
        mean = ImageStat.Stat(Image.open(src).convert("RGB")).mean
    else:
        mean = ImageStat.Stat(logo.convert("RGB"), logo.split()[3]).mean
    h, _, s = colorsys.rgb_to_hls(*(v / 255 for v in mean))
    s = min(s, .45)
    return tuple(tuple(round(v * 255) for v in colorsys.hls_to_rgb(h, l, s)) for l in (.2, .08))


def hexcolor(s):
    s = s.lstrip("#")
    return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4))


def games():
    # Steam's games here: its installed ones (less Proton, runtimes and
    # redistributables), its desktop shortcuts and the icons it installs
    steam = os.path.join(HOME, ".local/share/Steam")
    libraries = {steam}
    vdf = os.path.join(steam, "steamapps/libraryfolders.vdf")
    if os.path.exists(vdf):
        libraries |= set(re.findall(r'"path"\s+"([^"]+)"', open(vdf, errors="replace").read()))
    found = {}
    for lib in libraries:
        for acf in glob.glob(os.path.join(lib, "steamapps/appmanifest_*.acf")):
            text = open(acf, errors="replace").read()
            appid = re.search(r'"appid"\s+"(\d+)"', text)
            name = re.search(r'"name"\s+"([^"]*)"', text)
            if appid and not (name and TOOLS.search(name.group(1))):
                found[appid.group(1)] = name.group(1) if name else appid.group(1)
    for desktop in glob.glob(os.path.join(HOME, ".local/share/applications/*.desktop")):
        text = open(desktop, errors="replace").read()
        appid = re.search(r"steam://rungameid/(\d+)", text)
        name = re.search(r"^Name=(.*)$", text, re.M)
        if appid:
            found.setdefault(appid.group(1), name.group(1) if name else appid.group(1))
    for icon in glob.glob(os.path.join(HOME, ".local/share/icons/hicolor/*/apps/steam_icon_*.png")):
        found.setdefault(re.search(r"steam_icon_(\d+)", icon).group(1), None)
    return found


def tiled(appid):
    root = os.path.dirname(OUT_DIR)
    return any(os.path.exists(os.path.join(root, d, f"steam_icon_{appid}.{ext}"))
               for d in ("256", "scalable") for ext in ("png", "svg"))


def make(appid, logo_path=None, emblem=False, stack=False, colors=None, fit=None, output=None, icon=None):
    if logo_path:
        src = logo_path
    elif emblem:
        src = os.path.join(HICOLOR, f"steam_icon_{appid}.png")
        if not os.path.exists(src):
            raise LookupError(f"no emblem at {src}")
    else:
        src = cached(appid, "logo.png") or download(appid, "logo.png")
        if src is None:
            raise LookupError(f"no logo for {appid} in Steam's cache or on its CDN; pass --logo")
    logo = trimmed(Image.open(src).convert("RGBA"))
    if stack:
        logo = stacked(logo)

    square = logo_path or emblem
    fw, fh = map(int, (fit or ("156x156" if square else "196x150")).split("x"))
    top, bottom = (hexcolor(c) for c in colors) if colors else tint(appid, logo)

    tile = Image.new("RGBA", (SIZE, SIZE))
    draw = ImageDraw.Draw(tile)
    for y in range(SIZE):
        t = y / (SIZE - 1)
        draw.line([(0, y), (SIZE, y)], fill=tuple(round(top[i] * (1 - t) + bottom[i] * t) for i in range(3)) + (255,))
    k = min(fw / logo.width, fh / logo.height)
    logo = logo.resize((round(logo.width * k), round(logo.height * k)), Image.LANCZOS)
    tile.alpha_composite(logo, ((SIZE - logo.width) // 2, (SIZE - logo.height) // 2))
    mask = squircle()
    tile.putalpha(mask)

    shadow = Image.new("L", (SIZE, SIZE), 0)
    shadow.paste(mask, (0, 4))
    shadow = shadow.filter(ImageFilter.GaussianBlur(5)).point(lambda v: int(v * .45))
    out = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    out.putalpha(shadow)
    out.alpha_composite(tile)

    path = output or os.path.normpath(os.path.join(OUT_DIR, f"{icon or 'steam_icon_' + appid}.png"))
    out.save(path)
    return path


def main():
    ap = argparse.ArgumentParser(description="A Steam game's logo tile for the tessera icon theme.")
    ap.add_argument("appid", nargs="?")
    ap.add_argument("--all", action="store_true", help="tile every Steam game that has no tile yet")
    ap.add_argument("--logo", help="logo or emblem image to use")
    ap.add_argument("--emblem", action="store_true", help="use the steam_icon Steam installs")
    ap.add_argument("--stack", action="store_true", help="what follows the widest gap on its own line")
    ap.add_argument("--colors", nargs=2, metavar=("TOP", "BOTTOM"), help="tile gradient as hex")
    ap.add_argument("--fit", default=None, help="logo box, WxH (default 196x150, emblems 156x156)")
    ap.add_argument("--icon", help="save as this icon name (a game outside Steam), not steam_icon_APPID")
    ap.add_argument("-o", "--output")
    args = ap.parse_args()
    if args.all:
        if args.appid or args.icon:
            ap.error("--all takes no APPID or --icon")
    elif not (args.appid or (args.icon and args.logo)):
        ap.error("give an APPID, --icon NAME with --logo or an APPID, or --all")
    if args.emblem and not args.appid:
        ap.error("--emblem takes the APPID whose emblem Steam installed")

    if not os.path.exists(os.path.join(THEME, "index.theme")) and not args.output:
        if args.all:
            return
        sys.exit(f"the tessera icon theme isn't installed in {THEME}")

    if not args.all:
        try:
            print(make(args.appid, args.logo, args.emblem, args.stack, args.colors, args.fit,
                       args.output, args.icon))
        except LookupError as e:
            sys.exit(str(e))
        return

    for appid, name in sorted(games().items()):
        if tiled(appid):
            continue
        try:
            print(f"{name or appid}: {make(appid)}")
        except LookupError as e:
            print(f"{name or appid}: skipped, {e}", file=sys.stderr)


if __name__ == "__main__":
    main()
