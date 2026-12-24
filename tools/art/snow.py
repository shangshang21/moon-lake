"""雪天那一套：树、小屋、雪人这些由图像模型照着夏天的原稿改画，这里还原到格子上；
其余的摆设和整块地面由脚本铺雪。输出 village/art/snow/，文件名和夏天的一一对应。
用法：python tools/art/snow.py [sheets|caps|ground|all]"""
import json,sys,numpy as np
from pathlib import Path
from PIL import Image
from scipy import ndimage as nd
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1];sys.path[:0]=[str(HERE)]
import cut,lake
A=ROOT/'village/art';O=A/'snow';ML,YD=O/'moon_lake',O/'yard'
for d in (ML,YD): d.mkdir(parents=True,exist_ok=True)
SNOW=np.array([(250,252,255),(226,235,252),(192,206,242),(150,164,216)])
C={}
def fit(sheet,row,col,out,width=None,like=None,colors=36):
    """切一件，格子大小按目标宽度倒推，这样和夏天那张一样大"""
    if sheet not in C: C[sheet]=cut.pieces(sheet)
    a,m,R=C[sheet];b=R[row][col];w=width or Image.open(like).width;z=(b[2]-b[0])/w;z=max(z,(b[3]-b[1])/Image.open(like).height) if like else z;im=cut.piece(a,m,b,z,colors=colors,tame=False)
    if like: im=paste_like(im,like)                       # 和夏天那张一样大、脚底对齐，两张才能逐格混着用
    if out: im.save(out)
    print(Path(out).stem if out else '-',im.size,'夏天',Image.open(like).size if like else '',end='；');return im
