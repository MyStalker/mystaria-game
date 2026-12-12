"""Build Lanternwood-Regular.ttf from the raster handoff crops.

usage: python3 -I build.py <handoff_dir> <out.ttf>
"""
import sys, csv, unicodedata, math
import numpy as np
from PIL import Image, ImageFilter
from skimage.measure import label, regionprops
import potrace
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.recordingPen import RecordingPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.areaPen import AreaPen
from fontTools.pens.boundsPen import BoundsPen
from fontTools.feaLib.builder import addOpenTypeFeaturesFromString

HD, OUT = sys.argv[1], sys.argv[2]
UPM = 1000
CAP = 700
MAIN_CAP_PX = 45.0
S = CAP / MAIN_CAP_PX            # font units per source px on the main sheet
UPS = 12
OPTTOL = float(__import__("os").environ.get("OPTTOL", "0.45"))
BLUR = float(__import__("os").environ.get("BLUR", "1.3"))
XH = round(33 * S)               # x-height (~513)

rows = list(csv.DictReader(open(f"{HD}/glyph_manifest.tsv"), delimiter="\t"))
man = {}
for r in rows:
    cp = int(r["codepoint"][2:], 16)
    x0, y0, x1, y1 = map(int, r["source_bbox"].split(","))
    bl = int(r["source_baseline_y"]) if r["source_baseline_y"] else None
    man[cp] = dict(file=f"{HD}/{r['file']}", group=r["group"], bbox=(x0, y0, x1, y1), bl=bl)


def load(path):
    a = np.array(Image.open(path).convert("L")).astype(np.float32)
    return a  # 0 = ink, 255 = paper


def ink_bounds(mask):
    ys, xs = np.nonzero(mask)
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1


def trace(gray, scale, ox, oy, blur=BLUR, up=None):
    UP = up or UPS
    """Trace an ink image. gray: 0 ink..255 paper. Map crop px (x,y) to
    font (ox + x*scale, oy - y*scale). Returns RecordingPen with cubic contours."""
    h, w = gray.shape
    pad = 3
    g = np.pad(gray, pad, constant_values=255)
    im = Image.fromarray(g.astype(np.uint8))
    im = im.resize((im.width * UP, im.height * UP), Image.BICUBIC)
    im = im.filter(ImageFilter.GaussianBlur(blur * UP))
    bm = np.array(im) < 128
    path = potrace.Bitmap(~bm).trace(turdsize=int(4 * UP) if UP > 1 else 30, alphamax=1.2, opticurve=True, opttolerance=OPTTOL * UP)
    k = scale / UP

    def T(p):
        return (ox + (p[0] / UP - pad) * scale, oy - (p[1] / UP - pad) * scale) if False else \
               (ox + (p.x / UP - pad) * scale, oy - (p.y / UP - pad) * scale)

    rec = RecordingPen()
    for curve in path:
        rec.moveTo(T(curve.start_point))
        for seg in curve.segments:
            if seg.is_corner:
                rec.lineTo(T(seg.c))
                rec.lineTo(T(seg.end_point))
            else:
                rec.curveTo(T(seg.c1), T(seg.c2), T(seg.end_point))
        rec.closePath()
    return rec


def contours(rec):
    out, cur = [], []
    for op, args in (rec if isinstance(rec, list) else rec.value):
        cur.append((op, args))
        if op == "closePath":
            out.append(cur)
            cur = []
    return out


def area(c):
    p = AreaPen()
    r = RecordingPen(); r.value = c; r.replay(p)
    return p.value


def bounds(recval):
    p = BoundsPen(None)
    r = RecordingPen(); r.value = recval; r.replay(p)
    return p.bounds


def shift(recval, dx, dy=0, sx=1.0):
    out = []
    for op, args in recval:
        out.append((op, tuple((x * sx + dx, y + dy) for x, y in args)))
    return out


# ---------------------------------------------------------------- glyph sources
glyphs = {}   # cp -> list of recording ops (cubic), positioned with baseline y=0, ink x arbitrary


def crop_baseline(cp, gray):
    m = man[cp]
    x0, y0, x1, y1 = m["bbox"]
    bx0, by0, bx1, by1 = ink_bounds(gray < 128)
    # crop ink bottom edge corresponds to source y1
    return by1 + (m["bl"] - y1)


def trace_whole(cp, scale, mask=None, blur=None):
    blur = blur or BLUR
    g = load(man[cp]["file"])
    if mask is not None:
        g = np.where(mask, g, 255)
    cbl = crop_baseline(cp, load(man[cp]["file"]))
    return trace(g, scale, 0, cbl * scale, blur).value


MAIN_GROUPS = {"uppercase", "lowercase", "numerals", "punctuation", "common_symbols", "ui_symbols", "extra_symbols"}
for cp, m in man.items():
    if m["group"] in MAIN_GROUPS:
        glyphs[cp] = trace_whole(cp, S)

