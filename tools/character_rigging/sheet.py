import sys
from PIL import Image, ImageDraw
tag=sys.argv[1]; ang=sys.argv[2]
labels=["rest","idle","walk","run","speed_run","jump","attack","blade_shot","speed_burst","electric_surge","dodge","hurt","defeat","victory","talk"]
ims=[Image.open(f"/tmp/poses/{tag}{ang}_{l}.png") for l in labels]
W,H=ims[0].size; sheet=Image.new("RGB",(W*5,H*3),"white")
for i,(im,l) in enumerate(zip(ims,labels)):
    x,y=(i%5)*W,(i//5)*H; sheet.paste(im,(x,y)); ImageDraw.Draw(sheet).text((x+6,y+6),l,fill=(255,255,0))
sheet.save(f"/tmp/poses/sheet_{tag}{ang}.png")