def paste_like(im,like):
    """对齐到夏天那张的底边中点，大小也裁成一样，发光贴图和碰撞才不用改"""
    W,H=Image.open(like).size;o=Image.new('RGBA',(W,H));o.paste(im,((W-im.width)//2,H-im.height));return o
def sheets():
    fit('w_oak',0,0,ML/'oak.png',like=A/'moon_lake/oak.png',colors=40)
    for r,c,n in [(0,0,'tree_small'),(0,1,'tree_blossom'),(1,0,'bush_wide'),(1,1,'hydrangea')]: fit('w_trees2',r,c,ML/f'{n}.png',like=A/f'moon_lake/{n}.png')
    print()
def glow(im,pick):
    """把会亮的像素单独拿出来，再往外晕一圈"""
    a=np.asarray(im).astype(int);k=pick(a)&(a[...,3]>0);o=np.zeros_like(a).astype(np.uint8);o[k]=np.c_[np.clip(a[k][:,:3]*1.12+18,0,255),np.full(k.sum(),255)]
    e=nd.binary_dilation(k,nd.generate_binary_structure(2,1))&~k&(a[...,3]>0);o[e]=np.c_[np.clip(a[e][:,:3]*.55+np.array([116,76,26]),0,255),np.full(e.sum(),255)];return Image.fromarray(o)
def cap(name,src,out,depth=3,straw=False,leaves=1.,cool=False):
    """落雪：最外一圈描边留着，露天的上沿往下盖几格雪。
    leaves：从这个高度往下（0 是顶），绿叶、苔藓和花改成“上面是雪、底下是深青的叶子”；1 表示不改"""
    a=np.asarray(Image.open(src).convert('RGBA')).astype(int);h,w=a.shape[:2];o=a.copy();op=a[...,3]>127;rng=np.random.default_rng(len(name)*97+w)
    c=a[...,:3].astype(float);r,g,b=c[...,0],c[...,1],c[...,2];l=c@np.array([.3,.59,.11])
    if straw:                                             # 草和苇子冬天是干的，花也谢了
        fl=(l>205)&(np.ptp(c,2)<90)|(r>190)&(g>140)&(b<120)&(name=='tallgrass');c=np.where(fl[...,None],np.array([214,170,108.]),c);l=c@np.array([.3,.59,.11])
        q=(g>r*1.02)&(g>b);t=np.clip(l/190,0,1)[...,None];dry=(1-t)*np.array([74,52,62])+t*np.array([232,190,122]);o[...,:3]=np.where(q[...,None],dry,c)
    if leaves<1:
        yy=np.arange(h)[:,None]>=h*leaves
        if name=='clothesline': yy=yy&(np.abs(np.arange(w)/w-.485)>.24)                       # 中间是晾着的床单
        q=op&yy&((g>r*1.06)&(g>b*1.02)|(b>r*1.02)&(b>g*1.12)&(l>70)&(r>g*1.05)|(l>205)&(np.ptp(c,2)<70)|(r>200)&(b>g*1.02)&(r>g*1.5));q=nd.binary_closing(q,np.ones((3,3)))&op&yy&(l>26)
        up=np.vstack([q[:1]*False,q[:-1]]);o[q,:3]=np.where((l[q]>104)[:,None],SNOW[1],np.where((l[q]>78)[:,None],SNOW[2],np.where((l[q]>52)[:,None],(38,96,100),(20,56,72))));o[q&(l>140),:3]=SNOW[0]
    if cool: k=op&(np.ptp(o[...,:3],2)<90)&(o[...,2]>o[...,1]);m=o[...,:3].mean(2,keepdims=True);o[...,:3]=np.where(k[...,None],m+(o[...,:3]-m)*.62+np.array([-4,4,8]),o[...,:3])
    d=np.round(depth*(.6+.8*np.convolve(np.pad(np.repeat(rng.random(w//3+2),3)[:w],2,'edge'),np.ones(5)/5,'valid'))).astype(int)
    for x in range(w):
        y=0
        while y<h:
            if op[y,x] and (y==0 or not op[y-1,x]):
                gap=y-max([q for q in range(y) if op[q,x]],default=-99);n=0                    # 上面要有足够的空才算露天
                while y+n<h and op[y+n,x]: n+=1
                if depth and gap>5 and n>3:
                    t=1 if l[y,x]<70 else 0;k=min(max(1,d[x]),n-2-t)
                    if t: o[y,x,:3]=(92,100,150)
                    for j in range(k): o[y+t+j,x,:3]=SNOW[0] if j<max(1,k*.55) else (SNOW[1] if j<k-1 or k<3 else SNOW[2])
                y+=n
            else: y+=1
    Image.fromarray(o.clip(0,255).astype(np.uint8)).save(out)
def caps():
    m,y=A/'moon_lake',A/'yard'
    for n,d in [('rock_big',9),('rock_mid',7),('rock_round',6),('rock_small',4),('stone_0',5),('stone_1',4),('stone_2',3),('stone_3',3)]: cap(n,m/f'{n}.png',ML/f'{n}.png',d,leaves=0,cool=True)
    for n,d,k in [('bench',4,1),('log',5,0),('stump',4,.12),('lantern',4,1)]: cap(n,m/f'{n}.png',ML/f'{n}.png',d,leaves=k)
    for n in ['reeds_0','reeds_1','reeds_2','reeds_3','tallgrass','fern_0','fern_1']: cap(n,m/f'{n}.png',ML/f'{n}.png',2,straw=True)
    for n,d,k in [('well',6,0),('mailbox',4,.6),('woodpile',6,.5),('barrel',4,.6),('fence_h',3,.55),('fence_post',3,.6),('clothesline',2,.62),('sign',4,.6),('scarecrow',2,.68),('pumpkins',4,0),('basket',3,.7),('pot',3,0)]: cap(n,y/f'{n}.png',YD/f'{n}.png',d,leaves=k)
    # 栈桥：中间常有人走，雪只剩两边和板缝里一点；扶手顶上积得厚
    a=np.asarray(Image.open(m/'pier.png').convert('RGBA')).astype(int).copy();h,w=a.shape[:2];yy,xx=np.mgrid[0:h,0:w];n=lake.noise(31,9)[:h,:w];mid=np.abs(xx-(w-1)/2)/(w/2);lum=a[...,:3].sum(2);wood=(a[...,3]>0)&(lum>190)
    k=wood&(mid<.68)&(mid+(n-.5)*.75>.60);a[k,:3]=SNOW[0];e=k&~np.vstack([k[1:],k[:1]*False]);a[e,:3]=SNOW[2]
    rail=wood&(mid>.72)&(mid<.93)&(np.abs(xx-(w-1)/2)<w/2-5)&(n>.40);a[rail,:3]=SNOW[0];Image.fromarray(a.astype(np.uint8)).save(ML/'pier.png');print('积雪好了')
def tiles():
    a=cut.sheet('w_ground');n=a.width//2;p=n/156;o={}
    for k,(i,j) in dict(snow=(0,0),shade=(1,0),path=(0,1),ice=(1,1)).items():
        q=np.asarray(a.crop((i*n,j*n,i*n+n,j*n+n))).astype(int);t=np.zeros((156,156,3),int)
        for y in range(156):
            for x in range(156): t[y,x]=np.median(q[int(y*p)+1:int(y*p+p),int(x*p)+1:int(x*p+p)].reshape(-1,3),0)
        t=t-(nd.gaussian_filter(t.astype(float),(30,30,0),mode='wrap')-t.mean((0,1)));o[k]=np.asarray(Image.fromarray(t.clip(0,255).astype(np.uint8)).quantize(9,method=Image.MEDIANCUT,kmeans=2,dither=0).convert('RGB')).astype(int)
    Image.fromarray(o['ice'].astype(np.uint8)).save(ML/'ice.png');return o
def big(m,n):
    """只留大块，碎点丢掉；大块里的小洞也补上"""
    for v in (0,1):
        q=m if v==0 else ~m;l,k=nd.label(q);z=nd.sum(q,l,range(1,k+1));m=np.isin(l,1+np.where(z>=n)[0]) if v==0 else ~np.isin(l,1+np.where(z>=n)[0])
    return m
def ground(src,out,seed,paths,stones=True,garden=None,tracks=()):
    a=np.asarray(Image.open(src).convert('RGBA')).astype(int);H,W=a.shape[:2];c=a[...,:3].astype(float);op=a[...,3]>127;r,g,b=c[...,0],c[...,1],c[...,2];l=c@np.array([.3,.59,.11]);T=tiles();yy,xx=np.mgrid[0:H,0:W];tile=lambda n:T[n][yy%156,xx%156].astype(float)
    n1,n2,n3=lake.noise(seed+2,120),lake.noise(seed,26),lake.noise(seed+1,9,1);green=(g>r*1.04)&(g>b*1.02);dirt=op&(r>g*1.22)&(r>b*1.1)
    w=nd.gaussian_filter(np.where(green&op,1.,0),7)+1e-6;L=nd.gaussian_filter(np.where(green&op,l,0),7)/w;L=np.where(w>.05,L,120)                 # 原来哪里亮、哪里是树荫
    S=tile('snow');D=tile('shade');m=S.mean((0,1));S=m+(S-m)*np.where((S.mean(2)<m.mean()-2)[...,None],.45,.9);D=D.mean((0,1))+(D-D.mean((0,1)))*.7
    dark=big(L<90+(n2-.5)*30+(n3-.5)*14,420);out_=np.where(dark[...,None],D,S);deep=big(L<54+(n3-.5)*8,200);out_[deep]*=np.array([.82,.86,.95])
    # 风吹出来的雪纹：顺着地势一道道，很淡，背风那一侧深一点
    q=lake.noise(seed+5,11);long_=q[yy,(xx/7).astype(int)]*.62+q[yy,(xx/3).astype(int)+300]*.38;v=long_>.64;v=big(v,60);out_[v]*=np.array([.955,.965,.99]);e=v&~np.vstack([v[:1]*False,v[:-1]])&~dark;out_[e]=SNOW[0]
    # 小路：比夏天宽一点，是踩实了的雪
    pd=np.full((H,W),1e9)
    for q in list(paths)+list(tracks):
        P=np.array(lake.L.chaikin(q,3,closed=False),float)
        for (x0,y0),(x1,y1) in zip(P,P[1:]):
            vx,vy=x1-x0,y1-y0;t=np.clip(((xx-x0)*vx+(yy-y0)*vy)/(vx*vx+vy*vy+1e-9),0,1);pd=np.minimum(pd,np.hypot(xx-x0-vx*t,(yy-y0-vy*t)*1.2))
    pe=pd+(n2-.5)*9+(n3-.5)*6;p=(pe<15)&op;Q=tile('path');out_[p]=Q[p]*np.array([1.03,1.03,1.02]);dn=lambda q,k=1:np.vstack([q[:1].repeat(k,0),q[:-k]]);out_[p&dn(~p)]=SNOW[3];out_[p&dn(~p,2)&~dn(~p)]=SNOW[2];rim=~p&op&(pe<17.5);out_[rim]=SNOW[0]
    st=sorted((HERE/'stones').glob('*.png'));rng=np.random.default_rng(seed);im=[np.asarray(Image.open(f).convert('RGBA')).astype(int) for f in st]
    for q in paths:                                        # 踏石：石面扫过，上沿还压着雪
        P=np.array(lake.L.chaikin(q,3,closed=False),float);d=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))];t=14;k=0;last=-1
        while t<d[-1]-8:
            i=min(len(P)-2,int(np.searchsorted(d,t))-1);u=(t-d[i])/(d[i+1]-d[i]+1e-9);x,y=P[i]+(P[i+1]-P[i])*u;e=P[i+1]-P[i];e=e/np.hypot(*e);sd=(1 if k%2 else -1)*rng.uniform(2,6);x-=e[1]*sd;y+=e[0]*sd*.7;z=int(rng.integers(len(im)));z=(z+1)%len(im) if z==last else z;last=z;g_=im[z];h,ww=g_.shape[:2];X,Y=int(x-ww/2),int(y-h/2);k+=1;wob=rng.random(ww//4+2).repeat(4)[:ww]
            for a_ in range(h+2):
                for b_ in range(ww):
                    if not(0<=Y+a_<H and 0<=X+b_<W): continue
                    if a_<h and g_[a_,b_,3]:
                        c_=g_[a_,b_,:3];gr=c_[1]>c_[0]*1.06;top=a_<h*.26+wob[b_]*3
                        out_[Y+a_,X+b_]=SNOW[0] if top else SNOW[2] if gr else c_*np.array([.98,1.0,1.1])
                        if not top and not gr and a_<h*.26+wob[b_]*3+1: out_[Y+a_,X+b_]=SNOW[2]
                    elif a_>=2 and g_[min(h-1,a_-2),b_,3] and a_>h*.4: out_[Y+a_,X+b_]*=.80
            t+=rng.uniform(21,28)*(.75+ww/80)
    if garden:                                             # 菜地扫过雪：每条垄顶上留一线白，走道是踩实的雪
        x0,y0,x1,y1=garden;q=np.zeros((H,W),bool);q[y0-10:y1+10,x0-12:x1+12]=True;q&=np.maximum(np.maximum(x0-4-xx,xx-x1-4),np.maximum(y0-2-yy,yy-y1-2))+(n3-.5)*10<0;out_[q]=Q[q]
        for k in range(5):
            cy=408+30*k;ridge=q&(yy>=cy-12)&(yy<cy+8)&(xx>x0+4+(n3-.5)*9)&(xx<x1-6-(n3-.5)*9);out_[ridge]=c[ridge]*np.array([.90,.92,1.05]);z=ridge&((yy-cy+12)<1.5+n3*7+(n2-.5)*5);out_[z]=SNOW[0];zz=z&~np.vstack([z[1:],z[:1]*False]);out_[zz]=SNOW[2]
        e=q&dn(~q);out_[e]=SNOW[3]
    if (~op).any():                                        # 岸：雪在水边断成一道小坎，坎下是蓝影
        wat=~op;up=lambda q,k=1:np.vstack([q[k:],q[-1:].repeat(k,0)]);near=op&nd.binary_dilation(wat,np.ones((3,3)));near2=op&nd.binary_dilation(wat,np.ones((5,5)))&~near;out_[near2]=SNOW[0];out_[near]=SNOW[2];out_[op&up(wat)]=SNOW[3]
        bank=big(dirt&(yy<330),60);out_[bank&~near]=c[bank&~near]*np.array([.86,.88,1.0]);lip=bank&~np.vstack([bank[:1]*False,bank[:-1]]);out_[lip]=SNOW[1]
    o=np.dstack([out_.clip(0,255),a[...,3]]).astype(np.uint8);Image.fromarray(o).save(out);print(out.name,'地面好了')
def grounds():
    ground(A/'moon_lake/ground.png',ML/'ground.png',41,[lake.L.PATH]+lake.TRAILS);import home;ground(A/'yard/ground.png',YD/'ground.png',43,home.PATHS,garden=home.GARDEN);import lane;ground(A/'lane/ground.png',O/'lane/ground.png',47,lane.PATHS,tracks=lane.TRACKS)
def house():
    like=A/'yard/cottage.png';im=fit('w_house',0,0,None,like=like,colors=96);o=paste_like(im,like);o.save(YD/'cottage.png');print()
    # 窗光：和夏天同一套规则，按雪屋自己的窗格来
    import math
    a=np.asarray(o).astype(int);hh,hw=a.shape[:2];lit=np.zeros_like(a).astype(np.uint8);r,g,b=a[...,0],a[...,1],a[...,2]
    for x0,x1,y0,y1 in [(.24,.385,.63,.775),(.745,.88,.63,.775),(.445,.56,.36,.50),(.445,.492,.655,.745)]:
        X0,X1,Y0,Y1=int(x0*hw),int(x1*hw),int(y0*hh),int(y1*hh);q=np.zeros((hh,hw),bool);q[Y0:Y1,X0:X1]=True;q&=(b>=r-4)&(b>=g-14)&(a[...,3]>0)&(a[...,:3].sum(2)>90)&(a[...,:3].sum(2)<560)
        for y,x in zip(*np.where(q)):
            d=round(min(1,math.hypot((x-(X0+X1)/2)/(X1-X0),(y-Y1)/(Y1-Y0))*.9)*4)/4;lit[y,x]=[*(np.array([1,.90-.22*d,.56-.30*d])*(.86+.14*(a[y,x,:3].sum()/300))*255).clip(0,255).astype(int),255]
    Image.fromarray(lit).save(YD/'cottage_glass.png')
def melt():
    # 雪人化到一半、只剩一坨、只剩围巾；雪灯塌了、只剩一圈、只剩蜡烛。统一按第一个雪人的格子大小切
    a,m,R=C.setdefault('w_melt',cut.pieces('w_melt'))
    for r,n in [(0,'snowman'),(1,'snow_lantern')]:
        k=1 if r==0 else 0;full=R[0][0];unit=(full[2]-full[0])/42 if r==0 else (R[1][0][2]-R[1][0][0])/36
        for i,b in enumerate(R[r][k:],1):
            im=cut.piece(a,m,b,unit,colors=36,tame=False);im.save(ML/f'{n}_{i}.png');print(n,i,im.size,end='；')
            if r: flame(im).save(ML/f'{n}_glass_{i}.png')
    print()
def flame(im):
    """蜡烛点着时：蜡身发亮，芯上一点火，四周的雪沾一圈暖光"""
    a=np.asarray(im).astype(int);h,w=a.shape[:2];r,g,b=a[...,0],a[...,1],a[...,2];op=a[...,3]>0;yy,xx=np.mgrid[0:h,0:w]
    wax=big(op&(r>215)&(r>b*1.10)&(g>b*1.03),8);o=np.zeros_like(a).astype(np.uint8);ys,xs=np.where(wax);cx,cy=int(round(xs.mean())),ys.min()
    d=np.hypot(xx-cx,(yy-cy-2)*1.15);near=op&~wax&(d<9);o[near]=np.c_[np.full((near.sum(),3),(255,190,112)),(130*(1-d[near]/9)).astype(int)];hole=op&(b>r*1.35)&(d<10);o[hole]=np.c_[np.where((d<6)[hole][:,None],(255,206,112),(240,160,80)),np.full(hole.sum(),255)];o[wax]=(255,244,206,255)
    for y,x,c in [(1,0,(255,214,110)),(2,0,(255,236,170)),(3,0,(255,255,236)),(4,0,(255,214,110)),(2,-1,(255,190,90)),(2,1,(255,190,90))]:
        if 0<=cy-y<h and 0<=cx+x<w: o[cy-y,cx+x]=(*c,255)
    return Image.fromarray(o)
def festive():
    f=fit('w_festive',0,0,ML/'fir.png',62,colors=40);glow(f,lambda a:(a[...,0]>225)&(a[...,1]>150)&(a[...,2]<150)&(np.arange(a.shape[0])[:,None]<a.shape[0]*.78)).save(ML/'fir_glass.png');fit('w_festive',0,1,ML/'snowman.png',42)
    for c,(n,w) in enumerate([('drift_small',42),('drift_wide',64),('drygrass',28),('seedling',22)]): fit('w_festive',1,c,ML/f'{n}.png',w,colors=16)
    fit('w_festive',2,0,ML/'parcels.png',44);s=fit('w_festive',2,1,ML/'snow_lantern.png',34);fit('w_festive',2,2,ML/'sled.png',58);print()
    a=np.asarray(s).astype(int);h,w=a.shape[:2];yy,xx=np.mgrid[0:h,0:w];o=np.zeros_like(a).astype(np.uint8);r,g,b=a[...,0],a[...,1],a[...,2];mid=(np.abs(xx-w*.49)<w*.24)&(yy>h*.34)&(a[...,3]>0)      # 洞里透出烛光，雪球本身只沾一点
    hole=nd.binary_fill_holes(big((b>r*1.35)&mid,20))&(yy<h-3);wax=hole&(r>b*.98);d=np.hypot((xx-w*.49)/(w*.24),(yy-h*.72)/(h*.36));o[hole]=np.c_[np.where((d<.62)[hole][:,None],(255,206,112),np.where((d<.95)[hole][:,None],(246,166,78),(214,122,62))),np.full(hole.sum(),255)];o[wax]=(255,244,206,255)
    top=wax&~np.vstack([wax[:1]*False,wax[:-1]]);y0=np.where(top)[0].min();xc=int(np.where(wax)[1].mean());o[y0-3:y0,xc]=(255,255,236,255);e=nd.binary_dilation(hole,np.ones((3,3)))&~hole&(a[...,3]>0);o[e]=(255,206,140,120)
    Image.fromarray(o).save(ML/'snow_lantern_glass.png')
if __name__=='__main__':
    q=sys.argv[1] if len(sys.argv)>1 else 'all'
    for n,f in dict(melt=melt,sheets=sheets,house=house,festive=festive,caps=caps,ground=grounds).items():
        if q in (n,'all'): f()
