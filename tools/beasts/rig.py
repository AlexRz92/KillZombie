# Pone esqueleto a las bestias: huesos a mano, pesos por difusion de calor (como "automatic weights" de Blender).
# uso: rig.py carpeta_entrada carpeta_salida [nombres]
import sys,os,json,struct,numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from insp import load
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix,diags
from scipy.sparse.linalg import splu
from scipy.sparse.csgraph import connected_components
def mir(l): return [[-x,y,z] for x,y,z in l]
R={}
# patas: cadera, rodilla, tobillo, punta. L = +x
R['sable']=dict(body=[[0,.80,-.42],[0,.78,-.05],[0,.80,.40]],neck=[[0,.92,.66]],head=[[-.04,.95,.85],[-.05,.80,1.15]],tail=[[0,.87,-.60],[0,.86,-.80],[0,.85,-1.0],[0,.85,-1.19]],
 fl=[[.18,.76,.60],[.21,.48,.62],[.15,.16,.84],[.16,.03,.97]],fr=[[-.10,.74,.54],[-.05,.46,.42],[-.06,.14,.54],[-.09,.03,.67]],bl=[[.15,.78,-.42],[.22,.48,-.29],[.22,.24,-.56],[.26,.03,-.38]],br=[[-.14,.78,-.46],[-.20,.50,-.46],[-.22,.25,-.70],[-.26,.03,-.58]])
f=[[.17,.80,.20],[.19,.53,.19],[.16,.15,.28],[.16,.03,.40]]; b=[[.14,.80,-.34],[.17,.55,-.21],[.15,.31,-.52],[.15,.03,-.36]]
R['lobo']=dict(body=[[0,.82,-.40],[0,.84,-.08],[0,.90,.25]],neck=[[0,1.0,.46]],head=[[0,1.08,.68],[0,1.0,1.10]],tail=[[0,.80,-.58],[0,.68,-.78],[0,.55,-.97],[0,.41,-1.12]],fl=f,fr=mir(f),bl=b,br=mir(b))
R['corcel']=dict(body=[[.03,.86,-.27],[.03,.84,.05],[.03,.88,.38]],neck=[[.03,1.06,.46],[.03,1.27,.43]],head=[[.03,1.45,.52],[.03,1.27,.72]],tail=[[.03,.98,-.36],[.03,1.08,-.50],[.03,.86,-.66],[.04,.5,-.69],[.05,.14,-.72]],
 fl=[[.13,.69,.44],[.14,.38,.46],[.15,.13,.47],[.17,.02,.54]],fr=[[-.10,.69,.38],[-.10,.38,.39],[-.11,.13,.37],[-.12,.02,.43]],bl=[[.13,.82,-.28],[.15,.64,-.20],[.16,.42,-.41],[.22,.03,-.32]],br=[[-.10,.82,-.30],[-.13,.64,-.24],[-.11,.42,-.47],[-.17,.03,-.43]])
R['wendigo']=dict(body=[[-.28,.86,-.38],[-.13,.84,-.10],[.0,.86,.18]],neck=[[.0,1.04,.28]],head=[[.02,1.27,.40],[.04,1.17,.64]],tail=[[-.36,.92,-.52],[-.38,.80,-.60],[-.38,.66,-.60]],
 hx=[[[-.10,1.42,.38],[-.50,1.80,.10]],[[.14,1.42,.38],[.50,1.80,.10]]],
 fl=[[.12,.64,.14],[.11,.36,.13],[.13,.12,.12],[.16,.02,.19]],fr=[[-.11,.64,.26],[-.12,.36,.24],[-.13,.13,.25],[-.14,.02,.34]],bl=[[-.13,.80,-.33],[-.20,.61,-.27],[-.25,.42,-.43],[-.19,.03,-.42]],br=[[-.36,.80,-.38],[-.42,.62,-.36],[-.47,.43,-.54],[-.52,.03,-.44]])
