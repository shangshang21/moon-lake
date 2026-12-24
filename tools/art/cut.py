# 每一件单独还原：在原图上切出来 → 按想要的尺寸定格子边长 → 找最贴合的相位 → 每格取占多数的颜色 → 压色
import os,colorsys,numpy as np
from PIL import Image
from scipy import ndimage as nd
S=os.environ.get('SHEETS',os.path.join(os.path.dirname(os.path.abspath(__file__)),'sheets'))+'/'
def sheet(n): return Image.open(S+n+'.webp').convert('RGB')
def load(n):
    a=np.asarray(sheet(n)).astype(int);mg=(np.minimum(a[...,0],a[...,2])-a[...,1]>110)&(a[...,0]>150)&(a[...,2]>150)
    return a,~mg
def pieces(n,gap=7,least=500):
    a,m=load(n);l,k=nd.label(nd.binary_dilation(m,iterations=gap));b=[]
    for i,s in enumerate(nd.find_objects(l)):
        q=m[s]&(l[s]==i+1)
        if q.sum()<least: continue
        ys,xs=np.where(q);b.append((s[1].start+xs.min(),s[0].start+ys.min(),s[1].start+xs.max()+1,s[0].start+ys.max()+1))
    # 按行排：先按底边分行
    b.sort(key=lambda r:r[3]);rows=[]
    for r in b:
        if rows and r[1]<rows[-1][0][3]-.35*(r[3]-r[1]) and abs(r[3]-rows[-1][-1][3])<max(60,.45*(r[3]-r[1])): rows[-1].append(r)
        else: rows.append([r])
    return a,m,[sorted(r) for r in rows]
def piece(a,m,box,p,colors=28,tame=True):
    x0,y0,x1,y1=box;pad=int(p*2)+2;X0,Y0=max(0,x0-pad),max(0,y0-pad);c=a[Y0:y1+pad,X0:x1+pad];k=m[Y0:y1+pad,X0:x1+pad];H,W=k.shape
    # 相位：让每格内部颜色尽量一致
    best=(1e18,0,0);c2=(c.astype(float)**2).sum(2);I=lambda z:np.pad(z.cumsum(0).cumsum(1),((1,0),(1,0)))
    I1=[I(c[...,i].astype(float)) for i in range(3)];I2=I(c2)
    for oy in np.arange(0,p,max(.5,p/9)):
        for ox in np.arange(0,p,max(.5,p/9)):
            xs=np.round(np.arange(ox,W-p,p)).astype(int);ys=np.round(np.arange(oy,H-p,p)).astype(int);xe=np.round(np.arange(ox,W-p,p)+p).astype(int);ye=np.round(np.arange(oy,H-p,p)+p).astype(int)
            A=((ye-ys)[:,None]*(xe-xs)[None]);f=lambda Z:Z[np.ix_(ye,xe)]-Z[np.ix_(ys,xe)]-Z[np.ix_(ye,xs)]+Z[np.ix_(ys,xs)]
            v=(f(I2)-sum(f(z)**2 for z in I1)/A).sum()/len(xs)/len(ys)
            if v<best[0]: best=(v,ox,oy)
    _,ox,oy=best;nx=int((W-ox)/p);ny=int((H-oy)/p);o=np.zeros((ny,nx,3),int);al=np.zeros((ny,nx),bool)
    for j in range(ny):
        ya,yb=int(round(oy+j*p)),int(round(oy+(j+1)*p))
        for i in range(nx):
            xa,xb=int(round(ox+i*p)),int(round(ox+(i+1)*p));b=c[ya:yb,xa:xb].reshape(-1,3);q=k[ya:yb,xa:xb].reshape(-1)
            if q.mean()<.46: continue
            b=b[q];al[j,i]=True
            if len(b)>3:                       # 一分为二，留大的那半
                u=b@np.array([.3,.59,.11]);t=(u.max()+u.min())/2;g=u>t
                if u.max()-u.min()>26: b=b[g] if g.sum()>=len(b)/2 else b[~g]
            o[j,i]=np.median(b,0)
    # 被品红染过的边：换成旁边干净的颜色，偏暗
    e=al&nd.binary_dilation(~al,np.ones((3,3)));t=e&(np.minimum(o[...,0],o[...,2])-o[...,1]>14)&(o[...,2]>o[...,1]*1.3+8)
    if t.any() and (al&~t).any():
        _,ix=nd.distance_transform_edt(~(al&~t),return_indices=True);o[t]=(o[ix[0][t],ix[1][t]]*.8).astype(int)
    if tame: o=tamed(o)
    f=o[al].astype(np.uint8);q=np.asarray(Image.fromarray(f[None]).quantize(min(colors,len(np.unique(f,axis=0))),method=Image.MEDIANCUT,kmeans=2,dither=0).convert('RGB'))[0]
    r=np.zeros((ny,nx,4),np.uint8);r[al,:3]=q;r[al,3]=255;im=Image.fromarray(r);return im.crop(im.getbbox())
def tamed(o):
    """酸黄的高光往草绿里收一点，别的颜色不动"""
    x=o.astype(float)/255;mx,mn=x.max(-1),x.min(-1);d=mx-mn+1e-9;r,g,b=x[...,0],x[...,1],x[...,2]
    h=np.where(mx==r,((g-b)/d)%6,np.where(mx==g,(b-r)/d+2,(r-g)/d+4))*60;s=d/(mx+1e-9)
    w=np.clip((h-50)/6,0,1)*np.clip((92-h)/16,0,1)*np.clip((s-.55)/.25,0,1)*np.clip((mx-.45)/.3,0,1)
    h2=(h+w*17)/60;s2=s*(1-.20*w);v=mx*(1-.05*w);i=np.floor(h2).astype(int)%6;f=h2-np.floor(h2);p,q,t=v*(1-s2),v*(1-f*s2),v*(1-(1-f)*s2)
    out=np.stack([np.choose(i,[v,q,p,p,t,v]),np.choose(i,[t,v,v,q,p,p]),np.choose(i,[p,p,t,v,v,q])],-1);out=np.where(w[...,None]>0,out,x);return np.round(out*255).clip(0,255).astype(int)
