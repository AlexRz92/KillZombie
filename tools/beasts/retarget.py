# Pasa animaciones de la Universal Animation Library (Quaternius, CC0) al esqueleto del hombre lobo.
# uso: retarget.py modelo.glb carpeta_UAL salida.glb
import sys,os,json,struct,numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from insp import load
from scipy.spatial.transform import Rotation as Ro, Slerp
MAP={'Hips':'pelvis','Spine02':'spine_01','Spine01':'spine_02','Spine':'spine_03','neck':'neck_01','Head':'Head'}
for S,s in(('Left','_l'),('Right','_r')): MAP.update({S+'UpLeg':'thigh'+s,S+'Leg':'calf'+s,S+'Foot':'foot'+s,S+'ToeBase':'ball'+s,S+'Shoulder':'clavicle'+s,S+'Arm':'upperarm'+s,S+'ForeArm':'lowerarm'+s,S+'Hand':'hand'+s})
CLIPS={'idle':('UAL2','Zombie_Idle_Loop'),'walk':('UAL2','Zombie_Walk_Fwd_Loop'),'jog':('UAL1','Jog_Fwd_Loop'),'run':('UAL1','Sprint_Loop'),'claw_a':('UAL2','Sword_Regular_A'),'claw_a_rec':('UAL2','Sword_Regular_A_Rec'),'claw_b':('UAL2','Sword_Regular_B'),'claw_b_rec':('UAL2','Sword_Regular_B_Rec'),
 'hook':('UAL2','Melee_Hook'),'hook_rec':('UAL2','Melee_Hook_Rec'),'combo':('UAL2','Sword_Regular_Combo'),'scratch':('UAL2','Zombie_Scratch'),'roar':('UAL2','Chest_Open'),'death':('UAL1','Death01'),'hit':('UAL1','Hit_Chest'),'leap':('UAL2','NinjaJump_Start'),'land':('UAL2','NinjaJump_Land'),'smash':('UAL2','OverhandThrow'),'spell_in':('UAL1','Spell_Simple_Enter'),'spell':('UAL1','Spell_Simple_Idle_Loop'),'spell_shoot':('UAL1','Spell_Simple_Shoot'),'spell_out':('UAL1','Spell_Simple_Exit'),'crouch':('UAL1','Crouch_Idle_Loop')}
def quat(a): return Ro.from_quat(a)
class Sk:
    def __init__(s,f):
        s.j,s.bn,s.acc=load(f); N=s.j['nodes']; s.names=[n.get('name') for n in N]; s.par=[-1]*len(N)
        for i,n in enumerate(N):
            for c in n.get('children',[]): s.par[c]=i
        s.T=np.array([n.get('translation',[0,0,0]) for n in N],float); s.Q=np.array([n.get('rotation',[0,0,0,1]) for n in N],float); s.S=np.array([n.get('scale',[1,1,1]) for n in N],float)
        s.order=[]; 
        def go(i):
            s.order.append(i)
            for c in N[i].get('children',[]): go(c)
        for i in range(len(N)):
            if s.par[i]<0: go(i)
    def fk(s,T,Q):
        G=[None]*len(s.par); P=[None]*len(s.par); K=[None]*len(s.par)
        for i in s.order:
            p=s.par[i]; r=quat(Q[i])
            if p<0: G[i]=r; P[i]=T[i]; K[i]=s.S[i]
            else: G[i]=G[p]*r; P[i]=P[p]+G[p].apply(K[p]*T[i]); K[i]=K[p]*s.S[i]
        return G,np.array(P)
    def clip(s,nm,fps=30):
        an=[a for a in s.j['animations'] if a['name']==nm][0]; L=max(s.j['accessors'][q['input']]['max'][0] for q in an['samplers']); ts=np.arange(0,L+1e-4,1/fps); T=np.repeat(s.T[None],len(ts),0); Q=np.repeat(s.Q[None],len(ts),0)
        for c in an['channels']:
            q=an['samplers'][c['sampler']]; k=s.acc(q['input']).ravel().astype(float); v=s.acc(q['output']).astype(float); i=c['target']['node']; pa=c['target']['path']; tc=np.clip(ts,k[0],k[-1])
            if q.get('interpolation')=='CUBICSPLINE': v=v.reshape(len(k),3,-1)[:,1]
            if pa=='translation': T[:,i]=np.stack([np.interp(tc,k,v[:,a]) for a in range(3)],1)
            elif pa=='rotation': Q[:,i]=Slerp(k,quat(v))(tc).as_quat() if len(k)>1 else v[0]
        return ts,T,Q
def arc(a,b):
    a=a/np.linalg.norm(a); b=b/np.linalg.norm(b); return Ro.align_vectors([b],[a])[0]
