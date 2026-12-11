import json,struct,sys,io
import numpy as np
from PIL import Image

def load_glb(path):
    d=open(path,'rb').read(); off=12; js=None; bin_=None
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

def islands(idx,nv):
    parent=np.arange(nv)
    def find(a):
        while parent[a]!=a: parent[a]=parent[parent[a]]; a=parent[a]
        return a
    for t in idx:
        ra,rb,rc=find(t[0]),find(t[1]),find(t[2])
        parent[rb]=ra; parent[find(rc)]=find(ra)
    roots=np.array([find(i) for i in range(nv)])
    return np.unique(roots[idx[:,0]],return_inverse=True)

def main(src,dst,drop_islands):
    js,bin_=load_glb(src)
    pr=js['meshes'][0]['primitives'][0]
    P=acc(js,bin_,pr['attributes']['POSITION']).astype(np.float64)
    UV=acc(js,bin_,pr['attributes']['TEXCOORD_0']).astype(np.float64)
    idx=acc(js,bin_,pr['indices']).astype(np.int64).reshape(-1,3)
    nv=len(P)
    uniq,inv=islands(idx,nv)
    keep=np.ones(len(idx),bool)
    if drop_islands:
        keep &= ~np.isin(inv,np.array(sorted(drop_islands)))
    ti=js['textures'][js['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']]['source']
    bv=js['bufferViews'][js['images'][ti]['bufferView']]
    tex=np.asarray(Image.open(io.BytesIO(bin_[bv.get('byteOffset',0):bv.get('byteOffset',0)+bv['byteLength']])).convert('RGB')).astype(np.float64)
    H,W,_=tex.shape
    pos=P[idx].mean(axis=1); uv=UV[idx].mean(axis=1)
    xs=np.clip((uv[:,0]%1.0)*(W-1),0,W-1).astype(int)
    ys=np.clip((uv[:,1]%1.0)*(H-1),0,H-1).astype(int)
    col=tex[ys,xs]
    R,G,B=col[:,0],col[:,1],col[:,2]
    head=pos[:,1]>1.395
    side=(np.abs(pos[:,0])>0.092)|(pos[:,1]>1.585)
    bandred=(R-G>108)&(R>120)&(B<110)
    teal=(G>135)&(B>135)&(R<150)
    bright=((R>195)&(G>160)&(B<130))|((R>200)&(B<130)&(G>115))
    red=keep&head&side&(bandred|teal|bright)
    red=red|(keep&(pos[:,1]>1.500)&(bandred|teal|bright))
    hard=keep&(pos[:,1]>1.402)&(pos[:,1]<1.600)&(np.abs(pos[:,0])>0.092)
    red=red|hard
    print('hard side removed',int(hard.sum()))
    print('band-red removed',int(red.sum()))
    keep &= ~red
    newidx=idx[keep].reshape(-1).astype(np.uint32)
    print('kept',int(keep.sum()),'of',len(idx))
    blob=newidx.tobytes()
    while len(bin_)%4: bin_+=b'\x00'
    off=len(bin_); bin_=bin_+blob
    while len(bin_)%4: bin_+=b'\x00'
    js['bufferViews'].append({'buffer':0,'byteOffset':off,'byteLength':len(blob),'target':34963})
    js['accessors'].append({'bufferView':len(js['bufferViews'])-1,'componentType':5125,'count':int(newidx.size),'type':'SCALAR','max':[int(newidx.max())],'min':[int(newidx.min())]})
    pr['indices']=len(js['accessors'])-1
    js['buffers'][0]['byteLength']=len(bin_)
    jb=json.dumps(js,separators=(',',':')).encode()
    while len(jb)%4: jb+=b' '
    out=struct.pack('<III',0x46546C67,2,12+8+len(jb)+8+len(bin_))
    out+=struct.pack('<II',len(jb),0x4E4F534A)+jb
    out+=struct.pack('<II',len(bin_),0x004E4942)+bin_
    open(dst,'wb').write(out)
    print('wrote',dst)

drop=[int(x) for x in sys.argv[3].split(',')] if len(sys.argv)>3 and sys.argv[3] else []
main(sys.argv[1],sys.argv[2],drop)