# Symbols that should sit on the maths axis like '+'
def centre_y(rv):
    b = bounds(rv); return (b[1] + b[3]) / 2
axis = centre_y(glyphs[ord("+")])
for ch in "<>±¬−×÷=~":
    rv = glyphs[ord(ch)]
    glyphs[ord(ch)] = shift(rv, 0, axis - centre_y(rv))
# hyphen / dashes share one height (lowercase middle)
dash_y = XH * 0.5
for ch in "-–—":
    rv = glyphs[ord(ch)]
    glyphs[ord(ch)] = shift(rv, 0, dash_y - centre_y(rv) + 10)
# en dash: hyphen thickness, half-em length
hb = bounds(glyphs[ord("-")])
glyphs[ord("–")] = shift(glyphs[ord("-")], 0, 0, sx=1.0)
_hw = hb[2] - hb[0]
glyphs[ord("–")] = shift(glyphs[ord("-")], -hb[0] * (500 / _hw), 0, sx=500 / _hw)

# dotless i (for accented i) = i without its dot
def dotless_i():
    g = load(man[ord("i")]["file"])
    lab = label(g < 128)
    props = sorted(regionprops(lab), key=lambda p: p.bbox[0])
    dot = props[0]
    mask = lab != dot.label
    return trace_whole(ord("i"), S, mask=mask | (g >= 128))
glyphs[0x0131] = dotless_i()

# ---------------------------------------------------------------- accented glyphs
ROW_BASE_H = {"accented_uppercase_1": 30, "accented_uppercase_2": 30,
              "accented_lowercase_1": 22, "accented_lowercase_2": 22}
WHOLE = set(map(ord, "ÆŒæœØøÇç"))
accent_report = {}
for cp, m in man.items():
    if m["group"] not in ROW_BASE_H:
        continue
    upper = "upper" in m["group"]
    target = CAP if upper else XH
    rscale = target / ROW_BASE_H[m["group"]]
    ch = chr(cp)
    if cp in WHOLE:
        glyphs[cp] = trace_whole(cp, rscale * (0.95 if upper else 1.0))
        accent_report[ch] = "whole crop"
        continue
    base = unicodedata.normalize("NFD", ch)[0]
    bcp = ord(base)
    if base == "i":
        bcp = 0x0131
    g = load(m["file"])
    cbl = crop_baseline(cp, g)
    lab = label(g < 110)
    hthr = cbl - 0.6 * ROW_BASE_H[m["group"]]
    acc = [p for p in regionprops(lab) if p.bbox[2] <= hthr and p.area >= 3]
    body = [p for p in regionprops(lab) if p.bbox[2] > hthr and p.area >= 3]
    if not acc or not body:
        glyphs[cp] = trace_whole(cp, rscale)
        accent_report[ch] = "whole crop (accent touches letter)"
        continue
    amask = np.isin(lab, [p.label for p in acc])
    amask = np.zeros_like(amask)
    for p in acc:
        amask |= lab == p.label
    # grow mask a bit so anti-aliased edge pixels are kept
    from scipy.ndimage import binary_dilation
    amask = binary_dilation(amask, iterations=1)
    ay0 = min(p.bbox[0] for p in acc); ay1 = max(p.bbox[2] for p in acc)
    ax0 = min(p.bbox[1] for p in acc); ax1 = max(p.bbox[3] for p in acc)
    by0 = min(p.bbox[0] for p in body)
    bx0 = min(p.bbox[1] for p in body); bx1 = max(p.bbox[3] for p in body)
    if base in "iI":
        # stems: centre on the stem itself
        pass
    gap_px = by0 - ay1                     # gap between accent and letter top
    dx_px = (ax0 + ax1) / 2 - (bx0 + bx1) / 2
    accent = trace(np.where(amask, g, 255), rscale, 0, 0).value
    ab = bounds(accent)
    base_rv = glyphs[bcp]
    bb = bounds(base_rv)
    acc_scale = 1.0
    tx = (bb[0] + bb[2]) / 2 + dx_px * S * 1.0 - (ab[0] + ab[2]) / 2
    ty = bb[3] + max(gap_px, 1) * rscale * 0.8 - ab[1]
    glyphs[cp] = list(base_rv) + shift(accent, tx, ty)
    accent_report[ch] = "composed"

# ---------------------------------------------------------------- constructed glyphs
def rec_poly(pts_ops):
    r = RecordingPen()
    return r