if __name__=='__main__':
    digit='devorador' in sys.argv[1]   # apoya la punta del pie: se respeta su postura
    t=Sk(sys.argv[1]); src={k:Sk(sys.argv[2]+'/'+k+'.glb') for k in('UAL1','UAL2')}; tn={n:i for i,n in enumerate(t.names)}
    # reposo del objetivo = matrices inversas de la piel
    Gt,Pt=t.fk(t.T,t.Q); sk=t.j['skins'][0]; ib=t.acc(sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
    root=np.eye(4); RG=[None]*len(t.par); RP=[None]*len(t.par)
    for k,i in enumerate(sk['joints']): M=np.linalg.inv(ib[k]); A=M[:3,:3]/np.linalg.norm(M[:3,:3],axis=0); RG[i]=Ro.from_matrix(A); RP[i]=M[:3,3]
    arm=t.par[tn['Hips']]; print('hips reposo',RP[tn['Hips']],'escala',t.S[arm],[(n,t.names[t.par[tn[n]]]) for n in('Spine02','Spine01','Spine','neck','LeftShoulder')])
    child={'Hips':'Spine02','Spine02':'Spine01','Spine01':'Spine','Spine':'neck','neck':'Head','Head':'head_end'}
    for S in('Left','Right'): child.update({S+'UpLeg':S+'Leg',S+'Leg':S+'Foot',S+'Foot':S+'ToeBase',S+'Shoulder':S+'Arm',S+'Arm':S+'ForeArm',S+'ForeArm':S+'Hand'})
    anims=[]; out=[]
    for key,(lib,nm) in CLIPS.items():
        s=src[lib]; sn={n:i for i,n in enumerate(s.names)}; ss=s.j['skins'][0]; sib=s.acc(ss['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1); SG={};SP={}
        for k,i in enumerate(ss['joints']): M=np.linalg.inv(sib[k]); SG[i]=Ro.from_matrix(M[:3,:3]/np.linalg.norm(M[:3,:3],axis=0)); SP[i]=M[:3,3]
        ts,T,Q=s.clip(nm); C={}
        for b,c in child.items():
            if b in MAP and c in MAP and b not in('Hips','Spine02','Spine01','Spine','neck'):
                C[b]=Ro.identity() if digit and b.endswith('Foot') else arc(RP[tn[c]]-RP[tn[b]],SP[sn[MAP[c]]]-SP[sn[MAP[b]]])
        hs=sn['pelvis']; ratio=(RP[tn['Hips']][1]-min(RP[tn['LeftFoot']][1],RP[tn['RightFoot']][1]))/(SP[hs][1]-min(SP[sn['foot_l']][1],SP[sn['foot_r']][1]))
        RQ={b:[] for b in MAP}; HT=[]
        for f in range(len(ts)):
            G,P=s.fk(T[f],Q[f]); W={}
            for i in t.order:
                b=t.names[i]
                if i==arm or t.par[i]<0 or b not in MAP:
                    if b in tn and i in sk['joints']: W[i]=W[t.par[i]]*(RG[t.par[i]].inv()*RG[i])
                    continue
                q=sn[MAP[b]]; W[i]=G[q]*SG[q].inv()*C.get(b,Ro.identity())*RG[i]
                p=W[t.par[i]] if t.par[i]!=arm else Ro.identity(); RQ[b].append((p.inv()*W[i]).as_quat())
            d=(P[hs]-SP[hs])*ratio
            if nm.endswith('Loop') or 'Sword' in nm or 'Jump' in nm: d[[0,2]]*=0.6
            HT.append(RP[tn['Hips']]+d)
        hx=np.array([s.fk(T[f],Q[f])[1][sn['hand_r']]*1 for f in range(len(ts))]); v=np.linalg.norm(np.diff(hx,axis=0),axis=1)*30; hx2=np.array([s.fk(T[f],Q[f])[1][sn['hand_l']]*1 for f in range(len(ts))]); v2=np.linalg.norm(np.diff(hx2,axis=0),axis=1)*30
        print('%-11s %.2fs'%(key,ts[-1]),'D',[int(round(x)) for x in v[::2]],'I',[int(round(x)) for x in v2[::2]])
        anims.append((key,ts,RQ,np.array(HT)))
    # escribe: se conserva el modelo y se cambian las animaciones
    j=t.j; raw=[t.bn]; off=len(t.bn); off+=-off%4; raw=[t.bn+b'\0'*(off-len(t.bn))]; ba=j['accessors']; bv=j['bufferViews']
    def put(a,ty,mm=False):
        global off
        b=a.astype(np.float32).tobytes(); bv.append(dict(buffer=0,byteOffset=off,byteLength=len(b))); x=dict(bufferView=len(bv)-1,componentType=5126,count=len(a),type=ty)
        if mm: x.update(min=[float(a.min())],max=[float(a.max())])
        ba.append(x); raw.append(b); off+=len(b); return len(ba)-1
    j['animations']=[]
    for key,ts,RQ,HT in anims:
        ti=put(ts,'SCALAR',True); sm=[];chn=[]
        for b,q in RQ.items():
            q=np.array(q)
            for f in range(1,len(q)):
                if (q[f]*q[f-1]).sum()<0: q[f]*=-1
            sm.append(dict(input=ti,output=put(q,'VEC4'),interpolation='LINEAR')); chn.append(dict(sampler=len(sm)-1,target=dict(node=tn[b],path='rotation')))
        # la cadera va en el espacio de la armadura
        sm.append(dict(input=ti,output=put((HT-RP[tn['Hips']])/1.0/t.S[arm]+RP[tn['Hips']]/t.S[arm] if np.abs(RP[tn['Hips']]).max()<10 else HT,'VEC3'),interpolation='LINEAR')); chn.append(dict(sampler=len(sm)-1,target=dict(node=tn['Hips'],path='translation')))
        j['animations'].append(dict(name=key,samplers=sm,channels=chn))
    j['buffers']=[dict(byteLength=off)]; jb=json.dumps(j).encode(); jb+=b' '*(-len(jb)%4); bb=b''.join(raw)
    open(sys.argv[3],'wb').write(struct.pack('<III',0x46546C67,2,28+len(jb)+len(bb))+struct.pack('<II',len(jb),0x4E4F534A)+jb+struct.pack('<II',len(bb),0x4E4942)+bb); print(len(bb)//1024,'KB')
