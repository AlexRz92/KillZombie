# Prepara las bestias: pesos de movimiento por vertice, repintado oscuro y mapa de brillo.
import sys,json,struct,os,io,numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from insp import SRC,load,img
from PIL import Image,ImageFilter
OUT=sys.argv[1]; os.makedirs(OUT,exist_ok=True); only=sys.argv[2:]
S=1024
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
rng=np.random.RandomState(7); L=rng.rand(32,32,32)
def noise(p):
    i=np.floor(p).astype(int); f=p-i; f=f*f*(3-2*f); r=0
    for dx in (0,1):
        for dy in (0,1):
            for dz in (0,1):
                w=(f[...,0] if dx else 1-f[...,0])*(f[...,1] if dy else 1-f[...,1])*(f[...,2] if dz else 1-f[...,2])
                r=r+w*L[(i[...,0]+dx)%32,(i[...,1]+dy)%32,(i[...,2]+dz)%32]
    return r
def cracks(p,fr,w):
    q=p*fr; q=q+(np.stack([noise(q*1.7+k*9.1) for k in range(3)],-1)-.5)*.9
    a=np.abs(noise(q)-.5)*2; b=np.abs(noise(q*2.1+5)-.5)*2
    c=np.clip(1-a/w,0,1); d=np.clip(1-b/(w*.7),0,1)*.6
    m=ss(.38,.62,noise(p*fr*.45+3))   # a manchas, no por todo el cuerpo
    return np.maximum(c,d)*m
