import json,struct,sys,io,os,numpy as np
from PIL import Image,ImageDraw
B=os.environ.get('BEASTS','new-3d-game/game/assets/beasts')+'/'   # copia de github.com/Geres/new-3d-game
SRC={'devorador':B+'horror_monster.glb','guiverno':B+'wyvern.glb','fenix':B+'phoenix.glb','mamut':B+'mammoth.glb','sable':B+'sabertooth_tiger.glb','dragon':B+'dragon.glb','grifo':B+'griffin.glb','wendigo':B+'spirit_stag.glb','lobo':B+'../races/b_wolf.glb','corcel':B+'unicorn.glb'}
RIG={'licantropo':B+'werewolf.glb'}
CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}
N={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def load(f):
    b=open(f,'rb').read();n=struct.unpack('<I',b[12:16])[0];j=json.loads(b[20:20+n]);bn=b[28+n:]
    def acc(i):
        a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];t=CT[a['componentType']];c=N[a['type']]
        o=v.get('byteOffset',0)+a.get('byteOffset',0);st=v.get('byteStride',0);sz=np.dtype(t).itemsize*c
        if st and st!=sz: r=np.stack([np.frombuffer(bn,t,c,o+k*st) for k in range(a['count'])])
        else: r=np.frombuffer(bn,t,a['count']*c,o).reshape(-1,c)
        r=r.copy()
        if a.get('normalized'): r=r.astype(np.float32)/np.iinfo(t).max
        return r
    return j,bn,acc
def img(j,bn,ti):
    s=j['textures'][ti]; k=s.get('source',s.get('extensions',{}).get('EXT_texture_webp',{}).get('source')); v=j['bufferViews'][j['images'][k]['bufferView']]
    return Image.open(io.BytesIO(bn[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']])).convert('RGB')
if __name__=='__main__':
  sheet=Image.new('RGB',(6*260,3*260),'#222')
  for k,(n,f) in enumerate(SRC.items()):
    j,bn,acc=load(f)
    print(n,len(j['meshes']),[len(m['primitives']) for m in j['meshes']],[ {q:v for q,v in x.items() if q!='name'} for x in j['nodes']][:3],j.get('extensionsUsed'))
    p=j['meshes'][0]['primitives'][0];P=acc(p['attributes']['POSITION']);U=acc(p['attributes']['TEXCOORD_0']);m=j['materials'][p['material']]
    T=img(j,bn,m['pbrMetallicRoughness']['baseColorTexture']['index']);print('  tris',j['accessors'][p['indices']]['count']//3,'tex',T.size,list(p['attributes']),P.min(0).round(2),P.max(0).round(2))
    ta=np.asarray(T);C=ta[np.clip((U[:,1]%1*T.size[1]).astype(int),0,T.size[1]-1),np.clip((U[:,0]%1*T.size[0]).astype(int),0,T.size[0]-1)]
    lo,hi=P.min(0),P.max(0);s=240/(hi-lo).max();d=ImageDraw.Draw(sheet)
    for r,(a,b_,c,sg) in enumerate([(0,1,2,1),(2,1,0,1),(0,2,1,1)]):
        for q in np.argsort(P[:,c]*sg):
            x=k*260+130+(P[q,a]-(lo[a]+hi[a])/2)*s;y=r*260+(250-(P[q,b_]-lo[b_])*s if b_==1 else 130-(P[q,2]-(lo[2]+hi[2])/2)*s)
            d.rectangle([x-1,y-1,x+1,y+1],fill=tuple(C[q]))
  sheet.save('beasts/insp.jpg')
