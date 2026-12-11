"""Clean the cap: the last of the headphone band, the side locks, the eye rings.

  python3 tools/hairfix.py assets/Michelle_clean.glb

Michelle is one mesh, one material, one 512x512 atlas.

1. Slivers of the headphone band are their own tiny islands: dropped.
2. The rest of the band is painted into the same atlas island as the hair (red
   strokes, cyan ear-cup circles, yellow-white dashes): inpainted out inside the
   cap islands' own UV footprint, so no hole opens in the crown.
3. The cap's two side locks hang beside the face below the crown line and read
   as a second head of hair under the strands: cut away, so the cap is a crown
   and the strands are the only hair below it.
4. The eye sockets are painted dark in the face island, which reads as dark
   rings under her eyes: lifted towards the cheek colour, gently, in the same
   pass over the same atlas.
"""
import json, struct, sys, io
import numpy as np
from PIL import Image

CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}
NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
CAP=(20,21)
FACE=9
FLECKS=(40,41,42,43,44,45,46,47,48,49,50,51,52,53,54)

def load_glb(path):
    d=open(path,'rb').read(); off=12; js=None; bin_=None
    while off<len(d):
        clen,ctype=struct.unpack('<II',d[off:off+8]); off+=8
        if ctype==0x4E4F534A: js=json.loads(d[off:off+clen])
        elif ctype==0x004E4942: bin_=d[off:off+clen]
        off+=clen
    return js,bin_

def acc(js,bin_,i):
    a=js['accessors'][i]; bv=js['bufferViews'][a['bufferView']]
    n=NC[a['type']]; dt=CT[a['componentType']]
    start=bv.get('byteOffset',0)+a.get('byteOffset',0)
    arr=np.frombuffer(bin_,dtype=dt,count=a['count']*n,offset=start)
    return arr.reshape(a['count'],n) if n>1 else arr

def write_glb(path,js,bin_):
    jb=json.dumps(js,separators=(',',':')).encode()
    while len(jb)%4: jb+=b' '
    out=struct.pack('<III',0x46546C67,2,12+8+len(jb)+8+len(bin_))
    out+=struct.pack('<II',len(jb),0x4E4F534A)+jb
    out+=struct.pack('<II',len(bin_),0x004E4942)+bin_
    open(path,'wb').write(out)

def rebuild_bin(js,segs):
    bin_=b''
    for i,bv in enumerate(js['bufferViews']):
        while len(bin_)%4: bin_+=b'\x00'
        bv['byteOffset']=len(bin_); bv['byteLength']=len(segs[i])
        bin_+=segs[i]
    while len(bin_)%4: bin_+=b'\x00'
    js['buffers'][0]['byteLength']=len(bin_)
    return bin_

def band_paint(tex):
    R=tex[...,0].astype(int); G=tex[...,1].astype(int); B=tex[...,2].astype(int)
    red=(R-G>55)&(R>105)
    cyan=(G>105)&(B>105)&(R<G-12)
    dash=(R>150)&(G>105)&(B<140)
    return red|cyan|dash, red, cyan, dash

def uv_px(uv,W,H):
    return np.clip((uv[:,0]%1.0)*(W-1),0,W-1).astype(int), np.clip((uv[:,1]%1.0)*(H-1),0,H-1).astype(int)

def raster(tris,UV,W,H,tol=0.03):
    mask=np.zeros((H,W),bool)
    for t in tris:
        pts=[(float(UV[i,0]%1.0)*(W-1),float(UV[i,1]%1.0)*(H-1)) for i in t]
        ax,ay=pts[0]; bx,by=pts[1]; cx,cy=pts[2]
        den=(by-cy)*(ax-cx)+(cx-bx)*(ay-cy)
        if abs(den)<1e-9: continue
        x0=max(0,int(np.floor(min(ax,bx,cx)))); x1=min(W-1,int(np.ceil(max(ax,bx,cx))))
        y0=max(0,int(np.floor(min(ay,by,cy)))); y1=min(H-1,int(np.ceil(max(ay,by,cy))))
        for yy in range(y0,y1+1):
            for xx in range(x0,x1+1):
                l1=((by-cy)*(xx-cx)+(cx-bx)*(yy-cy))/den
                l2=((cy-ay)*(xx-cx)+(ax-cx)*(yy-cy))/den
                l3=1.0-l1-l2
                if l1>-tol and l2>-tol and l3>-tol: mask[yy,xx]=True
    return mask

