"""月见湖的新美术：切好的摆设 + 地面 + 湖岸 + 花草布局。
地图的形状（湖、溪、路、栈桥）沿用 tools/pixel/moon_lake.py 里的同一份数据，所以碰撞不变。
用法：python tools/art/lake.py [props|ground|all]"""
import json,math,random,sys,os,numpy as np
from pathlib import Path
from PIL import Image
from scipy import ndimage as nd
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1];sys.path[:0]=[str(HERE),str(ROOT/'tools/pixel')]
import cut, moon_lake as L
OUT=ROOT/'village/art/moon_lake';W,H=L.W,L.H
def props():
    C={}
    def take(sheet,row,col,name,p,**k):
        if sheet not in C: C[sheet]=cut.pieces(sheet)
        a,m,R=C[sheet];im=cut.piece(a,m,R[row][col],p,**k);im.save(OUT/f'{name}.png');print(name,im.size,end='  ');return im
    take('trees1',0,0,'oak',4.4,colors=40)
    take('trees2',0,0,'tree_small',4.35,colors=34);take('trees2',0,1,'tree_blossom',4.35,colors=34);take('trees2',1,0,'bush_wide',4.35);take('trees2',1,1,'hydrangea',4.35)
    for i,(n,p) in enumerate([('rock_big',5.6),('rock_mid',5.6),('rock_round',5.6)]): take('shore',0,i,n,p)
    for i,n in enumerate(['stone_0','stone_1','stone_2','stone_3']): take('shore',1,i,n,5.4)
    take('shore',1,4,'reeds_0',4.7);take('shore',1,5,'reeds_1',4.7);take('shore',2,0,'reeds_2',4.7);take('shore',2,1,'reeds_3',4.7);take('shore',2,2,'tallgrass',5.)
    for i,n in enumerate(['lily_0','lily_1','lily_2','lily_3','lily_4']): take('shore',3,i,n,5.)
    take('built',0,0,'bench',4.6,tame=False);take('built',1,0,'pier',4.2,tame=False);lan=take('built',1,1,'lantern',5.3,tame=False);take('built',1,2,'dog_sleep',5.,tame=False);take('built',1,3,'dog_stand',5.,tame=False)
    for i,n in enumerate(['daisy','primrose','buttercup','lupin','forget']): take('meadow',0,i,n,5.2)
    for i,n in enumerate(['fern_0','fern_1','mush_red','mush_brown']): take('meadow',1,i,n,5.2)
    for i,n in enumerate(['log','stump','picnic']): take('meadow',2,i,n,4.9)
    for i,n in enumerate(['tuft_0','tuft_1','tuft_2','clover','tiny_white','tiny_yellow']): take('meadow',3,i,n,5.6)
    (HERE/'stones').mkdir(exist_ok=True);a,m,R=cut.pieces('stones')
    for i,b in enumerate([b for r in R for b in r]): im=np.asarray(cut.piece(a,m,b,8.,colors=12)).astype(float).copy();c=im[...,:3];g=c.mean(-1,keepdims=True);w=(c[...,1:2]<c[...,0:1]+6);im[...,:3]=np.where(w,(g+(c-g)*.62)*np.array([.93,.96,1.04]),c);Image.fromarray(im.clip(0,255).astype(np.uint8)).save(HERE/'stones'/f'{i:02d}.png')
    # 灯笼的纸面单独拿出来，夜里它自己亮
    a=np.asarray(lan).copy();h,w=a.shape[:2];r,g,b=[a[...,i].astype(int) for i in range(3)];pap=(a[...,3]>0)&(r>200)&(g>150);lb,k=nd.label(nd.binary_closing(pap,np.ones((3,3))));sz=nd.sum(pap,lb,range(1,k+1));pap=nd.binary_fill_holes(lb==1+int(np.argmax(sz)))
    ys,xs=np.where(pap);y0,x0,y1,x1=ys.min(),xs.min(),ys.max()+1,xs.max()+1;gl=np.zeros((y1-y0,x1-x0,4),np.uint8);src=a[y0:y1,x0:x1].astype(float);k=pap[y0:y1,x0:x1];cy,cx=(y1-y0-1)/2,(x1-x0-1)/2
    for y in range(y1-y0):
        for x in range(x1-x0):
            if not k[y,x]: continue
            d=math.hypot((x-cx)/(cx+1),(y-cy)/(cy+1));u=src[y,x,:3]/255;c=np.array([1,.93,.68])*(1.12-.30*d)*(.55+.45*u.mean()/.9);
            if u[0]-u[1]>.35: c=np.array([.98,.45,.30])
            gl[y,x]=[*(np.clip(c,0,1)*255).astype(int),255]
    Image.fromarray(gl).save(OUT/'lantern_glass.png');print('\n灯笼纸面在',(int(x0),int(y0)),gl.shape,'灯柱',lan.size);json.dump({'glass':[int(x0),int(y0),int(x1-x0),int(y1-y0)],'size':list(lan.size)},open(HERE/'lantern.json','w'))