R['mamut']=dict(body=[[-.09,.82,-.66],[-.09,.92,-.25],[-.09,1.0,.15]],neck=[[-.05,1.10,.40]],head=[[0,1.15,.58],[.03,1.0,.78]],tail=[[-.09,.85,-.96],[-.07,.62,-1.08],[-.05,.38,-1.12]],trunk=[[.05,.95,.84],[.10,.74,.90],[.13,.52,.92],[.14,.38,.84],[.14,.40,.72]],
 hx=[[[.17,.88,.86],[.42,.66,1.12]],[[-.08,.88,.84],[-.08,.62,.96]]],
 fl=[[.13,.74,.10],[.17,.42,.14],[.15,.14,.09],[.14,.02,.13]],fr=[[-.31,.74,.24],[-.35,.42,.26],[-.31,.14,.25],[-.34,.02,.30]],bl=[[.12,.72,-.72],[.17,.45,-.68],[.10,.18,-.87],[.11,.02,-.84]],br=[[-.30,.72,-.70],[-.33,.45,-.66],[-.34,.18,-.80],[-.34,.02,-.76]])
R['devorador']=dict(human=True,body=[[0,1.15,.03],[0,1.28,.04],[0,1.53,.0]])
R['dragon']=dict(body=[[.15,.80,-.32],[-.04,.83,.02],[-.28,.90,.36]],neck=[[-.34,1.18,.50],[-.33,1.43,.54]],head=[[-.22,1.62,.68],[.06,1.47,.92]],
 tail=[[.34,.74,-.48],[.62,.58,-.62],[.90,.40,-.72],[1.20,.25,-.76],[1.42,.35,-.82],[1.45,.62,-.86]],
 wl=[[.08,1.10,None],[.45,1.32,None],[.32,2.03,None],[.90,1.86,None],[1.40,1.42,None]],wr=[[-.42,1.22,None],[-.62,1.40,None],[-.86,2.03,None],[-1.10,1.90,None],[-1.42,1.5,None]],
 wlx=[[2,[.34,1.95,None],[.52,1.10,None]],[3,[.9,1.8,None],[.92,.80,None]],[4,[1.38,1.38,None],[1.30,1.0,None]]],wrx=[[2,[-.84,1.95,None],[-.72,.85,None]],[3,[-1.1,1.85,None],[-1.2,.80,None]]],
 fl=[[-.06,.78,.42],[-.01,.48,.42],[-.10,.15,.54],[-.09,.03,.72]],fr=[[-.48,.78,.34],[-.53,.50,.17],[-.63,.15,.39],[-.70,.03,.54]],bl=[[.25,.74,-.28],[.37,.48,-.12],[.50,.28,-.50],[.53,.03,-.26]],br=[[.02,.72,-.42],[-.07,.50,-.40],[.10,.30,-.71],[0,.03,-.56]])
R['grifo']=dict(body=[[.27,.70,-.17],[.09,.70,.05],[-.13,.78,.29]],neck=[[-.14,1.06,.40]],head=[[-.14,1.32,.46],[-.05,1.32,.66]],tail=[[.42,.66,-.27],[.58,.48,-.38],[.76,.26,-.50],[.96,.30,-.60]],
 wl=[[.04,1.04,None],[.22,1.18,None],[.35,1.42,None],[.66,1.12,None],[.98,.66,None]],wr=[[-.34,1.04,None],[-.43,1.2,None],[-.55,1.45,None],[-.80,1.08,None],[-.97,.60,None]],wlx=[[2,[.36,1.35,None],[.42,.95,None]],[3,[.6,1.1,None],[.70,.62,None]]],wrx=[[2,[-.56,1.35,None],[-.62,.95,None]],[3,[-.76,1.05,None],[-.78,.45,None]]],
 fl=[[-.02,.62,.40],[.03,.38,.37],[-.01,.17,.47],[-.04,.04,.62]],fr=[[-.27,.62,.20],[-.24,.38,.13],[-.33,.17,.17],[-.38,.04,.30]],bl=[[.35,.66,-.08],[.41,.45,.0],[.57,.28,-.17],[.54,.03,-.02]],br=[[.15,.64,-.28],[.15,.45,-.23],[.26,.27,-.38],[.14,.03,-.31]])
