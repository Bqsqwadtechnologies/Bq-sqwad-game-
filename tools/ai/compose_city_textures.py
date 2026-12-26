from PIL import Image, ImageDraw, ImageFilter, ImageEnhance
import random, math, glob, os
A='/tmp/acg/'; O='/tmp/real/'
os.makedirs(O,exist_ok=True)
random.seed(7)
def C(d): return Image.open(glob.glob(A+d+'/*_Color.*')[0]).convert('RGB')
def tile(img, size):
    out=Image.new('RGB',size)
    for x in range(0,size[0],img.width):
        for y in range(0,size[1],img.height): out.paste(img,(x,y))
    return out

# ---------- leaves -> tree canopy cards (RGBA) ----------
col=C('LeafSet024'); op=Image.open(A+'LeafSet024/LeafSet024_1K-JPG_Opacity.jpg').convert('L')
leaves=[]
# 3x3 leaves grid
for i in range(3):
    for j in range(3):
        box=(j*341,i*341,(j+1)*341,(i+1)*341)
        l=col.crop(box).convert('RGBA'); l.putalpha(op.crop(box)); leaves.append(l)
def canopy(seed, size=512, n=900, shape='round'):
    random.seed(seed)
    im=Image.new('RGBA',(size,size),(0,0,0,0))
    cx,cy=size/2,size*0.48
    for k in range(n):
        # depth: inner/lower leaves darker
        r=random.random()**0.6
        a=random.random()*math.tau
        if shape=='round':
            if k==0:
                global subs
                subs=[(cx+random.uniform(-0.2,0.2)*size, cy+random.uniform(-0.2,0.18)*size, random.uniform(0.16,0.26)*size) for _ in range(7)]
            sx,sy,sr=random.choice(subs)
            x=sx+math.cos(a)*r*sr; y=sy+math.sin(a)*r*sr*0.9
        else:
            y=size*0.06+random.random()*size*0.86; w=(y/size)*0.42*size
            x=cx+(random.random()*2-1)*w
        s=random.uniform(0.07,0.13)*size/341*341/341
        l=random.choice(leaves)
        sz=int(size*random.uniform(0.035,0.065))
        l=l.resize((sz,sz)).rotate(random.uniform(0,360),expand=True)
        shade=0.55+0.6*(1-r)*0.5+random.uniform(-0.12,0.12)
        if y>cy: shade*=0.85
        rgb=ImageEnhance.Brightness(l.convert('RGB')).enhance(shade)
        hue=Image.new('RGB',l.size,(random.randint(40,70),random.randint(85,120),random.randint(25,45)))
        rgb=Image.blend(rgb,hue,0.25)
        l2=rgb.convert('RGBA'); l2.putalpha(l.getchannel('A'))
        im.alpha_composite(l2,(int(x-l2.width/2),int(y-l2.height/2)))
    return im
c1=canopy(1,n=2600); c2=canopy(2,shape='cone',n=2200)
atlas=Image.new('RGBA',(1024,512)); atlas.paste(c1,(0,0)); atlas.paste(c2,(512,0))
atlas.save(O+'tree_canopy.png')
C('Bark014').resize((256,512)).save(O+'bark.jpg',quality=85)