# 对岸：桥、渔夫门口、小码头之间踩出来的细路（只有土，没有踏石）
TRAILS=[[(1092,396),(1146,350),(1176,304),(1176,238),(1160,214),(1153,172)],[(1156,186),(1116,192),(1078,187)]]
EAST=[(1158,330),(1196,360),(1240,382),(1310,388)]                # 往东出去是村口
TRAILS.append(EAST)
HUT=(1186,158)
def noise(seed,cell,oct=2):
    r=np.random.default_rng(seed);o=np.zeros((H,W));t=0
    for k in range(oct):
        c=cell/2**k;g=r.random((int(H/c)+3,int(W/c)+3));y=np.arange(H)/c;x=np.arange(W)/c;yi=y.astype(int);xi=x.astype(int);fy=(y-yi)[:,None];fx=(x-xi)[None];fy=fy*fy*(3-2*fy);fx=fx*fx*(3-2*fx)
        o+=((g[np.ix_(yi,xi)]*(1-fx)+g[np.ix_(yi,xi+1)]*fx)*(1-fy)+(g[np.ix_(yi+1,xi)]*(1-fx)+g[np.ix_(yi+1,xi+1)]*fx)*fy)/2**k;t+=1/2**k
    return o/t
def tiles():
    a=cut.sheet('ground');n=a.width//2;p=n/156;o={}
    for k,(i,j) in dict(grass=(0,0),shade=(1,0),dirt=(0,1),sand=(1,1)).items():
        im=a.crop((i*n,j*n,i*n+n,j*n+n));q=np.asarray(im).astype(int);t=np.zeros((156,156,3),int)
        for y in range(156):
            for x in range(156): t[y,x]=np.median(q[int(y*p)+1:int(y*p+p),int(x*p)+1:int(x*p+p)].reshape(-1,3),0)
        o[k]=np.asarray(Image.fromarray(t.astype(np.uint8)).quantize(9,method=Image.MEDIANCUT,kmeans=2,dither=0).convert('RGB')).astype(int)
    return o
def tint(c,h=(1,1,1)): return np.clip(c*np.array(h),0,255)
def stones(out,path,rng,gap=25):
    """沿着小路一左一右铺踏石"""
    st=[np.asarray(Image.open(f).convert('RGBA')).astype(int) for f in sorted((HERE/'stones').glob('*.png'))]
    if not st: return
    P=np.array(L.chaikin(path,3,closed=False),float);d=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))];s=gap*.6;k=0;last=-1
    while s<d[-1]-8:
        i=min(len(P)-2,int(np.searchsorted(d,s))-1);t=(s-d[i])/(d[i+1]-d[i]+1e-9);x,y=P[i]+(P[i+1]-P[i])*t;v=P[i+1]-P[i];v=v/np.hypot(*v);side=(1 if k%2 else -1)*rng.uniform(3,8);x-=v[1]*side;y+=v[0]*side*.7
        j=rng.choice([q for q in range(len(st)) if q!=last]);last=j;g=st[j][:,::-1] if rng.random()<.4 else st[j];h,w=g.shape[:2];X,Y=int(x-w/2),int(y-h/2);k+=1
        for a in range(-1,h+2):
            for b in range(-1,w+1):
                if not(0<=Y+a<out.shape[0] and 0<=X+b<out.shape[1]): continue
                if 0<=a<h and 0<=b<w and g[a,b,3]: out[Y+a,X+b]=g[a,b,:3]
                elif 0<=a-2<h and 0<=b<w and g[a-2,b,3]: out[Y+a,X+b]=out[Y+a,X+b]*.72      # 石头压在草上的一线影
        s+=gap*rng.uniform(.88,1.16)*(.75+w/80)