R['guiverno']=dict(body=[[-.02,.70,.30],[-.03,.85,.42],[-.03,1.0,.54]],neck=[[-.03,1.19,.58],[-.03,1.37,.54]],head=[[-.03,1.50,.63],[-.03,1.40,.86]],tail=[[-.04,.52,.12],[-.05,.34,-.07],[-.04,.20,-.28],[.08,.10,-.48],[.30,.16,-.64],[.50,.37,-.77],[.60,.52,-.92]],
 wl=[[.15,1.03,None],[.30,.90,None],[.38,1.18,None],[.62,.90,None],[.81,.45,None]],wr=[[-.21,1.03,None],[-.36,.88,None],[-.44,1.18,None],[-.66,.90,None],[-.83,.45,None]],wlx=[[2,[.40,1.1,None],[.42,.35,None]],[3,[.6,.85,None],[.60,.35,None]]],wrx=[[2,[-.45,1.1,None],[-.55,.62,None]],[3,[-.66,.85,None],[-.70,.40,None]]],
 bl=[[.09,.68,.29],[.22,.50,.50],[.20,.24,.34],[.33,.03,.42]],br=[[-.13,.68,.32],[-.22,.48,.60],[-.23,.27,.42],[-.32,.03,.59]])
R['fenix']=dict(body=[[-.15,.64,.28],[-.15,.78,.36],[-.15,.92,.40]],neck=[[-.15,1.10,.37]],head=[[-.14,1.28,.34],[-.08,1.28,.47]],tail=[[-.17,.55,.10],[-.20,.42,-.10],[-.28,.28,-.28],[-.42,.22,-.47]],
 wl=[[.02,.95,None],[.18,1.02,None],[.38,1.10,None],[.58,1.18,None],[.80,1.28,None]],wr=[[-.28,.95,None],[-.42,1.02,None],[-.55,1.12,None],[-.68,1.25,None],[-.80,1.38,None]],
 bl=[[-.06,.62,.35],[-.02,.47,.38],[.0,.33,.22],[.07,.05,.33]],br=[[-.24,.62,.36],[-.28,.47,.38],[-.30,.33,.24],[-.37,.05,.37]])
def seg(P,a,b):
    a,b=np.array(a),np.array(b); d=b-a; t=np.clip(((P-a)@d)/max(d@d,1e-9),0,1); return np.linalg.norm(P-(a+t[:,None]*d),axis=1)
