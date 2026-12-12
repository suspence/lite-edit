#!/usr/bin/env python3
"""Generate LiteEdit.icns from code.

The icon follows Apple's macOS app icon grid: on a 1024x1024 canvas the
artwork is an 824x824 rounded rectangle (corner radius ~185) centred with
100px of transparent padding, plus a soft drop shadow. Without that padding
the Dock draws the icon visibly larger than every other app.

Requires Pillow (dev-time only; not a dependency of the app):
    python3 -m pip install pillow
    python3 scripts/make-icon.py            # writes LiteEdit.icns
"""
import io
import struct
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

SS = 4                      # supersampling factor for smooth edges
CANVAS = 1024
PLATE = 824                 # Apple grid: icon body size on a 1024 canvas
INSET = (CANVAS - PLATE) // 2
RADIUS = 185.4

# Monokai-ish palette (matches the editor's default theme)
TITLE = (28, 29, 24)
BODY = (39, 40, 34)
TAB_OFF = (34, 35, 30)
BORDER = (60, 62, 52)
GUTTER_LINE = (46, 47, 41)
GUTTER_TEXT = (144, 144, 138)
FG = (248, 248, 242)
PINK = (249, 38, 114)
GREEN = (166, 226, 46)
CYAN = (102, 217, 239)
YELLOW = (230, 219, 116)
PURPLE = (174, 129, 255)

CODE = [
    [("fn", PINK), (" ", FG), ("main", GREEN), ("() {", FG)],
    [("  ", FG), ("let", PINK), (" msg = ", FG), ('"Hello"', YELLOW)],
    [("  ", FG), ("print", CYAN), ("(msg)", FG)],
    [("  ", FG), ("for", PINK), (" i ", FG), ("in", PINK), (" ", FG), ("0..10", PURPLE)],
    [("    run(i)", FG)],
    [("  }", FG)],
    [("}", FG)],
]

FONT_CANDIDATES = [
    "/System/Library/Fonts/SFNSMono.ttf",
    "/System/Library/Fonts/Menlo.ttc",
    "/usr/share/fonts/truetype/jetbrains-mono/JetBrainsMono-Regular.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf",
]


def mono_font(size):
    for path in FONT_CANDIDATES:
        if Path(path).exists():
            return ImageFont.truetype(path, size)
    sys.exit("No monospaced font found; add one to FONT_CANDIDATES")


def s(v):
    return round(v * SS)


def plate():
    """Draw the 824x824 icon body (unmasked) at SS scale."""
    img = Image.new("RGBA", (s(PLATE), s(PLATE)), BODY)
    d = ImageDraw.Draw(img)

    # Title bar with traffic lights and tabs
    d.rectangle([0, 0, s(PLATE), s(112)], fill=TITLE)
    for x, color in ((122, (255, 95, 86)), (166, (255, 189, 46)), (210, (39, 201, 63))):
        d.ellipse([s(x - 13), s(58 - 13), s(x + 13), s(58 + 13)], fill=color)
    d.rounded_rectangle([s(268), s(30), s(466), s(112)], radius=s(8), fill=BODY,
                        corners=(True, True, False, False))
    d.rectangle([s(268), s(30), s(466), s(35)], fill=PINK)
    d.rounded_rectangle([s(478), s(30), s(632), s(104)], radius=s(8), fill=TAB_OFF,
                        corners=(True, True, False, False))

    # Gutter
    d.line([s(92), s(150), s(92), s(590)], fill=GUTTER_LINE, width=s(2))
    font = mono_font(s(40))
    top, line_h = 160, 58
    for i, tokens in enumerate(CODE):
        y = s(top + i * line_h)
        d.text((s(72), y), str(i + 1), font=font, fill=GUTTER_TEXT, anchor="ra")
        x = s(116)
        for text, color in tokens:
            d.text((x, y), text, font=font, fill=color)
            x += d.textlength(text, font=font)
        if i == 1:  # caret after the string
            d.rectangle([x + s(6), y + s(2), x + s(9), y + s(50)], fill=FG)

    d.text((s(PLATE - 68), s(PLATE - 54)), "LE", font=mono_font(s(36)),
           fill=BORDER, anchor="rs")
    return img


def master():
    size = s(CANVAS)
    mask = Image.new("L", (size, size), 0)
    box = [s(INSET), s(INSET), s(INSET + PLATE) - 1, s(INSET + PLATE) - 1]
    ImageDraw.Draw(mask).rounded_rectangle(box, radius=s(RADIUS), fill=255)

    # Drop shadow, per Apple's template: soft, slightly offset downward
    shadow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    shadow_alpha = mask.point(lambda a: a * 0.35)
    shadow_alpha = shadow_alpha.transform(
        shadow_alpha.size, Image.AFFINE, (1, 0, 0, 0, 1, -s(10)))
    shadow_alpha = shadow_alpha.filter(ImageFilter.GaussianBlur(s(14)))
    shadow.putalpha(shadow_alpha)

    body = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    body.paste(plate(), (s(INSET), s(INSET)))
    # Hairline border just inside the edge
    ImageDraw.Draw(body).rounded_rectangle(box, radius=s(RADIUS), outline=BORDER,
                                           width=s(3))
    body.putalpha(mask)

    out = Image.alpha_composite(shadow, body)
    return out.resize((CANVAS, CANVAS), Image.LANCZOS)


# ICNS chunk types holding PNG data, by pixel size (1x and @2x slots)
ICNS_TYPES = [
    (b"icp4", 16), (b"icp5", 32), (b"ic07", 128), (b"ic08", 256),
    (b"ic09", 512), (b"ic10", 1024), (b"ic11", 32), (b"ic12", 64),
    (b"ic13", 256), (b"ic14", 512),
]


def icns(big):
    """Pack every standard size (16-1024, 1x and @2x) into an .icns file."""
    chunks = b""
    for kind, px in ICNS_TYPES:
        buf = io.BytesIO()
        big.resize((px, px), Image.LANCZOS).save(buf, format="PNG", optimize=True)
        data = buf.getvalue()
        chunks += kind + struct.pack(">I", len(data) + 8) + data
    return b"icns" + struct.pack(">I", len(chunks) + 8) + chunks


def main():
    root = Path(__file__).resolve().parent.parent
    big = master()
    dest = root / "LiteEdit.icns"
    dest.write_bytes(icns(big))
    if "--png" in sys.argv:
        big.save(root / "icon-preview.png")
    print(f"wrote {dest}")


if __name__ == "__main__":
    main()
