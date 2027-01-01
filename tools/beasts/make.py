# Prepara las bestias: pesos de movimiento por vertice, repintado oscuro y mapa de brillo.
import sys,json,struct,os,io,numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from insp import SRC,RIG,load,img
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
 'devorador':dict(h=2.0,hip=0,mid=0,tail=-9,neck=9,rad=.6),
 'grifo':dict(h=1.55,wing=(.16,.42),hip=.30,mid=0,tail=-.45,neck=.25,rad=.8),
 'wendigo':dict(h=1.95,hip=.42,mid=0,tail=-.75,neck=.3,rad=.7),
 'corcel':dict(h=1.75,hip=.42,mid=0,tail=-.55,neck=.4,rad=.7),
 'lobo':dict(h=1.35,hip=.48,mid=0,tail=-.7,neck=.35,rad=.7),
 'dragon':dict(h=2.15,wing=(.13,.55),hip=.30,mid=.02,tail=-.25,neck=.15,rad=.9),
}
EYES=json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'eyes.json')))
def hexc(h): return np.array([int(h[i:i+2],16)/255 for i in (0,2,4)])
def rigged(n,f):
    # los que traen esqueleto: se conserva todo y solo se cambia la pintura
    j,bn,acc=load(f); m=j['meshes'][0]['primitives'][0]; P=acc(m['attributes']['POSITION']).astype(np.float32); U=acc(m['attributes']['TEXCOORD_0']).astype(np.float32); I=acc(m['indices']).reshape(-1,3)
    mt=j['materials'][m['material']]; ti=mt['pbrMetallicRoughness']['baseColorTexture']['index']; A=np.asarray(img(j,bn,ti).resize((S,S),Image.LANCZOS)).astype(np.float32)/255
    lo,hi=P.min(0),P.max(0); up=int(np.argmax(hi-lo)); H=hi[up]-lo[up]; P=(P-[(lo[k]+hi[k])/2 if k!=up else lo[k] for k in range(3)])/H; print(n,'arriba=',up,(hi-lo).round(2))
    if up==2: P=np.stack([P[:,0],P[:,2],-P[:,1]],1)
    PM,M=posmap(P,U,I); W=M[...,None]; Y=PM[...,1]; lum=(A*[.3,.59,.11]).sum(-1,keepdims=True); E=np.zeros_like(A)
    B,E=PAINT[n](A,lum,PM,Y,E)
    for e in EYES.get(n,{}).get('at',[]): B,E=eye(n,e,PM,M,B,E)
    o=[]
    for X,z,q in((B,S,90),(E,512,88)):
        b=io.BytesIO(); fill(X,W).resize((z,z),Image.LANCZOS).save(b,'JPEG',quality=q); o.append(b.getvalue()+b'\0'*(-len(b.getvalue())%4))
    # solo quedan los datos que usa el modelo
    use=set(); 
    for me in j['meshes']:
        for p in me['primitives']:
            p['attributes'].pop('TANGENT',None); use|=set(p['attributes'].values())|{p['indices']}
    for k in j['skins']: use.add(k['inverseBindMatrices'])
    for an in j['animations']:
        for q in an['samplers']: use|={q['input'],q['output']}
    use=sorted(use); mp={u:i for i,u in enumerate(use)}; views=[]; bl=[]; off=0; ac=[]
    for u in use:
        a=j['accessors'][u]; b=acc_raw(j,bn,u); v=dict(buffer=0,byteOffset=off,byteLength=len(b)); b+=b'\0'*(-len(b)%4); a=dict(a); a.pop('byteOffset',None); a['bufferView']=len(views); views.append(v); ac.append(a); bl.append(b); off+=len(b)
    for b in o: views.append(dict(buffer=0,byteOffset=off,byteLength=len(b))); bl.append(b); off+=len(b)
    for me in j['meshes']:
        for p in me['primitives']: p['attributes']={k:mp[v] for k,v in p['attributes'].items()}; p['indices']=mp[p['indices']]; p['material']=0
    for k in j['skins']: k['inverseBindMatrices']=mp[k['inverseBindMatrices']]
    for an in j['animations']:
        for q in an['samplers']: q['input']=mp[q['input']]; q['output']=mp[q['output']]
    j.update(accessors=ac,bufferViews=views,buffers=[dict(byteLength=off)],images=[dict(name=n+'_piel',mimeType='image/jpeg',bufferView=len(use)),dict(name=n+'_brillo',mimeType='image/jpeg',bufferView=len(use)+1)],textures=[dict(source=0),dict(source=1)],
        materials=[dict(name='beast',pbrMetallicRoughness=dict(baseColorTexture=dict(index=0),metallicFactor=0),emissiveTexture=dict(index=1),emissiveFactor=[1,1,1])]); j.pop('samplers',None)
    for k in('extensionsUsed','extensionsRequired'): j.pop(k,None)
    write(f'{OUT}/{n}.glb',j,bl)
