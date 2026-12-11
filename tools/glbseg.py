import json,struct,sys
import numpy as np
from PIL import Image, ImageDraw

def load_glb(path):
    d=open(path,'rb').read()
    off=12; js=None; bin_=None
    while off<len(d):
        clen,ctype=struct.unpack('<II',d[off:off+8]); off+=8
        if ctype==0x4E4F534A: js=json.loads(d[off:off+clen])
        elif ctype==0x004E4942: bin_=d[off:off+clen]
        off+=clen
    return js,bin_

CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}
NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def acc(js,bin_,i):
    a=js['accessors'][i]; bv=js['bufferViews'][a['bufferView']]
    n=NC[a['type']]; dt=CT[a['componentType']]
    start=bv.get('byteOffset',0)+a.get('byteOffset',0)
    arr=np.frombuffer(bin_,dtype=dt,count=a['count']*n,offset=start)
    return arr.reshape(a['count'],n) if n>1 else arr

def main(path):
    js,bin_=load_glb(path)
    pr=js['meshes'][0]['primitives'][0]
    P=acc(js,bin_,pr['attributes']['POSITION']).astype(np.float64)
    UV=acc(js,bin_,pr['attributes']['TEXCOORD_0']).astype(np.float64)
    idx=acc(js,bin_,pr['indices']).astype(np.int64).reshape(-1,3)
    # diffuse image
    img_i=js['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']
    src=js['textures'][img_i]['source']; bv=js['bufferViews'][js['images'][src]['bufferView']]
    s=bv.get('byteOffset',0); e=s+bv['byteLength']
    open('/tmp/mich_diffuse.png','wb').write(bin_[s:e])
    tex=np.asarray(Image.open('/tmp/mich_diffuse.png').convert('RGB')).astype(np.float64)
    H,W,_=tex.shape
    # union-find over index-sharing triangles -> UV islands
    parent=np.arange(len(P))
    def find(a):
        while parent[a]!=a:
            parent[a]=parent[parent[a]]; a=parent[a]
        return a
    def uni(a,b):
        ra,rb=find(a),find(b)
        if ra!=rb: parent[rb]=ra
    for t in idx:
        uni(t[0],t[1]); uni(t[1],t[2])
    roots=np.array([find(i) for i in range(len(P))])
    tri_root=roots[idx[:,0]]
    uniq,inv=np.unique(tri_root,return_inverse=True)
    print('islands',len(uniq),'tris',len(idx),'verts',len(P))
    rows=[]
    for k,r in enumerate(uniq):
        tm=inv==k
        vids=np.unique(idx[tm])
        p=P[vids]; uv=UV[vids]
        # mean texel color weighted by tri centroid uv
        tc=UV[idx[tm]].mean(axis=1)
        xs=np.clip((tc[:,0]%1.0)*(W-1),0,W-1).astype(int)
        ys=np.clip((tc[:,1]%1.0)*(H-1),0,H-1).astype(int)
        col=tex[ys,xs].mean(axis=0)
        rows.append(dict(k=int(k),tris=int(tm.sum()),verts=int(len(vids)),
            ymin=round(float(p[:,1].min()),3),ymax=round(float(p[:,1].max()),3),
            xmin=round(float(p[:,0].min()),3),xmax=round(float(p[:,0].max()),3),
            zmin=round(float(p[:,2].min()),3),zmax=round(float(p[:,2].max()),3),
            rgb=[int(v) for v in col],
            uvmin=[round(float(uv[:,0].min()),3),round(float(uv[:,1].min()),3)],
            uvmax=[round(float(uv[:,0].max()),3),round(float(uv[:,1].max()),3)]))
    rows.sort(key=lambda r:-r['tris'])
    for r in rows: print(r)
    # island map image
    im=Image.open('/tmp/mich_diffuse.png').convert('RGB'); dr=ImageDraw.Draw(im)
    rng=np.random.default_rng(7)
    cols={r['k']:tuple(int(v) for v in rng.integers(0,255,3)) for r in rows}
    for k,r in enumerate(uniq):
        tm=inv==k
        for t in idx[tm]:
            pts=[(float(UV[i,0])%1.0*W, (1.0-float(UV[i,1])%1.0)*H) for i in t]
            dr.polygon(pts,outline=cols[int(k)])
    for r in rows[:40]:
        c=UV[idx[inv==r['k']][:,0]].mean(axis=0)
        dr.text((float(c[0]%1.0)*W, (1.0-float(c[1])%1.0)*H), str(r['k']), fill=(255,0,255))
    im.save('/tmp/mich_islands.png')
    json.dump(rows,open('/tmp/mich_islands.json','w'),indent=1)
main(sys.argv[1] if len(sys.argv)>1 else 'repo/assets/Michelle.glb')
