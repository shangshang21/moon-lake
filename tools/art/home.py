"""院子和小屋的新美术：切摆设、拼地面、拼房间、改布局。用法：python tools/art/home.py [yard|inside|farm|all]"""
import json,math,random,sys,numpy as np
from pathlib import Path
from PIL import Image
from scipy import ndimage as nd
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1];sys.path[:0]=[str(HERE)]
import cut, lake
Y=ROOT/'village/art/yard';F=ROOT/'village/art/farm';I=ROOT/'village/art/inside';R=ROOT/'village/regions';W,H=1280,720
C={}
def take(sheet,row,col,out,p,**k):
    if sheet not in C: C[sheet]=cut.pieces(sheet)
    a,m,B=C[sheet];im=cut.piece(a,m,B[row][col],p,**k)
    if out: im.save(out)
    print(Path(out).stem if out else '-',im.size,end='  ');return im
def sheet_tiles(name,n=128):
    a=cut.sheet(name);h=a.width//2;p=h/n;o=[]
    for i,j in [(0,0),(1,0),(0,1),(1,1)]:
        q=np.asarray(a.crop((i*h,j*h,i*h+h,j*h+h))).astype(int);t=np.array([[np.median(q[int(y*p)+1:int(y*p+p),int(x*p)+1:int(x*p+p)].reshape(-1,3),0) for x in range(n)] for y in range(n)]).astype(np.uint8)
        o.append(np.asarray(Image.fromarray(t).quantize(10,method=Image.MEDIANCUT,kmeans=2,dither=0).convert('RGB')).astype(int))
    return o