def main(path):
    js,bin_=load_glb(path)
    pr=js['meshes'][0]['primitives'][0]
    P=acc(js,bin_,pr['attributes']['POSITION']).astype(np.float64)
    UV=acc(js,bin_,pr['attributes']['TEXCOORD_0']).astype(np.float64)
    idx=acc(js,bin_,pr['indices']).astype(np.int64).reshape(-1,3)
    nv=len(P)
    parent=np.arange(nv)
    def find(a):
        while parent[a]!=a: parent[a]=parent[parent[a]]; a=parent[a]
        return a
    for t in idx:
        ra,rb,rc=find(t[0]),find(t[1]),find(t[2])
        parent[rb]=ra; parent[find(rc)]=find(ra)
    roots=np.array([find(i) for i in range(nv)])
    uniq,inv=np.unique(roots[idx[:,0]],return_inverse=True)

    tex_i=js['textures'][js['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']]['source']
    img_bv=js['images'][tex_i]['bufferView']
    bv=js['bufferViews'][img_bv]; s=bv.get('byteOffset',0)
    img=Image.open(io.BytesIO(bin_[s:s+bv['byteLength']])).convert('RGB')
    tex=np.asarray(img).astype(np.uint8)
    H,W,_=tex.shape
    bad,red,cyan,dash=band_paint(tex)

    keep=np.ones(len(idx),bool)
    # 1. leftover band slivers
    keep &= ~np.isin(inv,np.array(sorted(FLECKS)))
    print('band slivers dropped: %d tris'%int((~keep).sum()))

    cap=np.zeros(len(idx),bool)
    for k in CAP:
        cap |= (inv==k)
    pos=P[idx].mean(axis=1)
    az=np.degrees(np.arctan2(pos[:,0],pos[:,2]))
    # 2. side locks: cap below the crown line beside the face
    locks=cap&(np.abs(az)>=40.0)&(np.abs(az)<=126.0)&(pos[:,1]<1.436)
    keep &= ~locks
    print('side-lock tris cut: %d'%int(locks.sum()))

    # 3. band paint inside the cap's own UV footprint
    capmask=raster(idx[cap],UV,W,H)
    for _ in range(2):
        g=capmask.copy()
        g[1:,:]|=capmask[:-1,:]; g[:-1,:]|=capmask[1:,:]; g[:,1:]|=capmask[:,:-1]; g[:,:-1]|=capmask[:,1:]
        capmask=g
    fill=capmask&bad
    rgb=np.asarray(img).astype(np.float64)
    unknown=fill.copy(); known=capmask&~unknown
    for it in range(400):
        if not unknown.any(): break
        accr=np.zeros((H,W,3)); cnt=np.zeros((H,W))
        for dy,dx in ((-1,0),(1,0),(0,-1),(0,1),(-1,-1),(1,1),(-1,1),(1,-1)):
            sh=np.zeros((H,W),bool); src=np.zeros((H,W,3))
            ys0=max(0,dy); ys1=H+min(0,dy); xs0=max(0,dx); xs1=W+min(0,dx)
            sh[ys0:ys1,xs0:xs1]=known[max(0,-dy):H-max(0,dy),max(0,-dx):W-max(0,dx)]
            src[ys0:ys1,xs0:xs1]=rgb[max(0,-dy):H-max(0,dy),max(0,-dx):W-max(0,dx)]
            accr+=src*sh[...,None]; cnt+=sh
        can=unknown&(cnt>0)
        if not can.any(): break
        rgb[can]=accr[can]/cnt[can,None]
        unknown[can]=False; known=known|can
    print('band texels inpainted: %d'%int(fill.sum()))

    # 4. eye sockets: lift the painted shadow towards the cheek colour
    face=(inv==FACE)
    eye3d=face&(np.abs(pos[:,0])>0.012)&(np.abs(pos[:,0])<0.078)&(pos[:,1]>1.395)&(pos[:,1]<1.500)
    cheek3d=face&(np.abs(pos[:,0])>0.020)&(np.abs(pos[:,0])<0.070)&(pos[:,1]>1.352)&(pos[:,1]<1.398)
    eyemask=raster(idx[eye3d],UV,W,H,tol=0.0)
    facemask=raster(idx[face],UV,W,H,tol=0.0)
    fl=rgb[...,0]*0.30+rgb[...,1]*0.59+rgb[...,2]*0.11
    bright=facemask&(fl>=np.percentile(fl[facemask],78))
    cheek=np.median(rgb[bright],axis=0)
    print('cheek reference rgb',cheek.round(0),'eye mask texels',int(eyemask.sum()))
    lum=rgb[...,0]*0.30+rgb[...,1]*0.59+rgb[...,2]*0.11
    clum=cheek[0]*0.30+cheek[1]*0.59+cheek[2]*0.11
    lift=eyemask&(lum<clum*0.95)
    w=np.clip((clum*0.98-lum)/np.maximum(clum*0.98,1.0),0.0,1.0)
    w=w*0.92
    for c in range(3):
        ch=rgb[...,c]
        ch[lift]=ch[lift]*(1.0-w[lift])+cheek[c]*w[lift]
    print('eye-socket texels lifted: %d'%int(lift.sum()))
    out=rgb.clip(0,255).astype(np.uint8)
    b2,_,_,_=band_paint(out)
    print('band paint left in cap mask: %d'%int((capmask&b2).sum()))
    buf=io.BytesIO(); Image.fromarray(out).save(buf,format='PNG'); newimg=buf.getvalue()

    segs=[bytearray(bin_[b.get('byteOffset',0):b.get('byteOffset',0)+b['byteLength']]) for b in js['bufferViews']]
    segs[img_bv]=bytearray(newimg)
    newidx=idx[keep].reshape(-1).astype(np.uint32)
    js['bufferViews'].append({'buffer':0,'byteOffset':0,'byteLength':len(newidx.tobytes()),'target':34963})
    segs.append(bytearray(newidx.tobytes()))
    js['accessors'].append({'bufferView':len(js['bufferViews'])-1,'componentType':5125,
        'count':int(newidx.size),'type':'SCALAR','max':[int(newidx.max())],'min':[int(newidx.min())]})
    pr['indices']=len(js['accessors'])-1
    nb=rebuild_bin(js,segs)
    write_glb(path,js,nb)
    print('kept %d of %d tris'%(int(keep.sum()),len(idx)))
    print('wrote',path)

main(sys.argv[1])