def acc_raw(j,bn,i):
    a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];sz=np.dtype({5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}[a['componentType']]).itemsize*{'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
    o=v.get('byteOffset',0)+a.get('byteOffset',0);st=v.get('byteStride',0) or sz
    return b''.join(bn[o+k*st:o+k*st+sz] for k in range(a['count'])) if st!=sz else bn[o:o+a['count']*sz]
def write(path,js,bl):
    jb=json.dumps(js).encode(); jb+=b' '*(-len(jb)%4); bb=b''.join(bl); bb+=b'\0'*(-len(bb)%4)
    open(path,'wb').write(struct.pack('<III',0x46546C67,2,28+len(jb)+len(bb))+struct.pack('<II',len(jb),0x4E4F534A)+jb+struct.pack('<II',len(bb),0x4E4942)+bb)
def ramp(l,cs):
    l=np.clip(l[...,0],0,1)*(len(cs)-1); i=np.minimum(l.astype(int),len(cs)-2); f=(l-i)[...,None]; C=np.array([hexc(q) for q in cs]); return C[i]*(1-f)+C[i+1]*f
def posmap(P,U,I):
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
        PM[y0:y1+1,x0:x1+1][m]=(a[...,None]*P[t[0]]+b[...,None]*P[t[1]]+g[...,None]*P[t[2]])[m]; M[y0:y1+1,x0:x1+1]|=m
    return PM,M
def fill(X,W):   # relleno fuera de las islas para que no se vean costuras
    X=np.where(W,X,0).astype(np.float32); m=W.astype(np.float32)
    for r in range(6):
        q=X.copy(); w=m.copy()
        for d in((1,0),(-1,0),(0,1),(0,-1)): q+=np.roll(X,d,(0,1)); w+=np.roll(m,d,(0,1))
        new=(m==0)&(w>0); X=np.where(new,q/np.maximum(w,1),X); m=np.where(new,1,m)
    return Image.fromarray((np.clip(X,0,1)*255).astype(np.uint8))
def eye(n,e,PM,M,B,E):
    if None in e:   # el eje que falta: el punto mas salido de la piel
        ax=e.index(None); o=[a for a in range(3) if a!=ax]
        near=M&(np.abs(PM[...,o[0]]-e[o[0]])<.014)&(np.abs(PM[...,o[1]]-e[o[1]])<.014); assert near.any(),(n,e)
        e=list(e); e[ax]=PM[near][:,ax].max()
    d=np.linalg.norm(PM-np.array(e[:3]),axis=-1)/e[3]; g=np.where(M,np.clip(1-d,0,1),0)[...,None]; col=hexc(EYES[n]['col']); g=ss(0,.55,g)
    return B*(1-g)+(col*.6+.4)*g, E*(1-g)+col*g*1.3
def p_licantropo(A,lum,PM,Y,E):
    B=ramp(np.clip((lum-.05)*1.35,0,1),['07060c','1a1426','3a2c50','8a7aa4','e8def0']); cr=cracks(PM,7.0,.09)*ss(.2,.32,Y)*(1-ss(.80,.86,Y)); E=E+cr[...,None]*hexc('b030ff'); return B*(1-.5*cr[...,None]),E
PAINT={'licantropo':p_licantropo}
for n in PAINT:
    if not only or n in only: rigged(n,RIG[n])
for n,f in SRC.items():
    if only and n not in only: continue
    c=CFG[n]; j,bn,acc=load(f); p=j['meshes'][0]['primitives'][0]; at=p['attributes']
    P=acc(at['POSITION']).astype(np.float32); Nn=acc(at['NORMAL']).astype(np.float32); V='TEXCOORD_0' not in at; VC=acc(at['COLOR_0']).astype(np.float32)[:,:3] if V else None
    U=np.zeros((len(P),2),np.float32) if V else acc(at['TEXCOORD_0']).astype(np.float32); I=acc(p['indices']).reshape(-1,3).astype(np.uint32)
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
    if n in('corcel','lobo','wendigo'):
        front=z>.0; leg*=ss(.01,.05,np.abs(x)+.05*(y<.25*H)); ph=np.where(front,0,.5)+np.where(x>0,0,.12)
    if n=='grifo': leg*=(1-ss(.14*H*1.3,.26*H*1.3,np.abs(x)))
    head=ss(c['neck']*Z,.95*Z,z+ (y-H*.5)*.5 if n in('guiverno','dragon','hidra','fenix') else z)*ss(.25*H,.5*H,y)*(1-wing)
    tail=1-ss(-1.0*Z,c['tail']*Z,z)
    # mapa de posiciones en la textura
    if V:   # pintado por vertice: cada vertice hace de pixel
        A=np.clip(VC,0,1)[None]**(1/2.2); PM=P[None]; M=np.ones((1,len(P)),bool)
    else:
      T=img(j,bn,j['materials'][p['material']]['pbrMetallicRoughness']['baseColorTexture']['index']).resize((S,S),Image.LANCZOS)
      A=np.asarray(T).astype(np.float32)/255
      PM,M=posmap(P,U,I)
    lum=(A*[.3,.59,.11]).sum(-1,keepdims=True); sat=A.max(-1)-A.min(-1); Y=PM[...,1]/H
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
    if n=='devorador':
        B=ramp(np.clip((lum-.10)*1.55,0,1),['12060a','4a141c','8a5148','c9a890','f2e6d2'])      # carne oscura en los huecos, hueso palido en lo que sobresale
        rib=(ss(.50,.56,Y)*(1-ss(.80,.84,Y)))[...,None]; E+=rib*np.clip(.34-lum,0,1)*3.2*hexc('ff1a30')          # el pecho arde por dentro, entre las costillas
        hand=ss(.34,.40,np.abs(PM[...,0]))[...,None]*(1-ss(.42,.50,Y))[...,None]; B=B*(1-.55*hand)+hexc('5a0a12')*.55*hand
    if n=='dragon':
        w=np.clip((lum-.6)*5,0,1)
        B=ramp(np.clip((lum-.04)*1.55,0,1),['0a0405','2a0a0a','7a1410','e0481c','ffd08a'])*(1-w)+hexc('ffeccc')*w
        cara=ss(.56,.61,Y)*ss(.50,.60,PM[...,2])*(np.abs(PM[...,0]+.1)<.42); cr=cracks(PM,3.4,.10)*ss(.06,.2,Y)*(1-cara); E+=cr[...,None]*hexc('ff7a10')*1.1; B*=1-.5*cr[...,None]
        mem=ss(.35,.8,np.abs(PM[...,0]))*ss(.45,.6,Y); E+=(mem*np.clip(lum[...,0]-.2,0,1))[...,None]*hexc('ff4a08')*.9
    if n=='grifo':
        gold=np.clip((A[...,0]-A[...,2])*3-.25,0,1)[...,None]
        B=ramp(np.clip((lum-.25)*1.15,0,1),['040408','0c0b16','1b1a2e','34314f','6d6890'])*(1-gold)+ramp(np.clip(lum*1.25,0,1),['140a02','5a2c04','d88410','ffe27a'])*gold
        tip=ss(.45,.95,np.abs(PM[...,0])/np.abs(PM[...,0]).max())[...,None]; E+=gold*np.clip(lum-.25,0,1)*hexc('ffb020')*(.35+1.1*tip)
        cr=cracks(PM,4.6,.09)*ss(.25,.45,Y)*(1-tip[...,0]); E+=cr[...,None]*hexc('ffd040')*.9
    if n=='wendigo':
        B=ramp(np.clip((lum-.06)*1.15,0,1),['050706','141a18','2c332f','6b6f62','cfcbb4'])
        ant=(ss(.74,.80,Y)*(PM[...,2]<.62*Z)*np.maximum(ss(.07,.12,np.abs(PM[...,0])),ss(.86,.9,Y)))[...,None]
        fl=ant*np.clip((lum-.5)*4,0,1); B=B*(1-ant)+ramp(np.clip(lum*1.3,0,1),['0a0f08','2c3626','7d8768','30c878'])*ant; E+=fl*hexc('40ff90')*1.1
        rib=cracks(PM,5.0,.12)*ss(.3,.42,Y)*(1-ss(.66,.76,Y)); E+=rib[...,None]*hexc('30ff88')*1.0; B*=1-.5*rib[...,None]
    if n=='corcel':
        hair=np.clip(sat*9-.35,0,1)[...,None]
        B=ramp(np.clip((lum-.35)*1.5,0,1),['050406','120d12','2a1c22','6a4a48'])
        mane=np.clip(ss(.58,.7,Y)*(PM[...,2]<.52*Z)*(PM[...,2]>.0)+(PM[...,2]<-.52*Z)*ss(.12,.3,Y)*1.0,0,1)[...,None]
        fire=ramp(np.clip((lum-.55)*2.3,0,1),['2a0402','a81804','ff5208','ffb63a']); B=B*(1-mane)+fire*mane; E+=mane*fire*.85
        cr=cracks(PM,4.4,.10)*(1-mane[...,0])*ss(.02,.1,Y); hoof=(1-ss(.05,.16,Y)); E+=cr[...,None]*hexc('ff5a10')+hoof[...,None]*hexc('ff7a18')*.9
    if n=='lobo':
        pelo=(noise(PM*[34,13,34])*.65+noise(PM*[70,30,70])*.35)[...,None]   # vetas de pelo
        B=ramp(np.clip(lum*1.15+(pelo-.5)*.42,0,1),['0b0e15','232c3a','55677c','b9d2e0','f6fcff'])
        fr=(ss(.66,1.0,Y)*np.clip(noise(PM*9)*2.4-1.0,0,1))[...,None]; B=B*(1-fr)+hexc('c8ecff')*fr; E+=fr*hexc('38b8ff')*.25
        cr=cracks(PM,3.4,.16)*ss(.15,.3,Y)*(PM[...,2]<.5*Z); E+=np.clip(cr*1.5-.7,0,1)[...,None]*hexc('40c8ff')
    for e in EYES.get(n,{}).get('at',[]): B,E=eye(n,e,PM,M,B,E)
    vg=np.concatenate([np.clip(B,0,1)[0]**2.2,np.clip(E.max(-1),0,1)[0][:,None]],-1).astype(np.float32) if V else None
    pics=[]   # dentro del .glb: asi Godot les hace versiones reducidas para verlas de lejos
    for im,qu in () if V else ((fill(B,W),90),(fill(E,W).resize((512,512),Image.LANCZOS),88)):
        o=io.BytesIO(); im.save(o,'JPEG',quality=qu); pics.append(o.getvalue()+b'\0'*(-len(o.getvalue())%4))
    col=np.stack([wing,leg,ph%1.0,np.ones(len(P))],-1).astype(np.float32); u2=np.stack([head,tail],-1).astype(np.float32)
    if V: U=np.stack([leg,ph%1.0],-1).astype(np.float32); col=vg
    bl=[]; views=[]; ac=[]; off=0
    for arr,ty,ct,tg in[(P,'VEC3',5126,34962),(Nn,'VEC3',5126,34962),(U,'VEC2',5126,34962),(u2,'VEC2',5126,34962),(col,'VEC4',5126,34962),(I.reshape(-1,1),'SCALAR',5125,34963)]:
        b=arr.tobytes(); views.append(dict(buffer=0,byteOffset=off,byteLength=len(b),target=tg)); a=dict(bufferView=len(ac),componentType=ct,count=len(arr),type=ty)
        if len(ac)==0: a.update(min=P.min(0).tolist(),max=P.max(0).tolist())
        ac.append(a); bl.append(b); off+=len(b)
    for b in pics: views.append(dict(buffer=0,byteOffset=off,byteLength=len(b))); bl.append(b); off+=len(b)
    js=dict(images=[dict(name=n+'_piel',mimeType='image/jpeg',bufferView=6),dict(name=n+'_brillo',mimeType='image/jpeg',bufferView=7)],textures=[dict(source=0),dict(source=1)],asset=dict(version='2.0',generator='KillZone beasts (Grab3D, CC0)'),scene=0,scenes=[dict(nodes=[0])],nodes=[dict(name='body',mesh=0)],materials=[dict(name='beast',pbrMetallicRoughness=dict(baseColorTexture=dict(index=0),metallicFactor=0),emissiveTexture=dict(index=1),emissiveFactor=[1,1,1])],meshes=[dict(name=n,primitives=[dict(attributes=dict(POSITION=0,NORMAL=1,TEXCOORD_0=2,TEXCOORD_1=3,COLOR_0=4),indices=5,material=0)])],accessors=ac,bufferViews=views,buffers=[dict(byteLength=off)])
    if V: [js.pop(k) for k in('images','textures')]; js['materials']=[dict(name='beast_v',pbrMetallicRoughness=dict(metallicFactor=0))]
    write(f'{OUT}/{n}.glb',js,bl)
    print(n,P.min(0).round(2),P.max(0).round(2))
