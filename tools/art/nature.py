"""每个像素的脾气：village/art/nature/<地方>.png
  R 接得住多少雪：树下少、小路少、开阔地多
  G 化得多快：石头边、路上、房前朝南快；树荫、背阴慢
  B 地势高低：低的先积水
深雪用的地面 village/art/nature/<地方>_deep.png：小路和踏石都埋住了
用法：python tools/art/nature.py"""
import json,sys,numpy as np
from pathlib import Path
from PIL import Image
from scipy import ndimage as nd
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1];sys.path[:0]=[str(HERE)]
import lake,snow,home,lane
A=ROOT/'village/art';O=A/'nature';O.mkdir(exist_ok=True);W,H=1280,720
def dist(paths):
    yy,xx=np.mgrid[0:H,0:W];pd=np.full((H,W),1e9)
    for q in paths:
        P=np.array(lake.L.chaikin(q,3,closed=False),float)
        for (x0,y0),(x1,y1) in zip(P,P[1:]):
            vx,vy=x1-x0,y1-y0;t=np.clip(((xx-x0)*vx+(yy-y0)*vy)/(vx*vx+vy*vy+1e-9),0,1);pd=np.minimum(pd,np.hypot(xx-x0-vx*t,(yy-y0-vy*t)*1.2))
    return pd
