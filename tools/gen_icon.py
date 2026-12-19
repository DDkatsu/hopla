# assets/hopla-icon-16.png (16x16 のドット絵) を C の配列 src/icon_pixels.h にする
import sys
from PIL import Image
src, dst = sys.argv[1], sys.argv[2]
im = Image.open(src).convert("RGBA")
assert im.size == (16, 16), "アイコンの元絵は 16x16 にしてください"
data = im.tobytes()
with open(dst, "w") as f:
    f.write("// tools/gen_icon.py で自動生成。直接書き換えない\n")
    f.write("static const unsigned char HOPLA_ICON16[16 * 16 * 4] = {\n")
    for i in range(0, len(data), 16):
        f.write("  " + ",".join(str(b) for b in data[i:i + 16]) + ",\n")
    f.write("};\n")
