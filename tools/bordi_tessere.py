import cv2,numpy as np,os,json
T='/home/claude/case-della-follia/assets/tessere/'
P=512
def analizza(f):
    img=cv2.imread(T+f)
    if img is None: return None
    img=img[...,:3]; H,W=img.shape[:2]; w,h=round(W/P),round(H/P)
    hsv=cv2.cvtColor(img,cv2.COLOR_BGR2HSV)
    muro=((hsv[...,0]>=4)&(hsv[...,0]<=22)&(hsv[...,1]>70)&(hsv[...,2]>60)&(hsv[...,2]<190))
    buio=hsv[...,2]<45
    res={}
    def segm(strip_m,strip_b):
        # strip: (profondità, lunghezza)
        fm=strip_m.mean(); colb=strip_b.mean(axis=0)>0.6
        # varco buio più lungo
        best=cur=0
        for v in colb:
            cur=cur+1 if v else 0; best=max(best,cur)
        if fm<0.45: return 2, round(fm,2), best   # niente muro (esterno o muro diverso)
        if best>0.12*strip_m.shape[1]: return 1, round(fm,2), best  # porta
        return 0, round(fm,2), best
    d0,d1=6,26
    for i in range(w):
        xs=slice(i*P,(i+1)*P)
        res[f"{i},{h-1},0,1"]=segm(muro[d0:d1,xs],buio[d0:d1,xs])
        res[f"{i},0,0,-1"]=segm(muro[H-d1:H-d0,xs],buio[H-d1:H-d0,xs])
    for j in range(h):
        ys=slice((h-1-j)*P,(h-j)*P)
        res[f"0,{j},-1,0"]=segm(muro[ys,d0:d1].T,buio[ys,d0:d1].T)
        res[f"{w-1},{j},1,0"]=segm(muro[ys,W-d1:W-d0].T,buio[ys,W-d1:W-d0].T)
    return w,h,res
if __name__=='__main__':
    out={}
    for f in sorted(os.listdir(T)):
        if not f.endswith('.webp'): continue
        r=analizza(f)
        if r: out[f[:-5].upper()]={'w':r[0],'h':r[1],'bordi':{k:v[0] for k,v in r[2].items()},'dbg':{k:v[1:] for k,v in r[2].items()}}
    json.dump(out,open('/tmp/spazi/bordi.json','w'))
    import collections
    print(len(out), collections.Counter(v for t in out.values() for v in t['bordi'].values()))
