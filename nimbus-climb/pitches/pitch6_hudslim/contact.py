"""a quick look: some img/ pictures at k times their size on one sheet.  py contact.py OUT COLS K name_size ..."""
import os, sys
from PIL import Image, ImageDraw
H = os.path.dirname(os.path.abspath(__file__)); out, cols, k = sys.argv[1], int(sys.argv[2]), float(sys.argv[3])
ims = [(n, Image.open(os.path.join(H, "img", n + ".png")).convert("RGB")) for n in sys.argv[4:]]
ims = [(n, i.resize((round(i.width * k), round(i.height * k)), Image.LANCZOS)) for n, i in ims]
w, h = max(i.width for _, i in ims), max(i.height for _, i in ims)
o = Image.new("RGB", (cols * (w + 6), ((len(ims) + cols - 1) // cols) * (h + 18)))
d = ImageDraw.Draw(o)
for j, (n, i) in enumerate(ims):
    x, y = j % cols * (w + 6), j // cols * (h + 18); d.text((x + 3, y + 3), n, fill="white"); o.paste(i, (x, y + 16))
o.save(out); print(o.size)