def straight_quote(n):
    # tapered wedge stroke, rounded top, matching the curly quote weight
    rb = bounds(glyphs[0x2019])
    w = (rb[2] - rb[0]) * 0.85
    top = rb[3]
    bot = top - (rb[3] - rb[1]) * 0.85
    out = []
    for i in range(n):
        x = i * (w * 1.9)
        cx = x + w / 2
        r = RecordingPen()
        r.moveTo((cx - w * 0.16, bot))
        r.lineTo((cx + w * 0.16, bot))
        r.curveTo((cx + w * 0.40, top - w * 0.9), (cx + w * 0.55, top - w * 0.6), (cx + w * 0.5, top - w * 0.4))
        r.curveTo((cx + w * 0.45, top + w * 0.05), (cx - w * 0.45, top + w * 0.05), (cx - w * 0.5, top - w * 0.4))
        r.curveTo((cx - w * 0.55, top - w * 0.6), (cx - w * 0.40, top - w * 0.9), (cx - w * 0.16, bot))
        r.closePath()
        out += r.value
    return out

glyphs[0x27] = straight_quote(1)
glyphs[0x22] = straight_quote(2)


def circle(cx, cy, r, ccw=False):
    k = 0.5523 * r
    pts = [(cx + r, cy), (cx, cy + r), (cx - r, cy), (cx, cy - r)]
    rec = RecordingPen()
    if not ccw:
        pts = [pts[0], pts[3], pts[2], pts[1]]
    rec.moveTo(pts[0])
    for i in range(4):
        a, b = pts[i], pts[(i + 1) % 4]
        # tangent directions
        def tan(p):
            return ((p[1] - cy) / r * (-1 if ccw else 1) * -1 * -1, 0)
        rec.curveTo(*_arc(cx, cy, r, a, b, ccw))
    rec.closePath()
    return rec.value


def _arc(cx, cy, r, a, b, ccw):
    k = 0.5523
    def t(p):
        # unit tangent for travel direction
        ux, uy = (p[0] - cx) / r, (p[1] - cy) / r
        return (-uy, ux) if ccw else (uy, -ux)
    ta, tb = t(a), t(b)
    c1 = (a[0] + ta[0] * k * r, a[1] + ta[1] * k * r)
    c2 = (b[0] - tb[0] * k * r, b[1] - tb[1] * k * r)
    return c1, c2, b

# middle dot: the period, raised to the middle of the x-height
pb = bounds(glyphs[ord(".")])
glyphs[0xB7] = shift(glyphs[ord(".")], 0, XH / 2 - (pb[1] + pb[3]) / 2)

# degree: ring at cap height
glyphs[0xB0] = circle(110, CAP - 110, 110, ccw=False) + circle(110, CAP - 110, 62, ccw=True)

# .notdef box
nd = RecordingPen()
nd.moveTo((50, 0)); nd.lineTo((50, CAP)); nd.lineTo((450, CAP)); nd.lineTo((450, 0)); nd.closePath()
nd.moveTo((100, 50)); nd.lineTo((400, 50)); nd.lineTo((400, CAP - 50)); nd.lineTo((100, CAP - 50)); nd.closePath()

# silver mark: fit whole silhouette between -80 and cap+40
sg = load(man[0xE000]["file"])
bx0, by0, bx1, by1 = ink_bounds(sg < 128)
sscale = (CAP + 120) / (by1 - by0)
glyphs[0xE000] = trace(sg, sscale, 0, by1 * sscale - 80, blur=1.2, up=1).value

# ---------------------------------------------------------------- orientation & spacing
def fix_orientation(rv):
    cs = contours(rv)
    if not cs:
        return rv
    # TrueType: outer contours clockwise (negative area in fontTools AreaPen)
    big = max(cs, key=lambda c: abs(area(c)))
    if area(big) > 0:
        from fontTools.pens.reverseContourPen import ReverseContourPen
        out = RecordingPen()
        r = RecordingPen(); r.value = rv
        r.replay(ReverseContourPen(out))
        return out.value
    return rv

DIAG_L = set("AVWXYvwxyJ/")
DIAG_R = set("AVWXYKkLvwxyT/r")
ROUND_L = set("OCGQoceqdagsSØøœŒ")
ROUND_R = set("ODQobpegsSØøœ")
TIGHT = set("TfjJ")
sb_default = 64

def sidebearings(ch):
    base = unicodedata.normalize("NFD", ch)[0] if ch else ch
    l = r = sb_default
    if base in ROUND_L: l = 46
    if base in ROUND_R: r = 46
    if base in DIAG_L: l = 14
    if base in DIAG_R: r = 14
    if base == "T": l = r = 18
    if base == "t": l, r = 26, 24
    if base in "ce": r = 30
    if base == "C": r = 34
    if base == "G": r = 40
    if base == "a": l, r = 40, 42
    if base in "fr": r = 10
    if base == "j": l = -10
    if base == "J": l = 10
    if ch in ".,:;!’‘“”'\"·": l = r = 40
    if ch in "()[]{}": l, r = 50, 40
    if ch in "+−×÷=<>±¬~^*#%‰&@§¶†‡•…★☆◆◇": l = r = 45
    if ch in "-–—_|/\\": l = r = 30
    if ch == "—": l = r = 20
    return l, r

