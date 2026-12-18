# /// script
# requires-python = ">=3.12,<3.13"
# dependencies = ["numpy", "pillow", "scipy", "rembg[cpu]==2.0.88"]
# ///
"""Cut the generated 2.5D pieces out of their flat grey backgrounds, split sheets into pieces, make ground tiles, and
write the ones the game uses into this folder. See README.md.

usage: systemd-run --user --scope -q -p MemoryMax=10G -p MemorySwapMax=0 uv run assets/painted/cut.py "Generated images/pieces"
The matting model needs about 9 GB, so run it capped: without the cap an out-of-memory kill can take the terminal with it.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

src, out = Path(sys.argv[1]), Path(__file__).parent
MAX = 1024
# Tiles are opaque, so lossy WebP is fine for them; the sources are JPEGs, and the painterly filter hides the
# difference. Cut-outs are lossless with their colour kept under transparency: a lossy save puts grey back into the
# bled edge colours.
QUALITY = 90
# The learned matte that cuts the props: it separates the piece from the grey sheet, the generator's drop shadow and
# glow halos, which a colour key can't tell from pale paint.
MATTE_MODEL = "birefnet-general-lite"
# Sheet pixels around a piece that the matte sees, for context.
MATTE_MARGIN = 24
_matte_session = None


def write(im, name, lossless=True):
    if lossless:
        im.save(out / f"{name}.webp", lossless=True, exact=True, method=6)
    else:
        im.save(out / f"{name}.webp", quality=QUALITY, method=6)
    print(name, im.size)


def matte(img):
    """The piece's alpha from the matting model."""
    global _matte_session
    from rembg import new_session, remove
    if _matte_session is None:
        import onnxruntime as ort
        opts = ort.SessionOptions()
        # The arena keeps memory from earlier pieces; without it a run stays near the model's own ~9 GB.
        opts.enable_cpu_mem_arena = False
        opts.enable_mem_pattern = False
        _matte_session = new_session(MATTE_MODEL, sess_opts=opts)
    im = Image.fromarray((img * 255).astype(np.uint8), "RGB")
    m = remove(im, session=_matte_session, only_mask=True, post_process_mask=False)
    return np.asarray(m).astype(np.float32) / 255.0


def load(name):
    return np.asarray(Image.open(src / name).convert("RGB")).astype(np.float32) / 255.0


def bg_of(img):
    """The background grey: the image's border."""
    b = np.concatenate([img[:12].reshape(-1, 3), img[-12:].reshape(-1, 3), img[:, :12].reshape(-1, 3), img[:, -12:].reshape(-1, 3)])
    return np.median(b, axis=0)


def unmix(img, a, bg):
    a3 = np.clip(a, 1e-3, 1)[..., None]
    c = (img - (1 - a3) * bg) / a3
    return np.clip(c, 0, 1)


def alpha_hard(img, lo=0.035, hi=0.11, fill=True, no_shadow=False):
    """Sharp-edged painted pieces: soft key on colour distance, then fill the inside so pale parts stay solid. Cuts the
    band and the moss, and finds where the matted pieces are. no_shadow: also key out light neutral grey, the drop
    shadow the generator paints around flat pieces; it is darker than the background, so the distance key alone keeps
    it."""
    bg = bg_of(img)
    d = np.linalg.norm(img - bg, axis=2)
    a = np.clip((d - lo) / (hi - lo), 0, 1)
    if no_shadow:
        _, s, v = hsv(img)
        a *= np.maximum(np.clip((s - 0.05) / 0.08, 0, 1), np.clip((0.55 - v) / 0.1, 0, 1))
    if not fill:
        return a, bg
    closed = ndimage.binary_closing(a > 0.5, iterations=4)
    # Fill only small holes (pale paint inside the piece); big enclosed gaps, like the grey between stems, stay open.
    holes, n = ndimage.label(ndimage.binary_fill_holes(closed) & ~closed)
    sizes = ndimage.sum(np.ones_like(holes), holes, range(1, n + 1))
    small = np.isin(holes, 1 + np.nonzero(sizes < img.shape[0] * img.shape[1] * 0.0004)[0])
    solid = ndimage.binary_erosion(closed | small, iterations=3)
    a = np.maximum(a, solid.astype(np.float32))
    return a, bg


