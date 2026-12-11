import json,struct,sys,io
import numpy as np
from PIL import Image, ImageDraw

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

GROUPS=[
 ('lensblack',[51,54],(255,0,0)),
 ('lensred',[49,50,52,53],(0,255,0)),
 ('earred',[73,77],(0,90,255)),
 ('bandred',[75,78],(255,255,0)),
 ('puffouter',[24,34],(255,0,255)),
 ('puffback',[27,28],(0,255,255)),
 ('pufftop',[45,23,26,29],(255,140,0)),
 ('sidemass',[36,39,42,43,44,40,25,20],(255,255,255)),
]

def main(src,dst):
    js,bin_=load_glb(src)
    pr=js['meshes'][0]['primitives'][0]
    UV=acc(js,bin_,pr['attributes']['TEXCOORD_0']).astype(np.float64)
    idx=acc(js,bin_,pr['indices']).astype(np.int64).reshape(-1,3)
    nv=js['accessors'][pr['attributes']['POSITION']]['count']
    uniq,inv=islands(idx,nv)
    id2k={int(k):i for i,k in enumerate(uniq)}
    S=512
    im=Image.new('RGB',(S,S),(110,110,110)); dr=ImageDraw.Draw(im)
    for name,ids,col in GROUPS:
        for k in ids:
            j=id2k.get(k)
            if j is None:
                print('missing island',k); continue
            for t in idx[inv==j]:
                pts=[(float(UV[i,0])%1.0*(S-1),(1.0-float(UV[i,1])%1.0)*(S-1)) for i in t]
                dr.polygon(pts,fill=col)
    print('groups painted')
    buf=io.BytesIO(); im.save(buf,'PNG'); png=buf.getvalue()
    while len(bin_)%4: bin_+=b'\x00'
    off=len(bin_); bin_=bin_+png
    while len(bin_)%4: bin_+=b'\x00'
    js['bufferViews'].append({'buffer':0,'byteOffset':off,'byteLength':len(png)})
    src_i=js['textures'][js['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']]['source']
    js['images'][src_i]={'name':'dbg','mimeType':'image/png','bufferView':len(js['bufferViews'])-1}
    js['buffers'][0]['byteLength']=len(bin_)
    jb=json.dumps(js,separators=(',',':')).encode()
    while len(jb)%4: jb+=b' '
    out=struct.pack('<III',0x46546C67,2,12+8+len(jb)+8+len(bin_))
    out+=struct.pack('<II',len(jb),0x4E4F534A)+jb
    out+=struct.pack('<II',len(bin_),0x004E4942)+bin_
    open(dst,'wb').write(out)
    im.save('/downloads/dbg_tex.png')
    print('wrote',dst)
    for name,ids,col in GROUPS: print(' ',name,col,ids)
main(sys.argv[1],sys.argv[2])
