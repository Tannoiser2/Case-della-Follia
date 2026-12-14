# Estrae dagli scenari dell'app (Unity, PlayMaker) un JSON compatto per il motore Godot
import UnityPy, sys, json, struct, math, os, collections
from UnityPy.classes import PPtr
SRC=sys.argv[1]; OUT=sys.argv[2]; only=sys.argv[3:]
os.makedirs(OUT,exist_ok=True)
env=UnityPy.load(SRC); bf=list(env.files.values())[0]
def S(b): return bytes(b).decode('utf-8','replace')
SKIP_N=set()
def quat_z(q): return math.degrees(2*math.atan2(q['z'],q['w']))
summary={}
INS_F=('Filter','Monster','Room','Item','ItemFilter','IncludeItemTraits','ExcludeItemTraits','IncludeMonsterTraits','ExcludeMonsterTraits','MonsterSpawnPoint','Gender','VariableInt','VariableBool','VariableString','Delta')
def structure(tok):
    # Ricompone i pacchetti di localizzazione (messaggi, inserti, scelte) in un dizionario
    P={}; ins=[]; choices=[]; pairs=[]; cur=None; obj=None; label=None
    def add(k,v):
        if k in P:
            if not isinstance(P[k],list) or not P.get('_l_'+k): P[k]=[P[k]]; P['_l_'+k]=1
            P[k].append(v)
        else: P[k]=v
    n=len(tok); i=0
    while i<n:
        name,t,v=tok[i]; nxt=tok[i+1][0] if i+1<n else None
        if t==40:
            if name=='' and nxt=='IsUsed': obj={}; ins.append(obj); cur='ins'
            elif name=='' and nxt=='Localization': obj={}; choices.append(obj); cur='choice'
            elif name=='CancelChoice': obj={'cancel':True}; choices.append(obj); cur='choice'
            elif name=='' and nxt=='Sum': obj={}; pairs.append(obj); cur='pair'
            elif name=='' and nxt=='Weight': cur2=cur  # opzione pesata dentro inserto
            elif name: label=name;
            i+=1; continue
        if name in('Inserts','LocalizationOptions','ResultPairs','Choices','events','weights','Positions','GameObjects','Nodes','boolVariables','compareTo','sendEvent') and isinstance(v,dict) and 'array' in v:
            if name in('Inserts','LocalizationOptions','ResultPairs','Choices'): i+=1; continue
            # array semplice: raccoglie i successivi elementi senza nome
            k=v['array']; arr=[]; j=i+1
            while j<n and len(arr)<k and tok[j][0]=='': arr.append(tok[j][2]); j+=1
            P[name]=arr; i=j; continue
        if name=='LocalizedValue': label='MSG'; cur=None; i+=1; continue
        if cur=='ins' and obj is not None and name in INS_F+('IsUsed','Weight','Key','IsRandomItem','IsRandomRoom','IsRandomMonster','CompressedIntData','CompressedStringData','CompressedExtraData'):
            if name=='Key':
                if v: obj.setdefault('keys',[]).append(v)
            elif name=='Weight': pass
            elif v not in(None,'',0,False) and not name.startswith('Compressed') and not name.startswith('IsRandom'): obj[name]=v
            elif name.startswith('IsRandom') and v is False: obj[name]=False
            i+=1; continue
        if cur=='choice' and name in('Localization','Key','Event'):
            if name=='Key': obj['key']=v
            elif name=='Event': obj['event']=v
            i+=1; continue
        if cur=='pair' and name in('Sum','Event'):
            obj['sum' if name=='Sum' else 'event']=v; i+=1; continue
        if name=='Key':
            k={'MSG':'msg','ConfirmLabel':'confirm','CancelLabel':'cancel'}.get(label,'key_'+str(label))
            if v: add(k,v)
            i+=1; continue
        if name=='MessageSource':
            if v: P['src']=v
            i+=1; continue
        if name in('Pivot','IsRandomItem','IsRandomRoom','IsRandomMonster','IsUsed') or name.startswith('Compressed'):
            i+=1; continue
        if name=='': 
            if v not in(None,''): add('_',v)
            i+=1; continue
        add(name,v); i+=1
    ins=[x for x in ins if x.get('IsUsed')]
    for x in ins: x.pop('IsUsed',None)
    if ins: P['inserts']=ins
    if choices: P['choices']=choices
    if pairs: P['pairs']=pairs
    for k in [k for k in P if k.startswith('_l_')]: del P[k]
    return P