def build(n,src,out):
    j,bn,acc=load(src+'/'+n+'.glb'); pr=j['meshes'][0]['primitives'][0]; at=pr['attributes']; P=acc(at['POSITION']).astype(float); N=acc(at['NORMAL']).astype(float); I=acc(pr['indices']).reshape(-1,3).astype(int)
    c=R[n]; tree=cKDTree(P[:,:2])
    def zfix(q):
        if q[2] is None:
            i=tree.query_ball_point(q[:2],.07) or [tree.query(q[:2])[1]]; side=[k for k in i]; q=[q[0],q[1],float(np.median(P[side][:,2]))]
        return q
    for k in('wl','wr'):
        if k in c: c[k]=[zfix(q) for q in c[k]]
    for k in('wlx','wrx'):
        if k in c: c[k]=[[i,zfix(a),zfix(b)] for i,a,b in c[k]]
    B=[]; ix={}   # nombre, padre, posicion, segmentos, factor
    def add(nm,par,pos,segs,fac=1.0,sub=0.0): ix[nm]=len(B); B.append([nm,ix.get(par,-1),np.array(pos,float),segs,fac,sub])
    def chain(pre,par,pts,end=None,fac=1.0,sub=0):
        for i,q in enumerate(pts):
            e=pts[i+1] if i+1<len(pts) else end
            if e is None: add(pre+str(i+1),par if i==0 else pre+str(i),q,[]); break
            add(pre+str(i+1),par if i==0 else pre+str(i),q,[(q,e)],fac,sub)
    def headf(nk,hd,pre,hn,extra):
        chain(pre,'chest',nk,hd[0]); add(hn,pre+str(len(nk)),hd[0],[(hd[0],hd[1])]+[tuple(x) for x in extra]); add(hn+'_end',hn,hd[1],[])
    b=c['body']
    if c.get('human'):   # esqueleto de persona, con los nombres que espera retarget.py
        wid=.16
        add('Hips',None,[0,1.15,.03],[([-.07,1.12,.05],[.07,1.12,.05]),([0,1.12,.04],[0,1.27,.04])],1,.05); add('Spine02','Hips',[0,1.28,.04],[([0,1.28,.04],[0,1.40,.03])],1,.06); add('Spine01','Spine02',[0,1.40,.03],[([0,1.40,.03],[0,1.53,.02])],1,.08)
        add('Spine','Spine01',[0,1.53,.01],[([0,1.53,.02],[0,1.72,.0]),([-.10,1.66,.0],[.10,1.66,.0])],1,.06); add('neck','Spine',[0,1.72,.0],[([0,1.74,.0],[0,1.83,.05])]); add('Head','neck',[0,1.84,.05],[([0,1.85,.07],[0,1.94,.07]),([0,1.86,.12],[0,1.78,.13])],1,.02); add('head_end','Head',[0,2.0,.07],[]); add('headfront','Head',[0,1.79,.18],[])
        for S,g in(('Left',1),('Right',-1)):
            q=lambda x,y,z:[x*g,y,z]
            add(S+'Shoulder','Spine',q(.06,1.68,-.03),[(q(.10,1.69,-.03),q(.19,1.66,-.05))]); add(S+'Arm',S+'Shoulder',q(.20,1.64,-.05),[(q(.215,1.60,-.06),q(.30,1.33,-.10))]); add(S+'ForeArm',S+'Arm',q(.30,1.33,-.10),[(q(.30,1.33,-.10),q(.37,1.05,-.0))]); add(S+'Hand',S+'ForeArm',q(.37,1.05,.0),[(q(.37,1.04,.0),q(.42,.78,.06)),(q(.37,1.0,.0),q(.28,.84,.02))])
            add(S+'UpLeg','Hips',q(.10,1.08,.06),[(q(.115,1.02,.07),q(.15,.66,.06))]); add(S+'Leg',S+'UpLeg',q(.15,.66,.06),[(q(.15,.66,.06),q(.17,.24,-.09))]); add(S+'Foot',S+'Leg',q(.17,.22,-.10),[(q(.17,.22,-.10),q(.22,.07,.03))]); add(S+'ToeBase',S+'Foot',q(.22,.06,.04),[(q(.22,.05,.04),q(.27,.03,.13))]); add(S+'Toe_end',S+'ToeBase',q(.27,.02,.15),[])
    else:
        wid=np.percentile(np.abs(P[:,0]-b[1][0])[(np.abs(P[:,2]-b[1][2])<.1)&(P[:,1]>b[1][1]-.15)],60)
        add('root',None,b[0],[(b[0],b[1])],1,wid*.55); add('spine','root',b[1],[(b[1],b[2])],1,wid*.55); nk=c['neck']; add('chest','spine',b[2],[(b[2],nk[0])],1,wid*.55)
        headf(nk,c['head'],'neck','head',c.get('hx',[]))
        for s in 'ab':
            if 'neck'+s in c: headf(c['neck'+s],c['head'+s],'neck'+s,'head'+s,[])
        if 'trunk' in c: chain('trunk','head',c['trunk'])
        chain('tail','root',c['tail'])
        for s in('wl','wr'):
            if s in c:
                chain(s,'chest',c[s])
                for i,a,q in c.get(s+'x',[]): B[ix[s+str(i)]][3].append((a,q))
        for s in('fl','fr','bl','br'):
            if s in c:
                q=c[s]; par='chest' if s[0]=='f' else 'root'
                add(s+'1',par,q[0],[(np.array(q[0])*.55+np.array(q[1])*.45,q[1])],1.0); add(s+'2',s+'1',q[1],[(q[1],q[2])]); add(s+'3',s+'2',q[2],[(q[2],q[3])]); add(s+'4',s+'3',q[3],[])
    # --- pesos
    key,fi,inv=np.unique(np.round(P,4),axis=0,return_index=True,return_inverse=True); V=P[fi]; T=inv.reshape(-1)[I]; T=T[(T[:,0]!=T[:,1])&(T[:,1]!=T[:,2])&(T[:,0]!=T[:,2])]; nv=len(V)
    D=np.full((nv,len(B)),9.)
    for k,(nm,pa,po,sg,fac,sub) in enumerate(B):
        for a,q in sg: D[:,k]=np.minimum(D[:,k],np.maximum(seg(V,a,q)*fac-sub,.01))
    # cada lado con su ala y su pata
    for k,x in enumerate(B):
        if x[0][:2] in('wl','wr'):
            # el ala no agarra cuerpo ni patas
            m=(seg(V,b[0],b[2])<wid*1.15)|(V[:,1]<.0); D[m,k]+=.25
    near=D.argmin(1); dn=D[np.arange(nv),near]
    e=np.concatenate([T[:,[0,1]],T[:,[1,2]],T[:,[2,0]]]); W=np.zeros(len(e))
    for q,(a,bb,cc) in enumerate([(0,1,2),(1,2,0),(2,0,1)]):
        u=V[T[:,a]]-V[T[:,cc]]; w=V[T[:,bb]]-V[T[:,cc]]; W[q*len(T):(q+1)*len(T)]=np.clip((u*w).sum(1)/np.maximum(np.linalg.norm(np.cross(u,w),axis=1),1e-9),.05,5)*.5
    A=coo_matrix((np.r_[W,W],(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),shape=(nv,nv)).tocsr(); L=diags(np.asarray(A.sum(1)).ravel())-A
    ar=np.zeros(nv); ta=np.linalg.norm(np.cross(V[T[:,1]]-V[T[:,0]],V[T[:,2]]-V[T[:,0]]),axis=1)/6
    for q in range(3): np.add.at(ar,T[:,q],ta)
    h=.55*ar/dn**2+1e-7; lu=splu((L+diags(h)).tocsc()); X=np.zeros((nv,len(B)))
    for k in range(len(B)):
        r=np.where(near==k,h,0)
        if r.any(): X[:,k]=lu.solve(r)
    X=np.clip(X,0,None)
    # mechones y adornos sueltos: siguen rigidos a la piel que tienen mas cerca
    nc,lab=connected_components(A); sz=np.bincount(lab); big=np.where(sz>=min(400,sz.max()))[0]; isb=np.isin(lab,big); tb=cKDTree(V[isb]); Xb=X[isb]
    for q in range(nc):
        if q in big: continue
        m=lab==q; dd,ii=tb.query(V[m]); X[m]=Xb[ii[dd.argmin()]]
    X/=X.sum(1,keepdims=True); o=np.argsort(-X,1)[:,:4]; w4=np.take_along_axis(X,o,1); w4[w4<.02]=0; w4/=w4.sum(1,keepdims=True)
    J=o[inv.reshape(-1)].astype(np.uint8); Wt=w4[inv.reshape(-1)].astype(np.float32)
    # el cuerpo se endereza: muchos modelos posan en diagonal
    d=np.array(b[2])-np.array(b[0]); ang=0. if c.get('human') else -np.arctan2(d[0],d[2]); cs,sn=np.cos(ang),np.sin(ang); M=np.array([[cs,0,sn],[0,1,0],[-sn,0,cs]]); cen=(np.array(b[0])+np.array(b[2]))/2*[1,0,1]*(0 if c.get('human') else 1)
    P2=((P-cen)@M.T).astype(np.float32); N2=(N@M.T).astype(np.float32); pos=[(x[2]-cen)@M.T for x in B]
    # --- glb
    arrs=[(P2,'VEC3',5126),(N2,'VEC3',5126)]; atn=dict(POSITION=0,NORMAL=1)
    for nm in('TEXCOORD_0','COLOR_0'):
        if nm in at and not(nm=='COLOR_0' and 'images' in j) and not(nm=='TEXCOORD_0' and 'images' not in j): x=acc(at[nm]); atn[nm]=len(arrs); arrs.append((x.astype(np.float32),'VEC%d'%x.shape[1],5126))
    atn['JOINTS_0']=len(arrs); arrs.append((J,'VEC4',5121)); atn['WEIGHTS_0']=len(arrs); arrs.append((Wt,'VEC4',5126)); ii=len(arrs); arrs.append((I.astype(np.uint32).reshape(-1,1),'SCALAR',5125))
    ib=np.tile(np.eye(4,dtype=np.float32),(len(B),1,1))
    for k,q in enumerate(pos): ib[k,3,:3]=-q      # columnas: la traslacion va al final
    im=len(arrs); arrs.append((ib.reshape(-1,16),'MAT4',5126))
    ac=[];vw=[];bl=[];off=0
    for a,ty,ct in arrs:
        raw=a.tobytes(); vw.append(dict(buffer=0,byteOffset=off,byteLength=len(raw))); x=dict(bufferView=len(vw)-1,componentType=ct,count=len(a),type=ty)
        if len(ac)==0: x.update(min=a.min(0).tolist(),max=a.max(0).tolist())
        ac.append(x); raw+=b'\0'*(-len(raw)%4); bl.append(raw); off+=len(raw)
    js=dict(asset=dict(version='2.0',generator='KillZone rig.py'),scene=0,scenes=[dict(nodes=[0])],accessors=ac)
    for k in('images','textures','materials'):
        if k in j: js[k]=j[k]
    if 'images' in js:
        for x in js['images']:
            v=j['bufferViews'][x['bufferView']]; raw=bn[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']]; raw+=b'\0'*(-len(raw)%4); x['bufferView']=len(vw); vw.append(dict(buffer=0,byteOffset=off,byteLength=len(raw))); bl.append(raw); off+=len(raw)
    nodes=[dict(name='Armature',children=[1,2]),dict(name='body',mesh=0,skin=0)]
    for k,x in enumerate(B):
        t=pos[k]-(pos[x[1]] if x[1]>=0 else 0); nodes.append(dict(name=x[0],translation=[float(v) for v in t]))
    for k,x in enumerate(B):
        ch=[q+2 for q in range(len(B)) if B[q][1]==k]
        if ch: nodes[k+2]['children']=ch
    js.update(nodes=nodes,meshes=[dict(name=n,primitives=[dict(attributes=atn,indices=ii,material=0)])],skins=[dict(joints=list(range(2,len(B)+2)),inverseBindMatrices=im,skeleton=2)],bufferViews=vw,buffers=[dict(byteLength=off)])
    jb=json.dumps(js).encode(); jb+=b' '*(-len(jb)%4); bb=b''.join(bl)
    open(out+'/'+n+'.glb','wb').write(struct.pack('<III',0x46546C67,2,28+len(jb)+len(bb))+struct.pack('<II',len(jb),0x4E4F534A)+jb+struct.pack('<II',len(bb),0x4E4942)+bb)
    print(n,'huesos',len(B),'giro %.0f'%np.degrees(ang),'sueltos',nc-len(big)); return P2,I,J,Wt,[x[0] for x in B],np.array(pos)
if __name__=='__main__':
    os.makedirs(sys.argv[2],exist_ok=True)
    from PIL import Image,ImageDraw
    import colorsys
    ns=sys.argv[3:] or list(R); S=Image.new('RGB',(5*520,2*2*330),'#223')
    for q,n in enumerate(ns):
        P,I,J,W,nm,pos=build(n,sys.argv[1],sys.argv[2])
        pal=np.array([[int(255*v) for v in colorsys.hsv_to_rgb((k*.381)%1,.75,.95 if k%2 else .6)] for k in range(len(nm))]); C=(pal[J]*W[...,None]).sum(1); d=ImageDraw.Draw(S)
        for r,(a,dep) in enumerate([(2,0),(0,2)]):
            ox=(q%5)*520+260; oy=(q//5)*660+r*330+310; s=170
            for i in np.argsort(P[:,dep]): x=ox+P[i,a]*s; y=oy-P[i,1]*s*.8; d.rectangle([x-2,y-2,x+2,y+2],fill=tuple(int(v) for v in C[i]))
            for k in range(len(nm)): x=ox+pos[k,a]*s; y=oy-pos[k,1]*s*.8; d.ellipse([x-3,y-3,x+3,y+3],fill='white',outline='black')
    S.save('beasts/rig.jpg',quality=88)
