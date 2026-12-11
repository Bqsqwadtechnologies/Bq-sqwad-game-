import sys,glob
from PIL import Image,ImageDraw
tag,ang=sys.argv[1],sys.argv[2]
names=["rest","idle","walk","run","jump","attack","electric_strike","vanish","vanish2","teleport","teleport2","thunder_storm","thunder_storm2","dodge","hurt","defeat","victory","talk"]
ims=[(n,Image.open(f'/tmp/poses/{tag}{ang}_{n}.png').convert('RGB')) for n in names]
cols=9;w,h=ims[0][1].size;S=Image.new('RGB',(w*cols,h*((len(ims)+cols-1)//cols)))
for i,(n,im) in enumerate(ims):
    ImageDraw.Draw(im).text((5,5),n,fill='yellow');S.paste(im,((i%cols)*w,(i//cols)*h))
S.save(f'/tmp/poses/{tag}{ang}_sheet.jpg')