for fname,sf in bf.files.items():
    if not fname.startswith('BuildPlayer-') or fname.endswith(('.sharedAssets','.resource')): continue
    scene=fname[12:]
    if only and scene not in only: continue
    objs=sf.objects
    names={}; comps={}; active={}
    for pid,o in objs.items():
        if o.type.name=='GameObject':
            t=o.read_typetree(); names[pid]=t['m_Name']; comps[pid]=[c['component']['m_PathID'] for c in t['m_Component']]; active[pid]=bool(t['m_IsActive'])
    trs={}; go_tr={}; tr_go={}
    for g,cs in comps.items():
        for c in cs:
            o=objs.get(c)
            if o and o.type.name in('Transform','RectTransform'):
                trs[c]=o.read_typetree(); go_tr[g]=c; tr_go[c]=g
    pathc={}
    def path(g):
        if g in pathc: return pathc[g]
        tr=go_tr.get(g); f=trs[tr]['m_Father']['m_PathID'] if tr else 0
        p=(path(tr_go[f])+'/' if f else '')+names.get(g,'?'); pathc[g]=p; return p
    worldc={}
    def world(g):
        # 2D: x,y,angle(gradi),scala, attivo-in-gerarchia
        if g in worldc: return worldc[g]
        tr=trs[go_tr[g]]; lp=tr['m_LocalPosition']; a=quat_z(tr['m_LocalRotation']); sc=tr['m_LocalScale']['x']
        f=tr['m_Father']['m_PathID']
        if f:
            px,py,pa,ps,pact=world(tr_go[f])
            r=math.radians(pa); x=px+ps*(lp['x']*math.cos(r)-lp['y']*math.sin(r)); y=py+ps*(lp['x']*math.sin(r)+lp['y']*math.cos(r))
            res=(x,y,pa+a,ps*sc,pact and active[g])
        else: res=(lp['x'],lp['y'],a,sc,active[g])
        worldc[g]=res; return res
    def ref(r):
        fid=r['m_FileID']; pid=r['m_PathID']
        if pid==0: return None
        if fid==0:
            if pid in names: return path(pid)
            if pid in tr_go: return path(tr_go[pid])
            o=objs.get(pid)
            if o is None: return None
            try:
                t=o.read_typetree(); g=t.get('m_GameObject',{}).get('m_PathID')
                if g: return path(g)
                return o.type.name+':'+t.get('m_Name','')
            except Exception: return None
        try:
            pp=PPtr(m_FileID=fid,m_PathID=pid); pp.assetsfile=sf; o=pp.deref(); t=o.read_typetree()
            return ('' if o.type.name=='MonoBehaviour' else o.type.name+':')+t.get('m_Name','')
        except Exception: return None
    def decode_action(ad, ai, na):
        start=ad['actionStartIndex'][ai]; end=ad['actionStartIndex'][ai+1] if ai+1<na else len(ad['paramName'])
        bd=bytes(ad['byteData']); out=[]
        for i in range(start,end):
            n=ad['paramName'][i]; t=ad['paramDataType'][i]; p=ad['paramDataPos'][i]; z=ad['paramByteDataSize'][i]
            raw=bd[p:p+z]; v=None
            try:
                if t in(0,7): v=struct.unpack('<i',raw)[0] if z==4 else None
                elif t==1: v=bool(raw[0]) if z else None
                elif t==2: v=round(struct.unpack('<f',raw)[0],4) if z==4 else None
                elif t==3: v=S(raw)
                elif t==5: v=ref(ad['unityObjectParams'][p])
                elif t in(15,16):
                    val=struct.unpack('<f' if t==15 else '<i',raw[:4])[0]
                    v={'var':S(raw[5:])} if (len(raw)>4 and raw[4]) else val
                elif t==17: v={'var':S(raw[2:])} if raw[1] else bool(raw[0])
                elif t==18:
                    x=ad['fsmStringParams'][p]; v={'var':x['name']} if x['useVariable'] else x['value']
                elif t==19:
                    x=ad['fsmGameObjectParams'][p]; v={'var':x['name']} if x['useVariable'] else ref(x['value'])
                elif t==20:
                    x=ad['fsmOwnerDefaultParams'][p]; v='OWNER' if x['ownerOption']==0 else ref(x['gameObject']['value'])
                elif t==23: v='EV:'+S(raw)
                elif t==24:
                    x=ad['fsmObjectParams'][p]; v={'var':x['name']} if x['useVariable'] else ref(x['value'])
                elif t==12: v={'array':ad['arrayParamSizes'][p]}
                elif t==40: v=None
                elif t==22:
                    x=ad['fsmEventTargetParams'][p]; v={'target':x['target'],'go':ref(x['gameObject']['gameObject']['value']) if x.get('gameObject') else None,'fsm':x.get('fsmName',{}).get('value')}
                elif t==21: # FsmVar
                    x=ad['fsmVarParams'][p]; v={'varname':x.get('variableName'),'type':x.get('type'),'int':x.get('intValue'),'bool':x.get('boolValue'),'str':x.get('stringValue')}
                elif t==31:
                    x=ad['fsmEventTargetParams'][p]; go=x.get('gameObject',{})
                    gref=None
                    if go:
                        gv=go.get('gameObject',{}).get('value') if isinstance(go.get('gameObject'),dict) else None
                        gref='OWNER' if go.get('ownerOption')==0 else (ref(gv) if gv else None)
                    v={'target':x['target'],'go':gref,'fsm':(x.get('fsmName') or {}).get('value'),'comp':ref(x['fsmComponent']) if x.get('fsmComponent') else None}
                elif t in(30,38): x=ad['fsmTemplateControlParams'][p]; v={'template':ref(x['fsmTemplate'])}
                elif t==27: x=ad['fsmArrayParams'][p]; v={'arr':[ref(o) for o in x.get('objectReferences',[])] or x.get('stringValues') or x.get('intValues') or x.get('boolValues'),'var':x['name'] if x.get('useVariable') else None}
                elif t==28: x=ad['fsmEnumParams'][p]; v=x.get('intValue')
                elif t in(9,):
                    v=list(struct.unpack('<3f',raw)) if z==12 else None
                elif t==25:  # FsmVector3
                    x=ad['fsmVector3Params'][p]; v=[x['value']['x'],x['value']['y']]
                else: v={'t':t,'raw':raw.hex()} if z else {'t':t,'p':p}
            except Exception as e: v={'err':str(e)}
            out.append([n,t,v])
        return structure(out)
    sc={'id':scene,'tiles':[],'nodes':[],'spawns':{},'fsms':[],'mythos':[],'maps':{},'objs':{}}
    fsm_by_go=collections.defaultdict(list)
    mono=[]
    for pid,o in objs.items():
        if o.type.name!='MonoBehaviour': continue
        try: t=o.read_typetree(); cls=o.read().m_Script.read().m_ClassName
        except Exception: continue
        mono.append((cls,t))
    sprites={}
    for pid,o in objs.items():
        if o.type.name=='SpriteRenderer':
            t=o.read_typetree(); g=t['m_GameObject']['m_PathID']
            r=ref(t['m_Sprite']); sprites[g]=(r or '').replace('Sprite:','')
    colliders=set()
    for pid,o in objs.items():
        if o.type.name in('BoxCollider','BoxCollider2D','CircleCollider2D'):
            colliders.add(o.read_typetree()['m_GameObject']['m_PathID'])
    gid_by_path={}
    for cls,t in mono:
        g=t['m_GameObject']['m_PathID']
        if not g: continue
        p=path(g); gid_by_path[p]=g
        x,y,a,s,act=world(g)
        base={'go':p,'x':round(x,3),'y':round(y,3),'rot':round(a,1)%360,'active':act,'self':active[g]}
        if cls=='MoM_MapTile':
            base['model']=ref(t['Model']); sc['tiles'].append(base)
        elif cls=='MoM_Map': sc['maps'][p]=act
        elif cls=='MoM_SpawnPoint':
            sc['spawns'][p]=[base['x'],base['y']]
        elif cls in('MoM_NodeFeature','MoM_NodeItem','MoM_NodeMonster'):
            base['kind']=cls[8:]; base['sprite']=sprites.get(g); base['click']=g in colliders
            if cls=='MoM_NodeMonster': base['model']=ref(t['_model']); base['tough']=t.get('Toughness')
            if cls=='MoM_NodeItem': base['model']=ref(t['_model'])
            sc['nodes'].append(base)
        elif cls=='MoM_MythosEvent':
            sc['mythos'].append({'go':p,'priority':t['Priority'],'blocks':t['BlocksMythosEvents'],'type':ref(t['Model']),'active':act})
        elif cls=='PlayMakerFSM':
            fsm=t['fsm']; F={'go':p,'name':fsm['name'],'start':fsm['startState'],'enabled':bool(t['m_Enabled']),'active':act,'states':{},
                'gtr':{x['fsmEvent']['name']:x['toState'] for x in fsm['globalTransitions']}}
            if fsm['usedInTemplate']['m_PathID']: F['template']=ref(fsm['usedInTemplate'])
            vars_={}
            for k in('intVariables','boolVariables','stringVariables','floatVariables','gameObjectVariables'):
                for v in fsm['variables'][k]:
                    val=v.get('value')
                    if isinstance(val,dict): val=ref(val) if 'm_PathID' in val else None
                    vars_[v['name']]=val
            if vars_: F['vars']=vars_
            for s in fsm['states']:
                ad=s['actionData']; na=len(ad['actionNames']); acts=[]
                for ai in range(na):
                    if not ad['actionEnabled'][ai]: continue
                    nm=ad['actionNames'][ai].split('.')[-1]
                    acts.append([nm,decode_action(ad,ai,na)])
                F['states'][s['name']]={'tr':{x['fsmEvent']['name']:x['toState'] for x in s['transitions']},'a':acts}
            sc['fsms'].append(F)
    # tutti gli oggetti con stato attivo e posizione (servono a Reveal/Hide/Move)
    for g in names:
        if g in go_tr:
            x,y,a,s,act=world(g); sc['objs'][path(g)]=[round(x,3),round(y,3),act]
    json.dump(sc,open(f"{OUT}/{scene}.json",'w'),ensure_ascii=False,separators=(',',':'))
    summary[scene]=(len(sc['tiles']),len(sc['nodes']),len(sc['fsms']))
    print(scene,summary[scene],flush=True)