def ground(save=True):
    rng=random.Random(20261224);water,stream=L.lake_mask();wat=np.array(water);land=~wat
    # 北岸往下切一条土坎，和原来的水场一致
    f=np.asarray(Image.open(OUT/'field.png'));wat=f[...,3]>127;bank=np.array(water)&~wat;land=~wat
    T=tiles();yy,xx=np.mgrid[0:H,0:W];tile=lambda n,dx=0,dy=0:T[n][(yy+dy)%156,(xx+dx)%156]
    G=tint(tile('grass'),(.93,.97,.92));S=tint(tile('shade'),(1.03,1.03,1.0))
    # 树荫和低洼处用深一号的草；边缘被噪声咬碎，不是圆
    n1,n2,n3=noise(3,150),noise(4,26),noise(5,9,1);sh=(n1-.5)*1.5+(n2-.5)*.45+(n3-.5)*.25-.36
    for (x,y,r) in [(L.OAK[0]+20,L.OAK[1]+6,130),(1046,566,96),(1130,600,80),(70,690,120),(1210,690,130),(330,474,46),(160,474,40),(900,502,44)]: sh=np.maximum(sh,.55-np.hypot(xx-x,(yy-y)*1.8)/r*.75+(n2-.5)*.6+(n3-.5)*.3)
    sh=np.where(yy>650,np.maximum(sh,(yy-690)/60+(n2-.5)*1.3),sh);m=sh>0
    base=np.where(m[...,None],S,G)
    # 小路：土面 + 草边
    P=np.array(L.chaikin(L.PATH,3,closed=False));pd=np.full((H,W),1e9)
    for (x0,y0),(x1,y1) in zip(P,P[1:]):
        vx,vy=x1-x0,y1-y0;t=np.clip(((xx-x0)*vx+(yy-y0)*vy)/(vx*vx+vy*vy),0,1);pd=np.minimum(pd,np.hypot(xx-x0-vx*t,(yy-y0-vy*t)*1.25))
    for q in TRAILS:
        Q=np.array(L.chaikin(q,3,closed=False),float)
        for (x0,y0),(x1,y1) in zip(Q,Q[1:]):
            vx,vy=x1-x0,y1-y0;t=np.clip(((xx-x0)*vx+(yy-y0)*vy)/(vx*vx+vy*vy+1e-9),0,1);pd=np.minimum(pd,np.hypot(xx-x0-vx*t,(yy-y0-vy*t)*1.3)*1.25+(5.5 if q is not EAST else -5.5+(n1-.5)*-22))
    pe=pd+(n2-.5)*13+(n3-.5)*8;dirt=(pe+(n1-.5)*26<8)&land&~bank;D=tint(tile('dirt'),(.95,.98,.98));base[dirt]=D[dirt]
    up=lambda a,k=1:np.vstack([a[k:],a[-1:].repeat(k,0)]);dn=lambda a,k=1:np.vstack([a[:1].repeat(k,0),a[:-k]])
    e=dirt&dn(~dirt)|dirt&dn(~dirt,2);base[e]=tint(base[e],(.66,.60,.66))        # 草投在土上的细影
    # 草尖盖住土边：每隔几格冒一撮
    out=base.astype(int)
    def px(x,y,c,mask=None):
        if 0<=x<W and 0<=y<H and (mask is None or mask[y,x]): out[y,x]=c
    GR=[(22,74,62),(35,105,68),(58,132,62),(98,160,58),(148,190,72)]
    ys,xs=np.where(dirt&(nd.binary_dilation(~dirt&land,np.ones((3,3)))))
    for x,y in zip(xs,ys):
        if rng.random()<.42:
            k=rng.randrange(2,5);c=GR[rng.choice([1,2,2,3])]
            for j in range(k): px(x+(1 if j==k-1 and rng.random()<.5 else 0),y-j+1,c,land&~bank)
    for x,y in [(rng.randrange(W),rng.randrange(470,H)) for _ in range(900)]:
        if dirt[y,x] and pd[y,x]>9 and rng.random()<.35:
            for j in range(3): px(x,y-j,GR[2+(j==2)],dirt)
    stones(out,L.PATH,rng)
    # 岸：南岸是草叶探进水里，北岸是一截土坎，左右两侧压一道暗边
    top=land&~bank&dn(wat)|(land&~bank&up(wat)&False)
    for y,x in zip(*np.where(land&~bank&dn(wat))):         # 陆地上方是水：往上长草叶
        h=int(2+3.2*n3[y,x]+2.2*rng.random());c=rng.choice([1,2,2,3])
        out[y,x]=GR[0]
        for j in range(0,h):
            if 0<=y-j<H: out[y-j,x]=GR[min(4,c+(1 if j>=h-1 else 0))] if j else GR[1];
        top[y-h+1:y+1,x]=True
    extra=top&wat
    side=land&~bank&(np.roll(wat,1,1)|np.roll(wat,-1,1))&~top;out[side]=(24,62,66);s2=land&~bank&(np.roll(wat,2,1)|np.roll(wat,-2,1))&~side&~top;out[s2]=(38,104,70)
    BK=[(26,82,60),(116,72,58),(140,86,60),(118,68,58),(92,52,56),(66,40,56),(40,28,50)]
    lab=np.zeros((H,W),int);run=bank.copy()
    for k in range(7):
        q=run&~dn(run) if k==0 else prev;row=bank&(lab==0)&~dn(bank&(lab==0));lab[row]=k+1
        prev=row
    for k in range(7): out[lab==k+1]=BK[k]
    for y,x in zip(*np.where(lab==1)):                        # 坎上垂下来的草
        for j in range(rng.choice([0,1,1,2,3])): px(x,y+j,GR[rng.choice([1,2,2,3])],bank)
    for y,x in zip(*np.where(lab==4)):
        if rng.random()<.03:
            for dx in range(3): px(x+dx,y,(150,132,146),bank)
    # 橡树下的落叶、零碎小花
    for _ in range(150):
        x,y=L.OAK[0]+rng.randrange(-90,140),L.OAK[1]+rng.randrange(-14,46);c=rng.choice([(196,120,58),(164,92,54),(214,160,70)]);px(x,y,c,land&~bank);px(x+1,y,tuple(int(v*.8) for v in c),land&~bank)
    # 接地的影子：画死的只有大件，压暗并偏紫
    def shadow(cx,cy,rx,ry,k=.62):
        d=((xx-cx)/rx)**2+((yy-cy)/ry)**2+(n3-.5)*.35;q=(d<1)&land&~extra;out[q]=tint(out[q],(k*.92,k*.98,k*1.12)).astype(int)
    shadow(L.OAK[0]+34,L.OAK[1]-2,126,30);shadow(1052,562,62,15);shadow(L.BENCH[0]+5,L.BENCH[1]+1,54,7,.74);shadow(938,724,96,20,.7)
    for lx,ly in L.LANTERNS: shadow(lx+3,ly,11,4)
    shadow(HUT[0]+3,HUT[1]+2,90,9,.66)
    rgba=np.dstack([out.clip(0,255),np.where(land|extra,255,0)]).astype(np.uint8);Image.fromarray(rgba).save(OUT/'ground.png');print('地面好了')
    return land&~bank,dirt,wat
