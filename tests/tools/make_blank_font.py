# Makes Media/Blank.ttf: a font whose letters are all empty, for "Hide the game's XP text"
# (BT:BlankGameFont in Settings.lua). Every letter has a normal width and nothing drawn, and so has
# the sign shown for a letter the font doesn't have (other fonts draw a little square there).
#   pip install fonttools && python3 tests/tools/make_blank_font.py [out.ttf]
import sys

from fontTools.fontBuilder import FontBuilder
from fontTools.ttLib.tables._g_l_y_f import Glyph

LETTERS = [*range(0x20, 0x7F), *range(0xA0, 0x250), *range(0x370, 0x530), *range(0x2000, 0x2070), 0x20AC, 0x2122]
GLYPHS = [".notdef", "blank"]

fb = FontBuilder(1000, isTTF=True)
fb.setupGlyphOrder(GLYPHS)
fb.setupCharacterMap({c: "blank" for c in LETTERS})
fb.setupGlyf({g: Glyph() for g in GLYPHS})
fb.setupHorizontalMetrics({g: (500, 0) for g in GLYPHS})
fb.setupHorizontalHeader(ascent=800, descent=-200)
fb.setupNameTable({"familyName": "BTF Blank", "styleName": "Regular", "fullName": "BTF Blank",
                   "psName": "BTFBlank-Regular", "version": "Version 1.0"})
fb.setupOS2(sTypoAscender=800, sTypoDescender=-200, usWinAscent=800, usWinDescent=200)
fb.setupPost()
fb.save(sys.argv[1] if len(sys.argv) > 1 else "Media/Blank.ttf")
