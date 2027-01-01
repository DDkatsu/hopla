# tests/font_test.py で使う小さなドットフォント (pixel-test.ttf) を作る。em 1024 = 8 ドット、A・B・H だけ
# 使い方: python3 tests/data/make_pixel_font.py tests/data/pixel-test.ttf   (fontTools が要る)
import sys
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
U=128  # 1 ドット = 128 (em 1024 = 8 ドット)
PAT={
'A':["..#..",".#.#.","#...#","#...#","#####","#...#","#...#"],
'H':["#...#","#...#","#...#","#####","#...#","#...#","#...#"],
'B':["####.","#...#","#...#","####.","#...#","#...#","####."],
}
def glyph(p):
    pen=TTGlyphPen(None)
    if p:
        rows=len(p)
        for r,line in enumerate(p):
            for c,ch in enumerate(line):
                if ch=='#':
                    x0=(c+1)*U; y0=(rows-1-r)*U  # 下の行が基準線の上
                    pen.moveTo((x0,y0)); pen.lineTo((x0,y0+U)); pen.lineTo((x0+U,y0+U)); pen.lineTo((x0+U,y0)); pen.closePath()
    return pen.glyph()
names=['.notdef','space']+list(PAT)
fb=FontBuilder(1024,isTTF=True)
fb.setupGlyphOrder(names)
fb.setupCharacterMap({32:'space',**{ord(k):k for k in PAT}})
g={'.notdef':glyph(None),'space':glyph(None)}; g.update({k:glyph(v) for k,v in PAT.items()})
fb.setupGlyf(g)
fb.setupHorizontalMetrics({n:(7*U if n!='.notdef' else 7*U,0) for n in names})
fb.setupHorizontalHeader(ascent=7*U+U, descent=-2*U)
fb.setupNameTable({'familyName':'HoplaTestPix','styleName':'Regular'})
fb.setupOS2(sTypoAscender=7*U+U, sTypoDescender=-2*U, usWinAscent=7*U+U, usWinDescent=2*U)
fb.setupPost()
fb.save(sys.argv[1])