# ---------- glass + interiors for windows ----------
glass=C('Facade001').crop((0,0,300,300))
inter=C('Facade017') if os.path.isdir(A+'Facade017') else glass
def window(w,h,frame=(236,236,232)):
    g=glass.resize((w,h))
    g=ImageEnhance.Brightness(g).enhance(1.15)
    d=ImageDraw.Draw(g)
    f=max(3,w//18)
    d.rectangle((0,0,w-1,h-1),outline=frame,width=f)
    d.line((w//2,0,w//2,h),fill=frame,width=f)
    d.line((0,h*0.42,w,h*0.42),fill=frame,width=f)
    # reflection streak
    ov=Image.new('L',(w,h),0); od=ImageDraw.Draw(ov); od.polygon([(w*0.15,h),(w*0.45,h),(w*0.85,0),(w*0.55,0)],fill=40)
    g=Image.composite(Image.new('RGB',(w,h),(255,255,255)),g,ov)
    return g
door=Image.open(A+'Door001/Door001_1K-JPG_Color.jpg').convert('RGB'); dop=Image.open(A+'Door001/Door001_1K-JPG_Opacity.jpg').convert('L')
bb=dop.getbbox(); door=door.crop(bb); dop=dop.crop(bb)

PX=128  # px per metre
def house(wall, with_door, name):
    W,H=8*PX,6*PX
    im=tile(wall,(W,H))
    im=ImageEnhance.Brightness(im).enhance(1.0)
    d=ImageDraw.Draw(im)
    for floor in range(2):
        base=H-floor*3*PX
        for k,xc in enumerate([1.6,4.0,6.4]):
            if with_door and floor==0 and k==1:
                dw,dh=int(1.05*PX),int(2.2*PX)
                dd=door.resize((dw,dh)); im.paste(dd,(int(xc*PX-dw/2),base-dh),dop.resize((dw,dh)))
                d.rectangle((int(xc*PX-dw/2-10),base-dh-18,int(xc*PX+dw/2+10),base-dh-6),fill=(225,222,215))
                continue
            ww,wh=int(1.25*PX),int(1.45*PX)
            x0=int(xc*PX-ww/2); y0=base-int(0.95*PX)-wh
            # shadow
            sh=Image.new('L',(ww+4,wh+4),60)
            im.paste((40,40,40),(x0+4,y0+6,x0+ww+8,y0+wh+10),sh)
            im.paste(window(ww,wh),(x0,y0))
            d.rectangle((x0-8,y0+wh,x0+ww+8,y0+wh+12),fill=(230,228,222))
    # floor band + plinth
    d.rectangle((0,H-3*PX-8,W,H-3*PX+4),fill=(215,212,205))
    d.rectangle((0,H-int(0.35*PX),W,H),fill=(95,92,88))
    im.save(O+name+'.jpg',quality=86)
plaster=C('Plaster001'); brick=C('Bricks097').resize((512,256))
plaster=ImageEnhance.Color(plaster).enhance(1.0)
cream=Image.blend(plaster,Image.new('RGB',plaster.size,(226,208,170)),0.35)
house(cream,True,'house_plaster_front'); house(cream,False,'house_plaster_side')
house(brick,True,'house_brick_front'); house(brick,False,'house_brick_side')

# ---------- shopfront band: 8 m x 4.5 m ----------
def shop(name, fascia):
    W,H=8*PX,int(4.5*PX)
    im=Image.new('RGB',(W,H),(60,60,62)); d=ImageDraw.Draw(im)
    d.rectangle((0,0,W,int(1.0*PX)),fill=fascia)
    d.rectangle((0,int(1.0*PX)-10,W,int(1.0*PX)),fill=(30,30,30))
    # display windows with lit interior
    gh=int(3.2*PX)
    gl=Image.new('RGB',(W,gh),(38,40,44)); gd=ImageDraw.Draw(gl)
    # back wall glow + shelves and goods, blurred behind the glass
    for y in range(gh):
        v=int(40+70*(y/gh)); gd.line((0,y,W,y),fill=(v+30,v+18,v))
    for k in range(70):
        x=random.randint(0,W); y=random.randint(int(gh*0.25),gh-20); w=random.randint(20,90); h=random.randint(15,70)
        gd.rectangle((x,y,x+w,y+h),fill=random.choice([(200,170,120),(170,60,60),(60,90,160),(230,230,220),(90,140,90),(40,40,40)]))
    for y in (int(gh*0.45),int(gh*0.7)): gd.rectangle((0,y,W,y+6),fill=(30,30,30))
    gl=gl.filter(ImageFilter.GaussianBlur(5))
    gl=Image.blend(gl,glass.resize((W,gh)),0.25)
    im.paste(gl,(0,int(1.1*PX)))
    for x in range(0,W+1,int(2*PX)):
        d.rectangle((x-7,int(1.0*PX),x+7,H),fill=(40,40,42))
    d.rectangle((0,H-int(0.25*PX),W,H),fill=(70,70,72))
    # glass sheen
    ov=Image.new('L',(W,H),0); od=ImageDraw.Draw(ov)
    for x in range(0,W,int(2*PX)): od.polygon([(x+30,H),(x+90,H),(x+200,int(1.1*PX)),(x+140,int(1.1*PX))],fill=45)
    im=Image.composite(Image.new('RGB',(W,H),(255,255,255)),im,ov)
    im.save(O+name+'.jpg',quality=86)
shop('shop_a',(150,28,32)); shop('shop_b',(25,60,110)); shop('shop_c',(30,30,32)); shop('shop_d',(20,95,60))
print('ok')