advance = {}
final = {}
for cp, rv in glyphs.items():
    rv = fix_orientation(rv)
    b = bounds(rv)
    ch = chr(cp)
    if ch.isdigit():
        adv = 600
        dx = (adv - (b[2] - b[0])) / 2 - b[0]
    else:
        l, r = sidebearings(ch)
        dx = l - b[0]
        adv = round(b[2] - b[0] + l + r)
    final[cp] = shift(rv, dx)
    advance[cp] = adv
final[0x20] = []
advance[0x20] = 240
advance[0xA0] = 240
final[0xA0] = []

# ---------------------------------------------------------------- build font
def gname(cp):
    if cp == 0x20: return "space"
    return f"uni{cp:04X}"

order = [".notdef"] + [gname(cp) for cp in sorted(final)]
fb = FontBuilder(UPM, isTTF=True)
fb.setupGlyphOrder(order)
fb.setupCharacterMap({cp: gname(cp) for cp in final})
ttglyphs, metrics = {}, {}
for cp, rv in final.items():
    pen = TTGlyphPen(None)
    r = RecordingPen(); r.value = [(op, tuple((round(x), round(y)) for x, y in args)) for op, args in rv]
    r.replay(Cu2QuPen(pen, max_err=1.0, reverse_direction=True))
    ttglyphs[gname(cp)] = pen.glyph()
    metrics[gname(cp)] = (advance[cp], 0)
pen = TTGlyphPen(None); nd.replay(pen)
ttglyphs[".notdef"] = pen.glyph(); metrics[".notdef"] = (500, 50)
fb.setupGlyf(ttglyphs)
for n, g in ttglyphs.items():
    g.recalcBounds(fb.font["glyf"])
    metrics[n] = (metrics[n][0], getattr(g, "xMin", 0))
fb.setupHorizontalMetrics(metrics)
ASC, DESC = 900, -260
fb.setupHorizontalHeader(ascent=ASC, descent=DESC)
fb.setupNameTable({"familyName": "Lanternwood", "styleName": "Regular",
                   "uniqueFontIdentifier": "Lanternwood-Regular 1.0",
                   "fullName": "Lanternwood Regular", "psName": "Lanternwood-Regular",
                   "version": "Version 1.000",
                   "copyright": "Copyright 2026 Stalker / Mystaria. All rights reserved.",
                   "description": "Mystaria display face, traced from the approved Lanternwood artwork."})
fb.setupOS2(sTypoAscender=ASC, sTypoDescender=DESC, sTypoLineGap=0, usWinAscent=ASC + 60, usWinDescent=-DESC + 40,
            sxHeight=XH, sCapHeight=CAP, achVendID="MYST", fsType=0)
fb.setupPost()
from fontTools.misc.timeTools import timestampNow
fb.setupHead(unitsPerEm=UPM, created=timestampNow(), modified=timestampNow(), fontRevision=1.0)

# kerning
pairs = """A V -60; A W -50; A Y -60; A T -55; A v -30; A w -25; A y -30;
L T -70; L V -60; L W -50; L Y -70; L y -30;
T a -60; T e -60; T o -60; T r -40; T u -40; T y -40; T comma -70; T period -70; T A -55;
V a -45; V e -45; V o -45; V comma -70; V period -70; V A -60;
W a -35; W e -35; W o -35; W comma -55; W period -55; W A -50;
Y a -60; Y e -60; Y o -60; Y comma -80; Y period -80; Y A -60;
F a -30; F comma -70; F period -70; P comma -80; P period -80; P A -40;
r comma -50; r period -50; v period -40; w period -35; y period -40; v comma -40; y comma -40;
f f -10; quoteright s -30;"""
name_of = {"comma": ",", "period": ".", "quoteright": "’"}
lines = []
for tok in pairs.replace("\n", " ").split(";"):
    t = tok.split()
    if len(t) != 3: continue
    a, b, v = t
    a = name_of.get(a, a); b = name_of.get(b, b)
    lines.append(f"  pos {gname(ord(a))} {gname(ord(b))} {v};")
fea = "languagesystem DFLT dflt;\nlanguagesystem latn dflt;\nfeature kern {\n" + "\n".join(lines) + "\n} kern;\n"
addOpenTypeFeaturesFromString(fb.font, fea)
fb.save(OUT)
for k, v in sorted(accent_report.items()):
    if v != "composed": print("accent:", k, v)
print("glyphs:", len(order), "->", OUT)