WARM=lambda d:np.array([1,.90-.22*d,.56-.30*d])
# ---------------------------------------------------------------- 院子
GARDEN=(720,390,1040,556);PATHS=[[(520,-10),(522,120),(516,260),(526,372),(480,414),(410,412),(357,372)],[(530,384),(590,420),(650,440),(704,452)],[(520,316),(570,322),(622,318)],[(598,424),(622,486),(628,560),(633,640),(633,740)]]
def yard():
    h=take('house',0,0,Y/'cottage.png',4.52,colors=48,tame=True);a=np.asarray(h).astype(int);hh,hw=a.shape[:2]
    lit=np.zeros_like(a).astype(np.uint8);r,g,b=a[...,0],a[...,1],a[...,2]
    for x0,x1,y0,y1 in [(.24,.385,.63,.775),(.745,.88,.63,.775),(.445,.56,.36,.50),(.445,.492,.655,.745)]:
        X0,X1,Y0,Y1=int(x0*hw),int(x1*hw),int(y0*hh),int(y1*hh);q=np.zeros((hh,hw),bool);q[Y0:Y1,X0:X1]=True;q&=(b>=r-4)&(b>=g-14)&(a[...,3]>0)&(a[...,:3].sum(2)>90)
        for y,x in zip(*np.where(q)):
            d=min(1,math.hypot((x-(X0+X1)/2)/(X1-X0),(y-Y1)/(Y1-Y0))*.9);lit[y,x]=[*(WARM(round(d*4)/4)*(.86+.14*(a[y,x,:3].sum()/300))*255).clip(0,255).astype(int),255]
    Image.fromarray(lit).save(Y/'cottage_glass.png')
    P=4.15
    take('yardprops',0,0,Y/'well.png',P);take('yardprops',0,1,Y/'clothesline.png',P,tame=False)
    for i,n in enumerate(['mailbox','woodpile','barrel','pot']): take('yardprops',1,i,Y/f'{n}.png',P)
    for i,n in enumerate(['fence_h','fence_post','basket']): take('yardprops',2,i,Y/f'{n}.png',P)
    for i,n in enumerate(['scarecrow','sign','can','pumpkins']): take('yardprops',3,i,Y/f'{n}.png',P)
    print()
    rng=random.Random(1224);T=lake.tiles();yy,xx=np.mgrid[0:H,0:W];tile=lambda n:T[n][yy%156,xx%156];n1,n2,n3=lake.noise(13,150),lake.noise(14,26),lake.noise(15,9,1)
    G=lake.tint(tile('grass'),(.93,.97,.92));S=lake.tint(tile('shade'),(1.03,1.03,1.0));sh=(n1-.5)*1.5+(n2-.5)*.45+(n3-.5)*.25-.36
    for x,y,q in [(1096,276,130),(70,690,130),(110,300,80),(1170,420,80),(1200,660,150),(650,700,70),(330,130,170)]: sh=np.maximum(sh,.55-np.hypot(xx-x,(yy-y)*1.8)/q*.75+(n2-.5)*.6+(n3-.5)*.3)
    out=np.where((sh>0)[...,None],S,G).astype(int);pd=np.full((H,W),1e9);PP=[np.array(lake.L.chaikin(p,3,closed=False)) for p in PATHS]
    for P_ in PP:
        for (x0,y0),(x1,y1) in zip(P_,P_[1:]):
            vx,vy=x1-x0,y1-y0;t=np.clip(((xx-x0)*vx+(yy-y0)*vy)/(vx*vx+vy*vy+1e-9),0,1);pd=np.minimum(pd,np.hypot(xx-x0-vx*t,(yy-y0-vy*t)*1.25))
    dirt=pd+(n2-.5)*13+(n3-.5)*8+(n1-.5)*26<8;gx0,gy0,gx1,gy1=GARDEN;gar=(np.maximum(np.maximum(gx0-6-xx,xx-gx1-6),np.maximum(gy0-4-yy,yy-gy1-4))+(n3-.5)*9<0);dirt|=gar;dirt|=(np.hypot((xx-357)/44,(yy-362)/12)+(n3-.5)*.5<1)
    D=lake.tint(tile('dirt'),(.95,.98,.98));out[dirt]=D[dirt];dn=lambda a,k=1:np.vstack([a[:1].repeat(k,0),a[:-k]]);e=dirt&(dn(~dirt)|dn(~dirt,2));out[e]=out[e]*.66
    GR=[(22,74,62),(35,105,68),(58,132,62),(98,160,58),(148,190,72)]
    for y,x in zip(*np.where(dirt&nd.binary_dilation(~dirt,np.ones((3,3))))):
        if rng.random()<.42:
            k=rng.randrange(2,5);c=GR[rng.choice([1,2,2,3])]
            for j in range(k):
                X=x+(j==k-1 and rng.random()<.5)
                if 0<=y-j+1<H and X<W: out[y-j+1,X]=c
    # 菜垄：一条条隆起的湿土，上沿受光，下沿压暗
    soil=sheet_tiles('floors')[3]
    for k in range(5):
        cy=408+30*k
        for y in range(cy-12,cy+8):
            for x in range(gx0+2,gx1-2):
                e0=2.2*(n3[y,x]-.5)*2;u=(y-cy+12)
                if x<gx0+4+e0+2 or x>gx1-6-e0-2 or u<1.5+e0 or u>18.5+e0: continue
                c=soil[(u-1)%16,(x+k*37)%128];out[y,x]=c*(1.08 if u<5 else (.62 if u>16+e0 else 1))
    for p in PATHS: lake.stones(out,p,rng)
    def shadow(cx,cy,rx,ry,k=.7):
        q=((xx-cx)/rx)**2+((yy-cy)/ry)**2+(n3-.5)*.35<1;out[q]=out[q]*np.array([k*.92,k*.98,k*1.12])
    shadow(338,354,142,9,.62);shadow(1096,266,126,28,.66);shadow(656,298,36,7);shadow(250,519,70,5)
    for x,y in [(30,150),(96,112),(168,140),(392,118),(300,96),(452,132),(606,128),(690,140),(764,112),(846,138),(930,120),(1004,142),(1240,150),(1180,120),(820,196),(250,196)]: shadow(x+6,y-1,44,12)
    Image.fromarray(np.dstack([out.clip(0,255),np.full((H,W),255)]).astype(np.uint8)).save(Y/'ground.png')
    lay=json.loads((R/'yard/layout.json').read_text());lay.update(door=[357,358],woodpile=[168,358],barrel=[480,356],pots=[[322,366],[393,366]],flowerbush=[],bushes=[],scarecrow=[1066,470],sign=[572,160],pumpkins=[1010,582],hydrangea=[[232,366],[440,366]])
    lay['entries'].update(default=[357,392,0],cottage=[357,392,0]);lay['rocks']=[[548,472,'rock_mid'],[420,566,'rock_big'],[980,622,'stone_0'],[196,424,'stone_2'],[690,600,'rock_round'],[880,172,'stone_1']]
    lay['garden']=list(GARDEN)
    size={p.stem:Image.open(p).width for p in lake.OUT.glob('*.png')};Q=[];rng=random.Random(5);dp=nd.distance_transform_edt(~dirt)
    keep=[(330,280,150,90),(656,290,46,26),(574,206,26,20),(250,515,84,26),(1074,266,70,18),(880,470,176,96),(176,350,44,20),(480,350,24,20),(1010,580,30,14),(420,562,40,14),(548,468,30,12),(204,530,30,12)]
    def add(n,x,y,force=False):
        x,y=int(x),int(y);q=size[n]
        if not force:
            if not(150<x<1130 and 176<y<H+4): return
            if dp[min(H-1,y),x]<max(9,q*.55) or any(abs(x-a)<b+q*.5 and abs(y-c)<d for a,c,b,d in keep) or any(math.hypot(x-a,(y-b)*1.7)<q*.62+w*.62 for _,a,b,w in Q): return
        Q.append((n,x,y,q))
    for n,x,y in [('tree_blossom',250,196),('tree_small',820,196),('oak',1180,716),('fern_0',1000,300),('fern_1',1140,310),('log',900,240),('mush_red',958,246),('hydrangea',690,206),('hydrangea',470,206),('hydrangea',560,620),('lupin',582,604),('daisy',520,628),('stump',1096,600)]: add(n,x,y,True)
    for x,y,n in [(30,150,'tree_small'),(96,112,'tree_blossom'),(168,140,'tree_small'),(392,118,'tree_small'),(300,96,'tree_small'),(452,132,'tree_blossom'),(606,128,'tree_small'),(690,140,'tree_small'),(764,112,'tree_blossom'),(846,138,'tree_small'),(930,120,'tree_small'),(1004,142,'tree_small'),(1240,150,'tree_small'),(1180,120,'tree_blossom')]: add(n,x,y,True)
    pal=['daisy','primrose','buttercup','lupin','forget','fern_0','tallgrass']
    for cx,cy,q in lay['flower_beds']+[[760,260,50],[640,560,40],[1100,420,40],[400,640,60],[190,620,50],[840,650,70]]:
        ks=rng.sample(pal,3)
        for _ in range(9):
            t,d=rng.uniform(0,6.28),rng.random()**.6*(q+26);add(rng.choice(ks),cx+math.cos(t)*d*1.3,cy+math.sin(t)*d*.8)
    for _ in range(700):
        n=rng.choice(['tuft_0','tuft_1','tuft_2','clover','tiny_white','tiny_yellow','tuft_0','tuft_2']);add(n,rng.randrange(W),rng.randrange(180,H))
    lay['flora']=[[n,x,y,rng.random()<.5] for n,x,y,_ in Q];(R/'yard/layout.json').write_text(json.dumps(lay,ensure_ascii=False,indent=1));print('院子花草',len(Q))
