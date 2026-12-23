# Малює іконку додатку (за ескізом Ігоря для Vymova): python3 tools/icon/draw_icon.py
import math
from PIL import Image, ImageDraw
# Кольори Vymova ZH: червоний із золотом.
BG=(92,14,18); HL=(214,52,44); HD=(150,28,30); RED=(255,205,84)
BR=(255,214,102); BY=(255,240,205); BB=(255,170,70)
# original coords (136x147)
hexes=[((68,25),HL),((26,48),HL),((110,48),HL),((26,100),HD),((110,100),HD),((68,123),RED)]
cols=[25,42,59,76,93,110]; rows=[28,36,44,53,61,69,78,86,95,104,112,120]
grid={0:{2:'R'},1:{2:'R'},2:{2:'R',3:'R',5:'R'},3:{0:'Y',2:'Y',3:'Y',5:'Y'},
      4:{0:'Y',1:'Y',2:'Y',3:'Y',5:'Y'},5:{c:'Y' for c in range(6)},
      6:{c:'B' for c in range(6)},7:{c:'B' for c in range(6)},8:{0:'B',2:'B',3:'B',5:'B'},
      9:{0:'Y',2:'Y',3:'Y',5:'Y'},10:{2:'Y',3:'Y'},11:{2:'Y'}}
CMAP={'R':BR,'Y':BY,'B':BB}
def art(size, frac, bg=True):
    S=size*4; im=Image.new('RGBA',(S,S),BG+(255,) if bg else (0,0,0,0)); d=ImageDraw.Draw(im)
    s=S*frac/147; ox=S/2-68*s; oy=S/2-73.5*s
    P=lambda x,y:(ox+x*s,oy+y*s)
    R=24.6*s; ky=1.1
    for (cx,cy),col in hexes:
        X,Y=P(cx,cy)
        d.polygon([(X+R*math.cos(math.radians(a)),Y+R*ky*math.sin(math.radians(a))) for a in range(0,360,60)],fill=col)
    for r,row in grid.items():
        for c,k in row.items():
            X,Y=P(cols[c],rows[r]); w=6*s; h=2.6*s
            d.rounded_rectangle([X-w,Y-h,X+w,Y+h],radius=0.8*s,fill=CMAP[k],outline=BG,width=max(1,int(0.5*s)))
    return im.resize((size,size),Image.LANCZOS)
if __name__=='__main__':
    import os
    here=os.path.dirname(os.path.abspath(__file__))
    R=os.path.join(here,'../../android/app/src/main/res')
    for d,n in [('mdpi',48),('hdpi',72),('xhdpi',96),('xxhdpi',144),('xxxhdpi',192)]:
        art(n,0.94).convert('RGB').save(f'{R}/mipmap-{d}/ic_launcher.png')
    for d,n in [('mdpi',108),('hdpi',162),('xhdpi',216),('xxhdpi',324),('xxxhdpi',432)]:
        art(n,0.62,bg=False).save(f'{R}/mipmap-{d}/ic_launcher_foreground.png')
    art(512,0.94).convert('RGB').save(f'{here}/play_512.png')