def clean(rgb, a, erode=1, solid=0.9):
    """Remove the pale fringe: erode the alpha (the generator paints a light halo a pixel or two wide), then give
    every pixel that isn't solid the colour of the nearest solid one. Edge pixels lose the grey mixed into them, and
    transparent pixels carry edge colours, so filtering and mipmaps never pull grey or white into the edge."""
    if erode:
        a = np.minimum(a, ndimage.grey_erosion(a, size=(2 * erode + 1, 2 * erode + 1)))
    inner = a >= solid
    if inner.any():
        iy, ix = ndimage.distance_transform_edt(~inner, return_distances=False, return_indices=True)
        rgb = np.where(inner[..., None], rgb, rgb[iy, ix])
    return rgb, a


def save(rgb, a, name, pad=8, fade=0.0, size=MAX, erode=1, mask=None):
    """fade: soften the bottom of the piece over this fraction of its height, so upright cards meet the ground.
    erode: pixels of alpha to trim off the edge (0 for soft, blurred pieces). mask: a function of the cleaned colour
    giving the player-colour part (0..1), saved beside the piece as <name>_m. Returns the mean brightness of the
    masked part when there is a mask."""
    rgb, a = clean(rgb, a, erode)
    ys, xs = np.nonzero(a > 0.02)
    if fade:
        top, bottom = ys.min(), ys.max()
        span = max((bottom - top) * fade, 1)
        rows = np.arange(a.shape[0], dtype=np.float32)[:, None]
        # A ragged base: the fade starts at a different height in each column, so a scissored card ends like roots.
        rng = np.random.default_rng(58)
        jag = ndimage.gaussian_filter1d(rng.random(a.shape[1]), sigma=a.shape[1] / 120, mode="wrap")
        jag = (jag - jag.min()) / max(np.ptp(jag), 1e-6)
        ramp = np.clip((bottom - rows - jag[None, :] * span * 1.2) / span, 0, 1)
        a = a * ramp ** 0.7
    y0, y1 = max(ys.min() - pad, 0), min(ys.max() + pad, a.shape[0])
    x0, x1 = max(xs.min() - pad, 0), min(xs.max() + pad, a.shape[1])
    # Colour and alpha are resized apart: resizing RGBA together premultiplies, which darkens the bled edge colours.
    rgb_im = Image.fromarray((rgb[y0:y1, x0:x1] * 255).astype(np.uint8), "RGB")
    a_im = Image.fromarray((a[y0:y1, x0:x1] * 255).astype(np.uint8), "L")
    w, h = rgb_im.size
    k = min(1.0, size / max(w, h))
    target = (max(1, round(w * k)), max(1, round(h * k)))
    im = rgb_im.resize(target, Image.LANCZOS)
    im.putalpha(a_im.resize(target, Image.LANCZOS))
    write(im, name)
    if mask is None:
        return None
    m = mask(rgb[y0:y1, x0:x1]) * (a[y0:y1, x0:x1] > 0.02)
    write(Image.fromarray((m * 255).astype(np.uint8), "L").resize(target, Image.LANCZOS), f"{name}_m")
    sel = m > 0.5
    return float(luma(rgb[y0:y1, x0:x1])[sel].mean()) if sel.any() else 0.0


