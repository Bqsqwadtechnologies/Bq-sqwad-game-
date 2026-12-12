# Tile rendered poses into one contact sheet. Run: python sheet.py <prefix> <out.png> [cols]
import sys, glob, os
from PIL import Image, ImageDraw
files = sorted(glob.glob(f"/tmp/poses/{sys.argv[1]}_*.png"), key=os.path.getmtime)
cols = int(sys.argv[3]) if len(sys.argv) > 3 else 8
ims = [Image.open(f).convert("RGB") for f in files]; w, h = ims[0].size
sheet = Image.new("RGB", (w*cols, h*((len(ims)+cols-1)//cols)), (20, 20, 24)); d = ImageDraw.Draw(sheet)
for i, (im, f) in enumerate(zip(ims, files)):
    x, y = (i % cols)*w, (i//cols)*h; sheet.paste(im, (x, y)); d.text((x+6, y+6), os.path.basename(f).split('_', 1)[1][:-4], fill=(255, 255, 0))
sheet.save(sys.argv[2])
