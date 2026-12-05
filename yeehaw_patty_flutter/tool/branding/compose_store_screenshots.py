"""Frames raw game captures into the store screenshots.

Usage: python3 tool/branding/compose_store_screenshots.py <raw_dir>

<raw_dir> holds captures named <scene>_<ios|android>_<seconds>.png, taken
from a web build made with --dart-define=YP_DEMO=url and opened at
?demo=<scene> in a 430x932 (iOS) or 360x640 (Android) viewport at 3x.
Run from the app folder; writes store/screenshots/{ios,android}/.
"""
import sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
R=sys.argv[1].rstrip('/')+'/'
OUT='store/screenshots/'
FONT='assets/fonts/Rye-Regular.ttf'
shots=[
 ('01_hook','SHE ASKED FOR\nNO PICKLES.','action_ios_34','action_android_34'),
 ('02_unclog','TAP FAST\nTO UNCLOG.','clog_ios_34','clog_android_34'),
 ('03_ranch','WIPE THE RANCH.\nDODGE THE SALAD.','ranch_ios_40','ranch_android_28'),
 ('04_bosses','SURVIVE THE\nDRIVE-THRU BOSSES.','customer_ios_36','customer_android_36'),
 ('05_receipt','EARN YOUR\nDEATH RECEIPT.','receipt_ios_34','receipt_android_34'),
]
def bg(w,h):
    top=(58,22,10); mid=(150,48,18); bot=(30,12,6)
    im=Image.new('RGB',(w,h)); d=ImageDraw.Draw(im)
    for y in range(h):
        t=y/h
        if t<0.5: a,b,k=top,mid,t/0.5
        else: a,b,k=mid,bot,(t-0.5)/0.5
        d.line([(0,y),(w,y)],fill=tuple(int(a[i]+(b[i]-a[i])*k) for i in range(3)))
    return im
def compose(caption, src, W, H, out):
    im=bg(W,H); d=ImageDraw.Draw(im)
    band=int(H*0.2)
    size=int(W*0.085)
    font=ImageFont.truetype(FONT,size)
    while True:
        bb=d.multiline_textbbox((0,0),caption,font=font,align='center',spacing=size*0.15)
        if bb[2]-bb[0] <= W*0.9: break
        size-=4; font=ImageFont.truetype(FONT,size)
    tw,th=bb[2]-bb[0],bb[3]-bb[1]
    x=(W-tw)/2-bb[0]; y=(band-th)/2-bb[1]+H*0.012
    d.multiline_text((x+5,y+6),caption,font=font,fill=(20,8,2),align='center',spacing=size*0.15)
    d.multiline_text((x,y),caption,font=font,fill=(255,214,120),align='center',spacing=size*0.15)
    shot=Image.open(R+src+'.png').convert('RGB')
    avail_h=H-band-int(H*0.03); sw=int(shot.width*avail_h/shot.height)
    if sw>W*0.9: sw=int(W*0.9); avail_h=int(shot.height*sw/shot.width)
    shot=shot.resize((sw,avail_h),Image.LANCZOS)
    r=int(W*0.05)
    mask=Image.new('L',shot.size,0); ImageDraw.Draw(mask).rounded_rectangle((0,0,sw,avail_h),r,fill=255)
    sx=(W-sw)//2; sy=band
    shadow=Image.new('L',(W,H),0); ImageDraw.Draw(shadow).rounded_rectangle((sx+10,sy+18,sx+sw+10,sy+avail_h+18),r,fill=170)
    shadow=shadow.filter(ImageFilter.GaussianBlur(24))
    im.paste((0,0,0),(0,0),shadow)
    border=Image.new('RGB',(sw+16,avail_h+16),(255,204,77))
    bm=Image.new('L',border.size,0); ImageDraw.Draw(bm).rounded_rectangle((0,0,sw+16,avail_h+16),r+8,fill=255)
    im.paste(border,(sx-8,sy-8),bm)
    im.paste(shot,(sx,sy),mask)
    im.save(out,optimize=True)
for name,cap,ios,andr in shots:
    compose(cap,ios,1290,2796,OUT+f'ios/{name}.png')
    compose(cap,andr,1080,1920,OUT+f'android/{name}.png')
print('ok')