# ---------------------------------------------------------------- 菜
def farm():
    sh=Image.new('RGBA',(112,78))
    for k in range(3):
        for s in range(4):
            im=take('crops',k,s,None,6.);im=im.crop((max(0,(im.width-28)//2),max(0,im.height-26),max(0,(im.width-28)//2)+min(28,im.width),im.height));sh.paste(im,(s*28+(28-im.width)//2,k*26+26-im.height))
    sh.save(F/'crops.png');w=np.zeros((18,26,4),np.uint8)
    for y in range(18):
        for x in range(26):
            d=math.hypot((x-12.5)/13,(y-8.5)/9);w[y,x]=(34,18,34,130 if d<.75 else 70) if d<1 else 0
    Image.fromarray(w).save(F/'wet.png');print()
    try: a,m,B=cut.pieces('fx',least=200)
    except FileNotFoundError: print('fx 还没画好');return
    B=[r for r in B if len(r)==4];fire=Image.new('RGBA',(34*4,34))
    for i in range(4):
        im=cut.piece(a,m,B[0][i],5.6 if B[0][i][2]-B[0][i][0]<190 else (B[0][i][2]-B[0][i][0])/30,colors=14,tame=False);fire.paste(im,(i*34+(34-im.width)//2,34-im.height))
    fire.save(I/'fire.png');ic=Image.new('RGBA',(112,16));k=0
    for r,c in [(1,0),(1,1),(1,2),(1,3),(2,0),(2,1),(2,2)]:
        b=B[r][c];im=cut.piece(a,m,b,max(b[2]-b[0],b[3]-b[1])/15.6,colors=12,tame=False);im=im.crop((0,0,16,16)) if max(im.size)>16 else im;ic.paste(im,(k*16+(16-im.width)//2,16-im.height));k+=1
    ic.save(F/'icons.png');em=Image.new('RGBA',(80,20))
    for i in range(4):
        b=B[3][i];im=cut.piece(a,m,b,max((b[2]-b[0])/19.4,(b[3]-b[1])/19.4),colors=10,tame=False);em.paste(im,(i*20+(20-im.width)//2,20-im.height))
    em.save(ROOT/'village/art/ui/emotes.png')
# ---------------------------------------------------------------- 屋里
def inside():
    P=4.3
    take('indoor1',0,0,I/'fireplace.png',P,colors=40);take('indoor1',0,1,I/'bookshelf.png',P,colors=40);take('indoor1',1,0,I/'bed.png',P,colors=44,tame=False);take('indoor1',1,1,I/'kitchen.png',P,colors=40);take('indoor1',2,0,I/'sofa.png',P);take('indoor1',2,1,I/'desk.png',4.6)
    take('indoor2',0,0,I/'table.png',4.6);take('indoor2',0,1,I/'plant.png',5.3);la=take('indoor2',1,0,I/'floor_lamp.png',4.6);rug=take('indoor2',1,1,None,3.7,tame=False)
    for i,n in enumerate(['dog_bed','wall_photo','scarf_hooks','dried_flowers']): take('indoor2',2,i,I/f'{n}.png',4.6,tame=False)
    win=take('indoor2',3,0,None,4.6,tame=False);print()
    a=np.asarray(la).astype(int);g=np.zeros_like(a).astype(np.uint8);hh,ww=a.shape[:2]
    for y in range(int(hh*.42)):
        for x in range(ww):
            if a[y,x,3] and a[y,x,0]>150 and a[y,x,2]>110: d=abs(x-ww/2)/ww+.4*(1-y/hh/.42);g[y,x]=[*(WARM(d*.8)*255*(a[y,x,:3].mean()/235)).clip(0,255).astype(int),255]
    Image.fromarray(g).save(I/'floor_lamp_glass.png')
    fl,pl,wn,_=sheet_tiles('floors');yy,xx=np.mgrid[0:360,0:640];o=np.zeros((360,640,4),int);r=o[...,:3]
    def fill(x0,y0,x1,y1,t,k=1.,dx=0,dy=0): q=np.s_[y0:y1,x0:x1];r[q]=t[(yy[q]-y0+dy)%128,(xx[q]+dx)%128]*np.array(k);o[y0:y1,x0:x1,3]=255
    def beam(x0,y0,x1,y1,c=(112,70,52)):
        c=np.array(c);r[y0:y1,x0:x1]=c;o[y0:y1,x0:x1,3]=255;r[y0,x0:x1]=c*1.32
        if x1-x0<y1-y0: r[y0:y1,x0]=c*1.3;r[y0:y1,x1-1]=c*.52
        r[y1-1,x0:x1]=c*.5
        g_=random.Random(x0*7+y0)
        for _ in range((x1-x0)*(y1-y0)//60):
            L=g_.randrange(3,9);x,y=g_.randrange(x0,x1),g_.randrange(y0+1,max(y0+2,y1-1))
            if x1-x0>=y1-y0: r[y,x:min(x1,x+L)]=c*.82
            else: r[y:min(y1,y+L),x]=c*.82
    
    rows=np.where(fl.sum(2).mean(1)<fl.sum(2).mean(1).mean()*.72)[0];rf=random.Random(9);cuts=[0]+[int(v)+1 for i,v in enumerate(rows) if i+1==len(rows) or rows[i+1]!=v+1]+[128];y=118;k=0      # 一块块木板错开铺，看不出贴图的接缝
    while y<332:
        c0,c1=cuts[k%(len(cuts)-1)],cuts[k%(len(cuts)-1)+1];k+=1;dx=rf.randrange(128);tone=rf.uniform(.93,1.05)
        for v in range(c0,c1):
            if y>=332: break
            for x in range(28,612):
                u=(x+dx)%256;s=u if u<128 else 255-u;r[y,x]=fl[v,s]*tone;o[y,x,3]=255
            y+=1
    fill(28,28,612,84,pl,(.98,.95,.92));fill(28,84,612,118,wn,(1.45,1.35,1.25))
    r[78:84,28:612]=r[78:84,28:612]*.9;beam(28,20,612,32);beam(28,82,612,88);r[118:122,40:600]=r[118:122,40:600]*.55;r[122:128,40:600]=r[122:128,40:600]*.78;beam(28,114,612,119,(82,50,46))
    for x in (28,216,412,600): beam(x,30,x+12,116)
    beam(28,116,40,344,(96,58,50));beam(600,116,612,344,(96,58,50));r[128:330,40:44]=r[128:330,40:44]*.72
    beam(28,330,298,346);beam(342,330,612,346);fill(298,330,342,346,wn,1.2);b=Image.fromarray(o.clip(0,255).astype(np.uint8))
    for x in range(302,338):
        for y in range(318,334): 
            e=x in(302,337) or y in(318,333);b.putpixel((x,y),(118,64,52,255) if e else ((186,112,72,255) if (x+y)%4 else (160,90,62,255)))
    b.alpha_composite(rug,(320-rug.width//2,212-rug.height//2+16))
    # 窗：白天看得见湖，夜里换成月光那张
    w=np.asarray(win).astype(int);R0,G0,B0=w[...,0],w[...,1],w[...,2];pane=(B0>R0+22)&(B0>G0+14)&(w[...,3]>0);ys,xs=np.where(pane);y0,y1,x0,x1=ys.min(),ys.max(),xs.min(),xs.max();day=w.copy();night=np.zeros((360,640,4),np.uint8);rn=random.Random(3)
    for y,x in zip(ys,xs):
        t=(y-y0)/(y1-y0);day[y,x,:3]=(158,208,226) if t<.34 else ((190,224,226) if t<.46 else ((74,142,180) if t<.78 else (62,122,70)))
    D=Image.fromarray(day.astype(np.uint8))
    for cx in (152,488):
        X,Y_=cx-win.width//2,34;b.alpha_composite(D,(X,Y_))
        for y,x in zip(ys,xs):
            t=(y-y0)/(y1-y0);c=(52,54,132) if t<.46 else ((36,36,104) if t<.8 else (24,46,66))
            if t<.44 and rn.random()<.03: c=(214,216,255)
            if cx==488 and math.hypot(x-x0-(x1-x0)*.74,y-y0-(y1-y0)*.2)<3.6: c=(255,246,206)
            if .5<t<.78 and cx==488 and abs(x-x0-(x1-x0)*.74)<4 and y%2: c=(206,198,214)
            night[Y_+y,X+x]=[*c,255]
    b.save(I/'room.png');Image.fromarray(night).save(I/'windows_night.png')
    lay=json.loads((R/'cottage/layout.json').read_text());lay['seat'].update(hero=[306,206],partner=[333,206]);lay['wall']={'wall_photo':[396,72],'dried_flowers':[444,76],'scarf_hooks':[84,80]};lay['dog']=[420,152];lay['fire']=[303,94];lay['rug']=[320,228];(R/'cottage/layout.json').write_text(json.dumps(lay,ensure_ascii=False,indent=1))
if __name__=='__main__':
    a=sys.argv[1] if len(sys.argv)>1 else 'all'
    for n,f in dict(yard=yard,farm=farm,inside=inside).items():
        if a in (n,'all'): f()