def pieces(name, prefix, min_area=4000, join=25, fade=0.0, lo=0.035, hi=0.11, fill=True, bottom=False, mask=None,
        keep=None, matted=True, no_shadow=False):
    """The colour key finds the pieces (lo, hi, fill, join, min_area). matted: each piece's alpha then comes from the
    matte; otherwise from the colour key. bottom: keep only the bottom row of a two-row sheet, cut at the emptiest band
    of rows in its middle. no_shadow: see alpha_hard; only without the matte. keep: the piece numbers to write (all when None); the rest keep their place in the numbering.
    Returns what save() returned for each piece written."""
    img = load(name)
    a, bg = alpha_hard(img, lo, hi, fill, no_shadow and not matted)
    if bottom:
        # The sheet's two rows don't fill it, so look for the gap only between its first and last painted rows.
        used = np.nonzero((a > 0.3).sum(axis=1))[0]
        top, span = used[0], used[-1] - used[0]
        rows = (a > 0.3).sum(axis=1)[top + span // 4: top + span * 3 // 4]
        cut = top + span // 4 + int(np.argmin(ndimage.uniform_filter1d(rows.astype(np.float32), 15)))
        a[:cut] = 0
    rgb = unmix(img, a, bg)
    lab, n = ndimage.label(ndimage.binary_dilation(a > 0.3, iterations=join))
    found = []
    for i, sl in enumerate(ndimage.find_objects(lab)):
        part = lab[sl] == i + 1
        if part.sum() < min_area:
            continue
        found.append((sl[0].start, sl[1].start, sl, part, i + 1))
    # Reading order: rows top to bottom, then left to right.
    found.sort(key=lambda f: (round(f[0] / 400), f[1]))
    results = []
    for k, (_, _, sl, part, label) in enumerate(found):
        if keep is not None and k + 1 not in keep:
            continue
        if matted:
            results.append(_matted(img, bg, lab == label, sl, f"{prefix}{k + 1}", fade))
            continue
        sub_a = np.zeros_like(a)
        sub_a[sl] = a[sl] * part
        results.append(save(rgb, sub_a, f"{prefix}{k + 1}", fade=fade, mask=mask))
    return results


def _matted(img, bg, region, sl, name, fade):
    """Cut one piece with the matte, from its box on the sheet plus a margin; region keeps neighbouring pieces out."""
    y0, y1 = max(sl[0].start - MATTE_MARGIN, 0), min(sl[0].stop + MATTE_MARGIN, img.shape[0])
    x0, x1 = max(sl[1].start - MATTE_MARGIN, 0), min(sl[1].stop + MATTE_MARGIN, img.shape[1])
    crop = img[y0:y1, x0:x1]
    a = matte(crop) * region[y0:y1, x0:x1]
    return save(unmix(crop, a, bg), a, name, fade=fade, erode=0)


def luma(rgb):
    return rgb @ np.array([0.3, 0.59, 0.11], dtype=np.float32)


def hsv(rgb):
    """Hue in degrees, saturation and value, per pixel."""
    mx, mn = rgb.max(axis=2), rgb.min(axis=2)
    d = np.maximum(mx - mn, 1e-6)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
    return h, (mx - mn) / np.maximum(mx, 1e-6), mx


def hue_mask(lo, hi, sat=0.25, val=0.0):
    """Pixels whose hue lies in [lo, hi] (wrapping past 360), soft in saturation and value."""
    def f(rgb):
        h, s, v = hsv(rgb)
        inside = ((h - lo) % 360) <= ((hi - lo) % 360)
        return inside * np.clip((s - sat) / 0.1, 0, 1) * np.clip((v - val) / 0.08, 0, 1)
    return f


def single(name, prefix, fade=0.0):
    img = load(name)
    a = matte(img)
    save(unmix(img, a, bg_of(img)), a, prefix, fade=fade, erode=0)


def shell_height(name):
    """The height of a snail view's shell, its largest orange area."""
    im = np.asarray(Image.open(out / f"{name}.webp").convert("RGBA")).astype(np.float32) / 255.0
    h, s, _ = hsv(im[..., :3])
    orange = ndimage.binary_closing((im[..., 3] > 0.5) & (h < 45) & (s > 0.35), iterations=6)
    lab, _ = ndimage.label(orange)
    ys = np.nonzero(lab == np.argmax(np.bincount(lab.ravel())[1:]) + 1)[0]
    return ys.max() - ys.min() + 1


def rescale(name, k):
    """Resize a written piece, colour and alpha apart, as save() does."""
    im = Image.open(out / f"{name}.webp").convert("RGBA")
    target = (round(im.width * k), round(im.height * k))
    scaled = im.convert("RGB").resize(target, Image.LANCZOS)
    scaled.putalpha(im.getchannel("A").resize(target, Image.LANCZOS))
    write(scaled, name)


def local_bg(img, step=8, sigma=40):
    """A magenta sheet's background colour at every pixel, so a gradient background keys too: the clearly magenta
    pixels, averaged with a wide blur, spread into the art by normalised convolution."""
    small = img[::step, ::step]
    r, g, b = small[..., 0], small[..., 1], small[..., 2]
    is_bg = (g < 0.35) & (r > 0.6) & (b > 0.55) & (np.minimum(r, b) - g > 0.35)
    w = ndimage.gaussian_filter(is_bg.astype(np.float32), sigma / step)
    c = np.stack([ndimage.gaussian_filter(small[..., k] * is_bg, sigma / step) for k in range(3)], -1)
    est = c / np.maximum(w, 1e-4)[..., None]
    # Far inside a big piece no background is near: use the sheet's median there.
    est = np.where((w > 1e-3)[..., None], est, np.median(small[is_bg], axis=0))
    zoom = (img.shape[0] / est.shape[0], img.shape[1] / est.shape[1], 1)
    return ndimage.zoom(est, zoom, order=1)[: img.shape[0], : img.shape[1]]


def despill(rgb, a):
    """The art has no magenta, so red and blue above the green level is background: JPEG edges, and the generator's
    pinkish shadow under the bases, which the key keeps solid. Take it out of the colour, and fade out mostly magenta
    pixels."""
    excess = np.clip(np.minimum(rgb[..., 0], rgb[..., 2]) - rgb[..., 1], 0, None)
    fixed = rgb.copy()
    fixed[..., 0] -= excess
    fixed[..., 2] -= excess
    return fixed, a * np.clip(1 - (excess - 0.12) / 0.2, 0, 1)


def magenta(name, prefix, size, fade=0.0, numbered=True, lo=0.1, hi=0.3, min_area=20000, join=20, solo=False):
    """Pieces painted on magenta (PROMPTS-9): a key against the local background, unmix, then despill. solo: keep only
    each piece's largest solid part, dropping the loose pebbles and leaves painted around it."""
    img = load(name)
    bg = local_bg(img)
    d = np.linalg.norm(img - bg, axis=2)
    a = np.clip((d - lo) / (hi - lo), 0, 1)
    closed = ndimage.binary_closing(a > 0.5, iterations=3)
    holes, n = ndimage.label(ndimage.binary_fill_holes(closed) & ~closed)
    sizes = ndimage.sum(np.ones_like(holes), holes, range(1, n + 1))
    small = np.isin(holes, 1 + np.nonzero(sizes < img.shape[0] * img.shape[1] * 0.0002)[0])
    a = np.maximum(a, ndimage.binary_erosion(closed | small, iterations=2).astype(np.float32))
    rgb, a = despill(unmix(img, a, bg), a)
    lab, _ = ndimage.label(ndimage.binary_dilation(a > 0.3, iterations=join))
    found = [(sl, lab[sl] == i + 1) for i, sl in enumerate(ndimage.find_objects(lab)) if (lab[sl] == i + 1).sum() >= min_area]
    found.sort(key=lambda f: (round(f[0][0].start / 400), f[0][1].start))
    for k, (sl, part) in enumerate(found):
        sub = np.zeros_like(a)
        sub[sl] = a[sl] * part
        if solo:
            lab_p, _ = ndimage.label(sub > 0.3)
            body = lab_p == np.argmax(np.bincount(lab_p.ravel())[1:]) + 1
            sub *= ndimage.binary_dilation(body, iterations=4)
        save(rgb, sub, f"{prefix}{k + 1}" if numbered else prefix, fade=fade, size=size)


def tile(name, prefix):
    """The image as given, downscaled; the ground shader hides a tile's seams with mirrored repeats."""
    im = Image.open(src / name).convert("RGB")
    im.thumbnail((2048, 2048), Image.LANCZOS)
    write(im, prefix, lossless=False)


# Upright cards: plants, mushrooms, boulders and pebbles, lanterns and glowing mushrooms.
pieces("props/P6-boulders.jpg", "boulder", fade=0.05)
pieces("props/P7-tall-grass.jpg", "tall", fade=0.08)
pieces("props/P8-tufts.jpg", "tuft", min_area=3000, join=12, fade=0.1, fill=False)
single("props/P3-mushrooms.jpg", "mushrooms", fade=0.08)
pieces("props/P4-bits.jpg", "bit", min_area=1500, join=12, fade=0.15, lo=0.03, hi=0.07, fill=False, keep=range(1, 10))
pieces("props/P9-lanterns.jpg", "lantern", join=18, keep=[1, 2])
pieces("props/P10-glowcaps.jpg", "glowcap", join=18)

# Pieces laid flat over the ground.
# The moss keeps the colour key: the matte leaves a pale rim on its lit edges. It isn't filled, since its bays between
# lobes would close up and keep the grey background.
pieces("ground/O1-moss.jpg", "moss", min_area=3000, join=10, fill=False, matted=False, no_shadow=True)
pieces("ground/O2-leaves.jpg", "leaf", min_area=1500, join=8)
pieces("ground/O3-edges.jpg", "edge", min_area=6000, join=6, keep=[1, 2, 3, 5])
pieces("ground/O4-twigs.jpg", "twig", min_area=2000, join=10)

# The World's giant plants and their fallen petals, painted on magenta.
magenta("props/T1-tree-trunk.jpg", "tree", 1600, fade=0.04, numbered=False)
magenta("props/T2-flower-stems.jpg", "stem", 1400, fade=0.05)
magenta("props/T3-bell-flower.jpg", "bell", 1200, fade=0.05, numbered=False)
magenta("ground/O5-petals.jpg", "petal", 512)

# The Hollow's cliffs as painted flats, painted on magenta. They stand wide in front of the camera, so they keep more
# pixels. F2a, a second cliff end, looked like masonry and isn't used.
for k, sheet in enumerate(["F1a-cliff", "F1b-cliff", "F1c-cliff"]):
    magenta(f"cliffs/{sheet}.jpg", f"cliff{k + 1}", 2048, numbered=False, solo=True)
magenta("cliffs/F2b-cliff-end.jpg", "cliffend", 2048, numbered=False, solo=True)

# Ground and rock tiles, and the glowing back layer.
tile("ground/G3-moss-floor.jpg", "floor")
tile("ground/G4-cobble-path.jpg", "path")
tile("ground/R3-rock-side.jpg", "rockside")
tile("ground/R2-rock-top.jpg", "rocktop")
tile("back/B3-back-layer.jpg", "back3")

# The band: five walking views per creature, each with a player-colour mask. The mean brightness of each creature's
# masked part goes into band.json, so the game can recolour it without changing its shading. They keep the colour key:
# their masks and band.json were tuned on its alpha.
BAND = {
    "drumback": ("creatures/D2-drumback.jpg", False, hue_mask(340, 18, 0.35, 0.45)),
    "tubabeetle": ("creatures/A1-tubabeetle.jpg", False, hue_mask(290, 352, 0.22)),
    "marimbug": ("creatures/A2-marimbug.jpg", False, hue_mask(340, 18, 0.35, 0.45)),
    "hornmoth": ("creatures/A3-hornmoth.jpg", True, hue_mask(70, 170, 0.05, 0.35)),
    # The pale blue bellows; the darker teal shell and button plates are darker.
    "squeezebox": ("creatures/S1.jpg", False, hue_mask(185, 225, 0.05, 0.55)),
}
refs = {}
for creature, (sheet, bottom, mask) in BAND.items():
    lum = pieces(sheet, creature, join=18, bottom=bottom, mask=mask, matted=False)
    refs[creature] = sum(lum) / len(lum)
(out / "band.json").write_text(json.dumps(refs, indent=1))
print(refs)

# The snail: five views in its own colours. The sheet's profile came out without a shell, so it has its own image. The
# views are painted at different scales, so each is scaled until its shell, which is round from every side, is as tall
# as the front view's: the shell keeps its size as the snail turns, while its body and eyestalks may vary.
pieces("creatures/E1-snail.jpg", "snail", join=18, matted=False)
side = load("creatures/E1-snail-side.jpg")
side_a, side_bg = alpha_hard(side)
save(unmix(side, side_a, side_bg), side_a, "snail3")
for n in range(2, 6):
    rescale(f"snail{n}", shell_height("snail1") / shell_height(f"snail{n}"))