# altura final en unidades del juego
CFG={
 'sable':dict(h=1.15,hip=.52,mid=.1,tail=-.55,neck=.45,rad=.62),
 'guiverno':dict(h=1.75,wing=(.13,.45),hip=0,mid=0,tail=-.25,neck=.2,rad=.7),
 'fenix':dict(h=1.7,wing=(.09,.30),hip=0,mid=0,tail=-9,neck=.2,rad=.7),
 'mamut':dict(h=1.55,hip=.38,mid=0,tail=-.95,neck=.35,rad=.9),
 'hidra':dict(h=1.55,hip=.30,mid=.12,tail=-.3,neck=.25,rad=.8),
 'dragon':dict(h=2.15,wing=(.13,.55),hip=.30,mid=.02,tail=-.25,neck=.15,rad=.9),
}
EYES=json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'eyes.json')))
def hexc(h): return np.array([int(h[i:i+2],16)/255 for i in (0,2,4)])
for n,f in SRC.items():
    if only and n not in only: continue
    c=CFG[n]; j,bn,acc=load(f); p=j['meshes'][0]['primitives'][0]; at=p['attributes']
    P=acc(at['POSITION']).astype(np.float32); Nn=acc(at['NORMAL']).astype(np.float32); U=acc(at['TEXCOORD_0']).astype(np.float32); I=acc(p['indices']).reshape(-1,3).astype(np.uint32)
    lo,hi=P.min(0),P.max(0); k=c['h']/(hi[1]-lo[1]); P=(P-[(lo[0]+hi[0])/2,lo[1],(lo[2]+hi[2])/2])*k
    P=P.astype(np.float32); H=c['h']; x,y,z=P[:,0],P[:,1],P[:,2]
    Z=max(-z.min(),z.max())
    wing=np.zeros(len(P))
    if 'wing' in c:
        a,b=c['wing']; a*=H; X=np.abs(x).max(); body=ss(.16*H,.30*H,y)
        wing=np.clip((np.abs(x)-a)/(X-a),0,1)*body
        if n=='dragon': wing*=ss(.32*H,.48*H,y+np.abs(x)*.25)
        if n=='guiverno': wing*=ss(-.65,-.2,z/Z)
    leg=np.zeros(len(P)); ph=np.zeros(len(P))
    if c['hip']>0:
        leg=1-ss(0,c['hip']*H*1.15,y); front=z>c['mid']*Z*0+ (0.05*Z if n!='dragon' else 0.0)
        leg*=ss(c['tail']*Z-.12*Z,c['tail']*Z+.05*Z,z) if n in('hidra','dragon') else 1
        if n=='mamut': leg*=1-ss(.62*Z,.72*Z,z)   # trompa
        ph=np.where(front,0,.5)+np.where(x>0,.0,.12 if n in('sable','dragon') else .25)
    head=ss(c['neck']*Z,.95*Z,z+ (y-H*.5)*.5 if n in('guiverno','dragon','hidra','fenix') else z)*ss(.25*H,.5*H,y)*(1-wing)
    tail=1-ss(-1.0*Z,c['tail']*Z,z)
    # mapa de posiciones en la textura
    T=img(j,bn,j['materials'][p['material']]['pbrMetallicRoughness']['baseColorTexture']['index']).resize((S,S),Image.LANCZOS)
    A=np.asarray(T).astype(np.float32)/255
    PM=np.zeros((S,S,3),np.float32); M=np.zeros((S,S),bool); UV=(U%1.0)*S-.5
    for t in I:
        q=UV[t]
        if np.ptp(q,0).max()>S*.5: continue
        x0,y0=np.floor(q.min(0)-1).astype(int); x1,y1=np.ceil(q.max(0)+1).astype(int); x0,y0=max(x0,0),max(y0,0); x1,y1=min(x1,S-1),min(y1,S-1)
        d=(q[1,1]-q[2,1])*(q[0,0]-q[2,0])+(q[2,0]-q[1,0])*(q[0,1]-q[2,1])
        if abs(d)<1e-6 or x1<x0 or y1<y0: continue
        gx,gy=np.meshgrid(np.arange(x0,x1+1),np.arange(y0,y1+1))
        a=((q[1,1]-q[2,1])*(gx-q[2,0])+(q[2,0]-q[1,0])*(gy-q[2,1]))/d; b=((q[2,1]-q[0,1])*(gx-q[2,0])+(q[0,0]-q[2,0])*(gy-q[2,1]))/d; g=1-a-b
        e=1.5/np.sqrt(abs(d)); m=(a>-e)&(b>-e)&(g>-e)
        v=a[...,None]*P[t[0]]+b[...,None]*P[t[1]]+g[...,None]*P[t[2]]
        PM[y0:y1+1,x0:x1+1][m]=v[m]; M[y0:y1+1,x0:x1+1]|=m
    lum=(A*[.3,.59,.11]).sum(-1,keepdims=True); sat=A.max(-1)-A.min(-1); Y=PM[...,1]/H
    def ramp(l,cs):
        l=np.clip(l[...,0],0,1)*(len(cs)-1); i=np.minimum(l.astype(int),len(cs)-2); f=(l-i)[...,None]; C=np.array([hexc(q) for q in cs]); return C[i]*(1-f)+C[i+1]*f
    E=np.zeros_like(A); W=M[...,None]
    if n=='sable':
        B=ramp(np.clip((lum-.08)*1.25,0,1),['07070c','1b1a26','3a3648','8a8294','efe6da'])
        cr=cracks(PM,5.5,.10)*ss(.18,.4,Y)*ss(1.12,.92,PM[...,2]);  # la cara queda limpia
        X=PM[...,0]; fg=((PM[...,1]<.785)&(PM[...,1]>.62)&(PM[...,2]>1.0)&(((X>-.17)&(X<-.112))|((X>-.058)&(X<.012))))[...,None]; B=np.where(fg,hexc('fff4dc'),B); E+=fg*hexc('fff0d0')*.22
        E+=cr[...,None]*hexc('ff2a10')*1.0; B*=1-.6*cr[...,None]
    if n=='guiverno':
        warm=np.clip((A[...,0]-A[...,2])*3,0,1)[...,None]
        B=ramp(np.clip((lum-.05)*1.25,0,1),['05080a','12251f','23483a','7fa58a','e8f0d8'])*(1-warm)+ramp(np.clip(lum*1.3,0,1),['0c1a05','2f5a0c','8fd418','e6ff7a'])*warm
        E+=warm*np.clip(lum-.18,0,1)*hexc('7dff20')*.9
    if n=='fenix':
        B=np.clip(A*1.02,0,1)*[1,.92,.95]; E+=A*np.clip((lum-.22)*1.7,0,1)*.95
    if n=='mamut':
        white=np.clip((lum-.55)*4,0,1)*(sat[...,None]<.45)
        B=ramp(np.clip((lum-.05)*1.7,0,1),['070b16','142036','2c4664','6f9cc0','e6f6ff'])*(1-white)+hexc('f2f8ff')*white
        fr=ss(.62,.95,Y)[...,None]*np.clip(noise(PM*9),0,1)[...,None]; B=B*(1-.55*fr)+hexc('d8f0ff')*.55*fr
        cr=cracks(PM,3.6,.10)*ss(.12,.3,Y); E+=cr[...,None]*hexc('38c8ff')*1.0
    if n=='hidra':
        red=np.clip((A[...,0]-A[...,1]*1.35)*5,0,1)[...,None]
        B=ramp(np.clip((lum-.05)*1.5,0,1),['0a0610','25123a','4c2670','a884c0','f2e6d8'])*(1-red)+ramp(np.clip(lum*2.2,0,1),['1a0512','7a0f4a','ff3aa0'])*red
        cr=cracks(PM,4.2,.08)*ss(.1,.3,Y); E+=cr[...,None]*hexc('c030ff')*.9+red*np.clip(lum*1.6,0,1)*hexc('ff2a90')*.45
    if n=='dragon':
        w=np.clip((lum-.6)*5,0,1)
        B=ramp(np.clip((lum-.04)*1.55,0,1),['0a0405','2a0a0a','7a1410','e0481c','ffd08a'])*(1-w)+hexc('ffeccc')*w
        cr=cracks(PM,3.4,.10)*ss(.06,.2,Y); E+=cr[...,None]*hexc('ff7a10')*1.1; B*=1-.5*cr[...,None]
        mem=ss(.35,.8,np.abs(PM[...,0]))*ss(.45,.6,Y); E+=(mem*np.clip(lum[...,0]-.2,0,1))[...,None]*hexc('ff4a08')*.9
    for e in EYES.get(n,{}).get('at',[]):
        ax=e.index(None); o=[a for a in range(3) if a!=ax]   # el eje que falta: el punto mas salido de la piel
        near=M&(np.abs(PM[...,o[0]]-e[o[0]])<.014)&(np.abs(PM[...,o[1]]-e[o[1]])<.014); assert near.any(),(n,e)
        e=list(e); e[ax]=PM[near][:,ax].max()
        d=np.linalg.norm(PM-np.array(e[:3]),axis=-1)/e[3]; g=np.where(M,np.clip(1-d,0,1),0)[...,None]; col=hexc(EYES[n]['col'])
        g=ss(0,.55,g); E=E*(1-g)+col*g*1.3; B=B*(1-g)+(col*.6+.4)*g
    def fill(X):   # relleno fuera de las islas para que no se vean costuras
        X=np.where(W,X,0).astype(np.float32); m=W.astype(np.float32)
        for r in range(6):
            q=X.copy(); w=m.copy()
            for d in((1,0),(-1,0),(0,1),(0,-1)): q+=np.roll(X,d,(0,1)); w+=np.roll(m,d,(0,1))
            new=(m==0)&(w>0); X=np.where(new,q/np.maximum(w,1),X); m=np.where(new,1,m)
        return Image.fromarray((np.clip(X,0,1)*255).astype(np.uint8))
    pics=[]   # dentro del .glb: asi Godot les hace versiones reducidas para verlas de lejos
    for im,qu in((fill(B),90),(fill(E).resize((512,512),Image.LANCZOS),88)):
        o=io.BytesIO(); im.save(o,'JPEG',quality=qu); pics.append(o.getvalue()+b'\0'*(-len(o.getvalue())%4))
    col=np.stack([wing,leg,ph%1.0,np.ones(len(P))],-1).astype(np.float32); u2=np.stack([head,tail],-1).astype(np.float32)
    bl=[]; views=[]; ac=[]; off=0
    for arr,ty,ct,tg in[(P,'VEC3',5126,34962),(Nn,'VEC3',5126,34962),(U,'VEC2',5126,34962),(u2,'VEC2',5126,34962),(col,'VEC4',5126,34962),(I.reshape(-1,1),'SCALAR',5125,34963)]:
        b=arr.tobytes(); views.append(dict(buffer=0,byteOffset=off,byteLength=len(b),target=tg)); a=dict(bufferView=len(ac),componentType=ct,count=len(arr),type=ty)
        if len(ac)==0: a.update(min=P.min(0).tolist(),max=P.max(0).tolist())
        ac.append(a); bl.append(b); off+=len(b)
    for b in pics: views.append(dict(buffer=0,byteOffset=off,byteLength=len(b))); bl.append(b); off+=len(b)
    js=dict(images=[dict(name=n+'_piel',mimeType='image/jpeg',bufferView=6),dict(name=n+'_brillo',mimeType='image/jpeg',bufferView=7)],textures=[dict(source=0),dict(source=1)],asset=dict(version='2.0',generator='KillZone beasts (Grab3D, CC0)'),scene=0,scenes=[dict(nodes=[0])],nodes=[dict(name='body',mesh=0)],materials=[dict(name='beast',pbrMetallicRoughness=dict(baseColorTexture=dict(index=0),metallicFactor=0),emissiveTexture=dict(index=1),emissiveFactor=[1,1,1])],meshes=[dict(name=n,primitives=[dict(attributes=dict(POSITION=0,NORMAL=1,TEXCOORD_0=2,TEXCOORD_1=3,COLOR_0=4),indices=5,material=0)])],accessors=ac,bufferViews=views,buffers=[dict(byteLength=off)])
    jb=json.dumps(js).encode(); jb+=b' '*(-len(jb)%4); bb=b''.join(bl); bb+=b'\0'*(-len(bb)%4)
    open(f'{OUT}/{n}.glb','wb').write(struct.pack('<III',0x46546C67,2,28+len(jb)+len(bb))+struct.pack('<II',len(jb),0x4E4F534A)+jb+struct.pack('<II',len(bb),0x4E4942)+bb)
    print(n,P.min(0).round(2),P.max(0).round(2))