def layout():
    land,dirt,wat=ground();rng=random.Random(8);P=json.loads((ROOT/'village/regions/moon_lake/layout.json').read_text());solid=[]
    dw=nd.distance_transform_edt(land);dp=nd.distance_transform_edt(~dirt);F=[]
    keep=[(L.BENCH[0],L.BENCH[1]+6,74,34),(500,500,66,46),(L.OAK[0],L.OAK[1],60,16),(1046,566,40,14)]
    def ok(x,y,r):
        if not (8<x<W-8 and 200<y<H+6) : return False
        yy=min(H-1,y)
        if dw[yy,x]<max(7,r*.35) or dp[yy,x]<max(10,r*.62): return False
        if any(abs(x-a)<b+r*.5 and abs(y-c)<d for a,c,b,d in keep): return False
        return all(math.hypot(x-a,(y-b)*1.7)>r*.62+q*.62 for _,a,b,q in F)
    size={p.stem:Image.open(p).width for p in OUT.glob('*.png')}
    def add(n,x,y,force=False):
        r=size[n]
        if force or ok(int(x),int(y),r): F.append((n,int(x),int(y),r));return True
        return False
    # 主角：几处手摆的小景
    for n,x,y in [('log',306,640),('mush_red',372,652),('fern_0',250,662),('picnic',640,552),('dog_sleep',782,536),('oak',924,726),('rock_mid',806,636),('daisy',760,566),('primrose',742,596),('lupin',716,640),('hydrangea',628,622),('fern_0',762,668),('hydrangea',408,590),('hydrangea',1040,640),('tree_blossom',1160,498),('bush_wide',160,474),('bush_wide',900,500),('hydrangea',330,474),('tree_blossom',62,560),('stump',1010,676),('daisy',604,642),('primrose',574,672),('buttercup',660,650)]: add(n,x,y,True)
    pal={'daisy':3,'primrose':3,'buttercup':3,'lupin':3,'forget':2,'fern_0':2,'fern_1':2,'tallgrass':2}
    for cx,cy,r,_ in L.FLOWER_BEDS+[(150,560,60,0),(700,640,60,0),(960,580,60,0),(430,650,40,0),(1100,640,70,0),(1230,470,50,0),(230,520,60,0)]:   # 花是一片片长的，一片里两三种
        ks=rng.sample(list(pal),3)
        for _ in range(9):
            a,d=rng.uniform(0,6.28),rng.uniform(0,1)**.6*(r+26);add(rng.choice(ks),cx+math.cos(a)*d*1.3,cy+math.sin(a)*d*.8)
    for _ in range(700):
        n=rng.choice(['tuft_0','tuft_1','tuft_2','clover','tiny_white','tiny_yellow','tuft_0','tuft_2']);x,y=rng.randrange(W),rng.randrange(210,H)
        if rng.random()<.5: add(n,x,y)
    P['flora']=[[n,x,y,rng.random()<.5] for n,x,y,_ in F]
    P['reeds']=[[x+rng.randint(-2,2),y,rng.randrange(4)] for x,y in L.REEDS];P['lilies']=[[x,y,(2+rng.randrange(2)) if f else rng.choice([0,1,4,1])] for x,y,f in L.LILIES]+[[668,362,2],[826,412,3],[868,316,2],[640,438,1],[700,408,0]]
    P['rocks']=[[x,y,k] for x,y,k in [(1000,424,'rock_mid'),(1112,472,'stone_0'),(1082,304,'rock_round'),(1150,324,'stone_1'),(958,378,'stone_0'),(176,406,'stone_0'),(612,592,'stone_2'),(1180,524,'rock_big'),(140,366,'rock_round'),(372,446,'stone_1'),(846,462,'stone_0'),(588,482,'stone_3'),(912,440,'rock_round'),(1024,268,'stone_1'),(850,404,'rock_big'),(878,414,'stone_1'),(640,352,'rock_mid'),(616,360,'stone_0'),(886,300,'rock_mid')]]
    P['seat']={'hero':[690,495],'partner':[717,495],'stand':[704,552]};P['bushes']=[];P['bushes_fg']=[[60,744,'left'],[1216,744,'right'],[330,738,'left'],[1096,742,'right']];P['tallgrass']=[]
    (ROOT/'village/regions/moon_lake/layout.json').write_text(json.dumps(P,ensure_ascii=False,indent=1));print('花草',len(F))
if __name__=='__main__':
    a=sys.argv[1] if len(sys.argv)>1 else 'all'
    if a in ('props','all'): props()
    if a in ('ground','all'): layout()