def bump(xx,yy,x,y,rx,ry): return np.clip(1-((xx-x)/rx)**2-((yy-y)/ry)**2,0,1)
def make(name,paths,seed,garden=None,wide=()):
    lay=json.loads((ROOT/f'village/regions/{name}/layout.json').read_text());g=np.asarray(Image.open(A/name/'ground.png').convert('RGBA')).astype(float);op=g[...,3]>127;c=g[...,:3];yy,xx=np.mgrid[0:H,0:W]
    n1,n2,n3=lake.noise(seed+2,120),lake.noise(seed,26),lake.noise(seed+1,9,1);n4=np.random.default_rng(seed).random((H//2+1,W//2+1)).repeat(2,0).repeat(2,1)[:H,:W]
    l=c@np.array([.3,.59,.11]);green=(c[...,1]>c[...,0]*1.04)&(c[...,1]>c[...,2]*1.02)&op;w=nd.gaussian_filter(green*1.,9)+1e-6;L=nd.gaussian_filter(np.where(green,l,0),9)/w;L=np.where(w>.05,L,120);shade=np.clip((100-L)/45,0,1)          # 原画里的树荫就是背阴
    pd=dist(paths);road=np.clip(1-(pd-9)/9,0,1);n5=lake.noise(seed+4,60);grain=(n3-.5)*.12+(n2-.5)*.30
    catch=.80+(n1-.5)*.30-shade*.16-road*.20+grain;road=np.maximum(road,np.clip(1-(dist(wide)-24)/9,0,1)) if wide else road;melt=.40+(n1-.5)*.30-shade*.30+road*.26+(n5-.5)*.46+(n2-.5)*.22+(n3-.5)*.09
    low=.55+(n2-.5)*.75+(n1-.5)*.75+(n3-.5)*.10-road*.16+shade*.05
    trees=[(230,420,70,20),(1046,566,40,12)] if name=='moon_lake' else [(*lay['oak'],70,20),(*lay['tree_small'],40,12)]
    for x,y,rx,ry in trees: b=bump(xx,yy,x,y-4,rx,ry);catch-=b*.40;melt+=b*.12;low+=b*.3
    for f in lay['flora']:
        if f[0] in('oak','tree_small','tree_blossom','bush_wide','hydrangea'): b=bump(xx,yy,f[1],f[2]-3,34,11);catch-=b*.30;low+=b*.2
    for r in lay['rocks']: b=bump(xx,yy,r[0],r[1]-3,30,13);melt+=b*.34;low+=b*.15                          # 石头晒热了，周围一圈先化
    if name=='lane':                                                                                    # 馆子的灶火一直烧着，墙根和窗下化得最快；棚子底下接不到雪
        x,y=lane.SHOP;q=np.abs(xx-x)<98;catch-=np.clip(1-np.abs(yy-y-3)/9,0,1)*q*.55;melt+=bump(xx,yy,x,y+12,150,46)*.34;x,y=lane.CANOPY;q=np.clip((1.12-((xx-x)/74)**2-((yy-y+18)/36)**2+(n3-.5)*.5+(n2-.5)*.3)/.55,0,1);q=q*q*(3-2*q);catch-=q*.75;low+=q*.9
    elif name=='yard':
        x,y=lay['cottage'];b=bump(xx,yy,x,y+6,170,46);melt+=b*.34;catch-=np.clip(1-np.abs(yy-y-3)/9,0,1)*(np.abs(xx-x)<136)*.55;low+=np.clip(1-np.abs(yy-y-3)/9,0,1)*(np.abs(xx-x)<136)*.2      # 屋檐底下接不到雪；房前朝南，化得最快
        melt-=bump(xx,yy,x,y-150,190,70)*.25;x0,y0,x1,y1=garden;q=(xx>x0-4)&(xx<x1+4)&(yy>y0-2)&(yy<y1+2);melt[q]+=.14;catch[q]-=.08;fur=((yy-408+12)%30>=20);low[q&fur]-=.24;low[q&~fur]+=.35;wx,wy=lay['well'];low+=bump(xx,yy,wx,wy,44,18)*.3
    else:
        dw=nd.distance_transform_edt(op);catch-=np.clip(1-dw/7,0,1)*.28;melt+=np.clip(1-dw/16,0,1)*.10;low+=np.clip(1-dw/22,0,1)*.5
    if name=='moon_lake':                                                                               # 渔夫的屋檐底下接不到雪，门前化得快
        x,y=lake.HUT;q=(np.abs(xx-x)<84);catch-=np.clip(1-np.abs(yy-y-3)/8,0,1)*q*.5;melt+=bump(xx,yy,x,y+8,110,34)*.28
    if name=='moon_lake':                                                                               # 湖边：最低的一成多真的低下去，下雨才积得住
        v=np.sort(low[op]);low=np.interp(np.searchsorted(v,low)/len(v),[0,.13,.30,1],[.05,.30,.50,1.])
    low=np.where(op,low,1.)                                                                             # 湖面不算地，不积水
    o=np.dstack([np.clip(v,0,1)*255 for v in(catch,melt,low)]+[np.full((H,W),255.)]);Image.fromarray(o.round().astype(np.uint8)).save(O/f'{name}.png');print(name,'接雪 %.2f 化雪 %.2f 地势 %.2f'%tuple(np.clip(v,0,1)[op].mean() for v in(catch,melt,low)))
    snow.ground(A/name/'ground.png',O/f'{name}_deep.png',{'moon_lake':41,'yard':43,'lane':47}[name],[],garden=None)
def snowy(a):
    """哪些格子是雪：很亮，或者发蓝的雪影"""
    c=a[...,:3].astype(float);r,g,b=c[...,0],c[...,1],c[...,2];l=c@np.array([.3,.59,.11]);return (a[...,3]>127)&((l>168)&(b>=r-6)|(b>r+14)&(b>g+2)&(l>112)|(b>r+40)&(l>96))
def bare(src,out,drop=False,leaf=False):
    """把雪拿掉以后的冬天：雪底下是什么，就用旁边没雪的颜色补上；drop=真的话，细枝上的雪直接去掉"""
    a=np.asarray(Image.open(src).convert('RGBA')).astype(int);k=snowy(a);op=a[...,3]>127;o=a.copy();core=op&~k&(a[...,:3].sum(2)>120);
    if leaf: core&=(a[...,1]>a[...,0]*1.2)&(a[...,1]>a[...,2]*1.1)
    _,ix=nd.distance_transform_edt(~core,return_indices=True);d=nd.distance_transform_edt(~core);f=a[ix[0],ix[1],:3]
    n=np.random.default_rng(3).random(k.shape);o[k,:3]=np.clip(f[k]*np.where(n[k]>.5,1.,.86)[:,None],0,255)
    if drop: gone=k&(d>1.5);o[gone]=0;e=o[...,3]>0;lone=e&(a[...,:3].sum(2)<=120)&~nd.binary_dilation(core,np.ones((3,3)));o[lone]=0;red=(o[...,0]>o[...,1]*2.2)&(o[...,0]>120);far=red&(nd.distance_transform_edt(~(core&~red))>3);o[far]=0;l_,n_=nd.label(o[...,3]>0,np.ones((3,3)));z=nd.sum(o[...,3]>0,l_,range(1,n_+1));o[np.isin(l_,1+np.where(z<14)[0])]=0
    Image.fromarray(o.astype(np.uint8)).save(out)
def bares():
    B=O/'bare';B.mkdir(exist_ok=True);m,y=snow.ML,snow.YD
    for n in ['oak','tree_small','bush_wide']:                                                # 常青树：还是夏天那棵，叶子深了、暗了
        a=np.asarray(Image.open(A/f'moon_lake/{n}.png').convert('RGBA')).astype(float);c=a[...,:3];l=c@np.array([.3,.59,.11]);q=(a[...,3]>127)&((c[...,1]>c[...,0]*1.04)&(c[...,1]>c[...,2]*1.0)|(c[...,2]>c[...,0]*1.5)&(l>30));t=np.clip((l-20)/170,0,1);R=np.array([(10,30,44),(16,58,66),(32,88,86),(66,122,98),(104,150,112)],float);u=t*4;i=np.minimum(u.astype(int),3);f=(u-i)[...,None];v=R[i]*(1-f)+R[i+1]*f;c[q]=v[q];Image.fromarray(a.clip(0,255).astype(np.uint8)).save(B/f'{n}.png')
    bare(m/'hydrangea.png',B/'hydrangea.png',leaf=True)
    bare(m/'tree_blossom.png',B/'tree_blossom.png',True)
    for n in ['rock_big','rock_mid','rock_round','stone_0','stone_1','stone_2','stone_3']:                     # 石头：苔藓暗下去
        a=np.asarray(Image.open(A/f'moon_lake/{n}.png').convert('RGBA')).astype(float);dull(a);Image.fromarray(a.clip(0,255).astype(np.uint8)).save(B/f'{n}.png')
    for n in ['reeds_0','reeds_1','reeds_2','reeds_3','tallgrass','fern_0','fern_1']: snow.cap(n,A/f'moon_lake/{n}.png',B/f'{n}.png',0,straw=True)
    for n in ['log','stump']: a=np.asarray(Image.open(A/f'moon_lake/{n}.png').convert('RGBA')).astype(float);dull(a);Image.fromarray(a.clip(0,255).astype(np.uint8)).save(B/f'{n}.png')
    for n in ['well','mailbox','woodpile','barrel','fence_h','clothesline','sign','scarecrow','pumpkins','basket','pot']: a=np.asarray(Image.open(A/f'yard/{n}.png').convert('RGBA')).astype(float);dull(a,.62 if n in('clothesline','scarecrow') else 0);Image.fromarray(a.clip(0,255).astype(np.uint8)).save(B/f'{n}.png')
    bare(m/'fir.png',B/'fir.png')
    for n in ['drygrass','seedling']: bare(m/f'{n}.png',B/f'{n}.png',True)
    for n in ['drift_small','drift_wide']: Image.new('RGBA',Image.open(m/f'{n}.png').size).save(B/f'{n}.png')             # 雪包：没雪就什么都没有
    # 小屋：屋顶用夏天的瓦（苔藓变暗），墙和门口用冬天那张去掉雪
    s=np.asarray(Image.open(A/'yard/cottage.png').convert('RGBA')).astype(float).copy();dull(s);bare(y/'cottage.png',B/'cottage.png');w=np.asarray(Image.open(B/'cottage.png')).astype(float);h=s.shape[0];yy,xx=np.mgrid[0:h,0:s.shape[1]];gable=(np.abs(xx-131)<(yy-62)*.98)&(yy>62)&(yy<124);q=(yy>=124)|gable&(np.abs(xx-131)<(yy-74)*.98);k=snowy(np.asarray(Image.open(y/'cottage.png').convert('RGBA')).astype(int));w=np.where(k[...,None],s,w);s[q]=w[q];Image.fromarray(s.astype(np.uint8)).save(B/'cottage.png');print('冬天没雪的样子好了')
def dull(a,top=0):
    """绿叶、苔藓、花都收成冬天的暗橄榄色"""
    c=a[...,:3];r,g,b=c[...,0],c[...,1],c[...,2];l=c@np.array([.3,.59,.11]);y=np.arange(a.shape[0])[:,None]>=a.shape[0]*top;q=(a[...,3]>127)&y&((g>r*1.04)&(g>b*1.02)|(r>150)&(b>g*1.05)&(l>70)|(b>r*1.04)&(b>g*1.15)&(l>74)&(r>g*1.1)|(l>205)&(np.ptp(c,2)<70)&(top>0)|(l>205)&(np.ptp(c,2)<60)&nd.binary_dilation((g>r*1.04)&(g>b*1.02),np.ones((5,5))))
    t=np.clip(l/200,0,1)[...,None];v=(1-t)*np.array([34,40,46])+t*np.array([176,166,112]);c[q]=v[q]
if __name__=='__main__': make('moon_lake',[lake.L.PATH]+lake.TRAILS,61);make('yard',home.PATHS,71,home.GARDEN);make('lane',lane.PATHS,81,wide=[lane.ROAD,[(590,450),(990,450)]]);bares()
