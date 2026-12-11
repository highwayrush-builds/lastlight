import json,struct,sys
import numpy as np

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

def islands(idx,nverts):
    parent=np.arange(nverts)
    def find(a):
        while parent[a]!=a: parent[a]=parent[parent[a]]; a=parent[a]
        return a
    for t in idx:
        ra,rb,rc=find(t[0]),find(t[1]),find(t[2])
        parent[rb]=ra
        parent[find(rc)]=find(ra)
    roots=np.array([find(i) for i in range(nverts)])
    tri_root=roots[idx[:,0]]
    uniq,inv=np.unique(tri_root,return_inverse=True)
    return uniq,inv

def main(src,dst,drop):
    js,bin_=load_glb(src)
    pr=js['meshes'][0]['primitives'][0]
    idx=acc(js,bin_,pr['indices']).astype(np.int64).reshape(-1,3)
    nv=js['accessors'][pr['attributes']['POSITION']]['count']
    uniq,inv=islands(idx,nv)
    keep=~np.isin(inv,np.array(sorted(drop)))
    newidx=idx[keep].reshape(-1).astype(np.uint32)
    print('kept',int(keep.sum()),'of',len(idx),'tris')
    blob=newidx.tobytes()
    while len(bin_)%4: bin_+=b'\x00'
    bv_off=len(bin_)
    bin_=bin_+blob
    while len(bin_)%4: bin_+=b'\x00'
    js['bufferViews'].append({'buffer':0,'byteOffset':bv_off,'byteLength':len(blob),'target':34963})
    js['accessors'].append({'bufferView':len(js['bufferViews'])-1,'componentType':5125,'count':int(newidx.size),'type':'SCALAR','max':[int(newidx.max())],'min':[int(newidx.min())]})
    pr['indices']=len(js['accessors'])-1
    js['buffers'][0]['byteLength']=len(bin_)
    jb=json.dumps(js,separators=(',',':')).encode()
    while len(jb)%4: jb+=b' '
    out=struct.pack('<III',0x46546C67,2,12+8+len(jb)+8+len(bin_))
    out+=struct.pack('<II',len(jb),0x4E4F534A)+jb
    out+=struct.pack('<II',len(bin_),0x004E4942)+bin_
    open(dst,'wb').write(out)
    print('wrote',dst,len(out))

if __name__=='__main__':
    main(sys.argv[1],sys.argv[2],[int(x) for x in sys.argv[3].split(',')] if len(sys.argv)>3 and sys.argv[3] else [])
