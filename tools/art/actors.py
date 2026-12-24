"""两个人的动画表：64×80 一格，6 列 8 行，脚底中点在 (32, 78)。
行：0 正面走 1 背面走 2 侧面走（各 4 帧）3 站着呼吸（正正背背侧侧）4 坐着、慢慢靠过去 5 靠着 6 干活（蹲 正背侧，浇水 正背侧）7 坐在地上"""
import sys,numpy as np
from pathlib import Path
from PIL import Image
sys.path.insert(0,str(Path(__file__).resolve().parent));import cut
ROOT=Path(__file__).resolve().parents[2];CW,CH,FX,FY=64,80,32,78
def head_x(im,h=20): a=np.asarray(im)[:h,:,3]>0;x=np.where(a.any(0))[0];return (x[0]+x[-1]+1)/2
def rehead(im,donor,h):
    """脸只用一张：走路时五官不闪。h 是头的高度（到下巴）"""
    out=im.copy();dx=round(head_x(im)-head_x(donor));a=np.asarray(out).copy();a[:h]=0;out=Image.fromarray(a);big=Image.new('RGBA',(im.width+12,im.height));big.paste(out,(6,0));hd=donor.crop((0,0,donor.width,h));big.alpha_composite(hd,(max(0,6+dx),0));return big
def breathe(im,cutrow):
    """上半身往下沉一像素，脚不动"""
    out=Image.new('RGBA',im.size);out.paste(im.crop((0,cutrow,im.width,im.height)),(0,cutrow));top=im.crop((0,0,im.width,cutrow-1));out.alpha_composite(top,(0,1));return out
def build(sheet,out,rows,p,sp,lp,wp,h,toward):
    a,m,R=cut.pieces(sheet,gap=4);b,n,Q=cut.pieces('poses',gap=4);g=lambda r,c,q=p:cut.piece(a,m,R[r][c],q,colors=30,tame=False);w=lambda r,c,q=wp:cut.piece(b,n,Q[r][c],q,colors=30,tame=False)
    S=Image.new('RGBA',(CW*6,CH*8))
    def put(im,r,c,fx=None,fy=FY):
        x=c*CW+FX-round(im.width/2 if fx is None else fx);t=Image.new('RGBA',S.size);t.paste(im,(x,r*CH+fy-im.height));S.alpha_composite(t)
    idle=[g(3,0),g(3,1),g(3,2)];side=g(2,1)
    for c in range(4):
        f=rehead(g(0,c),idle[0],h);put(f,0,c,head_x(f));k=g(1,c);put(k,1,c,head_x(k));q=rehead(g(2,c),side,h);put(q,2,c,head_x(q)-(0 if sheet=='hero' else 1))
    sid=rehead(idle[2],side,h)
    for i,im in enumerate([idle[0],idle[1],sid]):
        x=head_x(im);put(im,3,2*i,x);put(breathe(im,im.height-16),3,2*i+1,x)
    s=g(3,3,sp);l=w(rows[1],2,lp);Y=64
    for c,(im,dx,dy) in enumerate([(s,0,0),(s,0,1),(s,0,1),(s,toward,1),(l,0,1),(l,0,1)]): put(im,4,c,im.width/2-dx,Y+dy)
    put(l,5,0,l.width/2,Y+1);put(l,5,1,l.width/2,Y+2)
    for c in range(3): im=w(rows[0],c);put(im,6,c)
    can=[w(rows[1],0),w(rows[1],1),w(rows[0],3)]
    for c,im in enumerate(can): put(im,6,3+c,head_x(im))
    im=w(rows[1],3);put(im,7,0)
    S.save(ROOT/f'village/art/actors/{out}.png');return S
A=build('hero','hero',(0,2),3.28,3.93,3.93,3.24,24,1);B=build('heroine','moon',(1,3),4.02,5.0,4.07,3.24,25,-1)
W=Image.new('RGBA',(CW*12,CH*8),(98,150,84,255));W.alpha_composite(A,(0,0));W.alpha_composite(B,(CW*6,0));W.resize((W.width*2,W.height*2),0).convert('RGB').save('/private/tmp/claude-501/exam/prof/actors.png')
