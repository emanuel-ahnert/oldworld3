# /// script
# dependencies=["numpy","scipy"]
# ///
"""Written battle tunes (storm, hunt, duel, siege; one for each land), as notes, synthesized to a plain WAV that
ACE-Step then orchestrates (orchestrate.py, orchestrate_lands.py): uv run --script battle_tunes.py <out_dir> <tune> [flute|pluck|str|brass [new|boss]]
With an instrument for the melody: a version without drums and guitars (new: long plucked notes picked
again and again, horns under the melody; boss: guitars and stabs as well, a little faster).
The lands' fight_<land>.ogg are these, as synthesized: north, desert and ancient with flute, grassland str,
mediterranean pluck (its second take was orchestrated: orchestrate_lands.py, folk_1).
fight_north_2 = north str new, fight_desert_2 = desert pluck new, fight_ancient_2 = ancient brass new;
fight_elite_<land> = boss, with brass (north, ancient), pluck (desert, mediterranean), str (grassland).
In the game: hunt (orchestra = fight_unholy.ogg, metal = fight_elite_unholy.ogg)."""
import sys,re,numpy as np
from scipy.signal import lfilter,butter,fftconvolve
from scipy.io import wavfile
SR=48000;rng=np.random.default_rng(5)
N={'C':0,'D':2,'E':4,'F':5,'G':7,'A':9,'B':11}
def midi(s):
    m=re.match(r"([A-G])([#b]?)(\d)$",s);return N[m[1]]+(m[2]=='#')-(m[2]=='b')+12*(int(m[3])+1)
def parse(txt):
    out=[];t=0
    for i,bar in enumerate(txt.split("|")):
        n=0
        for tok in bar.split():
            a,l=tok.split(":");l=float(l)
            if a!="r":out.append((t+n,l,midi(a)))
            n+=l
        assert n==8,(i,bar,n)
        t+=8
    return out,t
CH={'':(0,4,7),'m':(0,3,7)}
def chord(c):
    m=re.match(r"([A-G][#b]?)(m?)$",c);r=midi(m[1]+"2");return r,CH[m[2]]
def saw(ph,f,duty=None):
    k=np.arange(1,max(2,int(min(9000,SR/2.2)/f)));o=np.zeros_like(ph)
    for h in k:
        a=1/h if duty is None else np.sin(np.pi*h*duty)/h
        o+=a*np.sin(2*np.pi*h*ph)
    return o*.6
def note(kind,m,d):
    f=440*2**((m-69)/12);n=int(SR*(d+.12));t=np.arange(n)/SR
    rel=np.clip((d+.1-t)/.1,0,1)
    vib=1+.006*np.sin(2*np.pi*5.8*t)*np.clip((t-.16)/.15,0,1)
    ph=np.cumsum(f*vib)/SR
    if kind=="brass":
        x=saw(ph,f)+.6*saw(ph*1.004,f);dark=lfilter(*butter(2,min(.9,f*2.2/(SR/2))),x)
        w=np.exp(-t*7)*.7+.3;x=(x*w+dark*(1-w))*np.minimum(1,t/.018)*(.75+.25*np.exp(-t*6))
    elif kind=="pulse":x=saw(ph,f,.25)*np.minimum(1,t/.004)*(.55+.45*np.exp(-t*5))
    elif kind=="str":x=sum(saw(ph*(1+c)+c*70,f) for c in(-.005,0,.006))*.5*np.minimum(1,t/.05);x=lfilter(*butter(1,4500/(SR/2)),x)
    elif kind=="bass":x=(saw(ph,f,.5)*np.exp(-t*9)*.7+np.sin(2*np.pi*ph)+.35*np.sin(4*np.pi*ph))*np.minimum(1,t/.003)*np.exp(-t*2.5)
    elif kind=="stab":x=(saw(ph,f)+saw(ph*1.006,f))*np.minimum(1,t/.006)*np.exp(-t*8)
    return x*rel
cache={}
class Song:
    def __init__(s,bpm,bars):s.e=30/bpm;s.L=np.zeros(int(SR*(bars*8*s.e+3)));s.R=s.L.copy()
    def put(s,x,t,g,pan=0):
        i=int(t*s.e*SR);n=min(len(x),len(s.L)-i);s.L[i:i+n]+=x[:n]*g*(1-pan*.6);s.R[i:i+n]+=x[:n]*g*(1+pan*.6)
    def n(s,k,m,t,l,g,pan=0):
        c=(k,m,round(l*s.e,4))
        if c not in cache:cache[c]=note(k,m,l*s.e*.94)
        s.put(cache[c],t,g,pan)
    def d(s,k,t,g):
        T=np.arange(int(SR*{"k":.22,"s":.2,"h":.05,"o":.2,"c":1.6,"t":.3}[k]))/SR;w=rng.normal(size=len(T))
        hp=lfilter(*butter(2,6000/(SR/2),"high"),w)
        x={"k":lambda:np.sin(2*np.pi*(48*T+9*(1-np.exp(-T*32))))*np.exp(-T*15)*1.6,
           "s":lambda:(lfilter(*butter(2,1200/(SR/2),"high"),w)*.55+np.sin(2*np.pi*190*T)*np.exp(-T*18)*.8)*np.exp(-T*20),
           "h":lambda:hp*np.exp(-T*85)*.5,"o":lambda:hp*np.exp(-T*18)*.45,"c":lambda:hp*np.exp(-T*3)*.7,
           "t":lambda:np.sin(2*np.pi*(95*T+6*(1-np.exp(-T*14))))*np.exp(-T*10)*1.3}[k]()
        s.put(x,t,g,{"h":.3,"o":.3,"c":-.3}.get(k,0))
def third(m,cs):          # a chord tone below, for the second voice
    r,c=cs;p=[q for q in range(m-9,m-2) if (q-r)%12 in c];return p[-1] if p else m-12
_note=note
def note(kind,m,d):
    if kind=="pluck":          # a plucked string (Karplus-Strong): oud, spanish guitar, lyre
        P=SR/(440*2**((m-69)/12));k=int(P);fr=P-k;n=int(SR*(d+.35));b=np.random.default_rng(m).uniform(-1,1,k);x=np.zeros(n);x[:k]=b-np.roll(b,k//5)
        g=.996;den=np.zeros(k+2);den[0]=1;den[k]=-g*(1-fr)*.96;den[k+1]=-g*(fr+(1-fr)*.04)
        x=lfilter([1],den,x);return x/np.abs(x).max()*1.1*np.clip((d+.35-np.arange(n)/SR)/.2,0,1)
    if kind=="flute":
        f=440*2**((m-69)/12);n=int(SR*(d+.08));t=np.arange(n)/SR
        ph=2*np.pi*np.cumsum(f*(1+.008*np.sin(2*np.pi*5.5*t)*np.clip((t-.12)/.2,0,1)))/SR
        air=lfilter(*butter(2,[min(.8,f*.9/(SR/2)),min(.9,f*2.6/(SR/2))],"band"),np.random.default_rng(m).normal(size=n))
        x=np.sin(ph)+.38*np.sin(2*ph)+.14*np.sin(3*ph)+.05*np.sin(4*ph)+air*(.12+.5*np.exp(-t*35))
        return x*np.minimum(1,t/.022)*np.clip((d+.07-t)/.07,0,1)*.9
    if kind=="spic":           # short bowed cello and viola notes, instead of guitars and drums
        x=_note("str",m,d);t=np.arange(len(x))/SR;return x*np.minimum(1,t/.006)*np.exp(-t*(11 if d<.45 else 4))*2.2
    if kind!="gtr":return _note(kind,m,d)
    f=440*2**((m-69)/12);n=int(SR*(d+.05));t=np.arange(n)/SR          # palm-muted when short, ringing when long
    x=sum(saw(f*r*t+r*.3,f*r) for r in(1,1.4983,2,2.004));x=np.tanh(x*3.2)
    x=lfilter(*butter(2,[90/(SR/2),4200/(SR/2)],"band"),x);return x*np.minimum(1,t/.003)*np.exp(-t*(9 if d<.25 else 1.2))*np.clip((d+.04-t)/.04,0,1)
GAL=[(0,1),(1,.5),(1.5,.5),(2,1),(3,.5),(3.5,.5),(4,1),(5,.5),(5.5,.5),(6,1),(7,.5),(7.5,.5)]
EIG=[(i,1) for i in range(8)];TRE=[(0,1.5),(1.5,1.5),(3,1),(4,1),(5,1),(6,1),(7,1)];TTT=[(0,3),(3,3),(6,1),(7,1)]
RH=dict(tread=[(0,2),(2,1),(3,1),(4,2),(6,2)],gallop=GAL,chug=EIG,duel=TRE,siege=TTT)
def sec(s,t0,mel,chords,rh,tr=0,lead="brass",harm=False,arp=False,drums="full"):
    if CALM:return sec_calm(s,t0,mel,chords,rh,tr,lead,harm,arp,drums)
    ev,L=parse(mel);cs=[(r+tr,c) for r,c in map(chord,chords.split())];assert L==8*len(cs),(L,len(cs))
    for t,l,m in ev:
        m+=tr;s.n(lead,m,t0+t,l,.33);s.n("pulse",m,t0+t,l,.11,.3)
        if lead in("gtr","pluck"):s.n("brass",m,t0+t,l,.2 if lead=="gtr" else .17)
        if lead=="pluck":s.n("pluck",m-12,t0+t,l,.25,.3)
        if harm:s.n("brass",third(m,cs[int(t//8)]),t0+t,l,.18,-.4);s.n("str",m+12,t0+t,l,.09,.4)
    for b,(r,c) in enumerate(cs):
        t=t0+b*8
        for i,l in RH[rh]:
            s.n("bass",r,t+i,l,.42);s.n("gtr",r+12,t+i,l,.17,-.7);s.n("gtr",r+12,t+i+.02,l,.17,.7)
        if drums!="none":
            for o in c:s.n("str",r+24+o,t,8,.055,.25)
        if arp:
            q=[0,c[1],c[2],12,c[2],c[1],0,c[2]]
            for i in range(16):s.n("str",r+36+q[i%8],t+i*.5,.5,.10,-.5)
        if drums=="full":
            for i,l in RH[rh]:s.d("k",t+i,.5 if i==int(i) else .34)
            for i in(2,6):s.d("s",t+i,.46)
            s.d("s",t+7.5,.16)
            for i in range(8):s.d("h",t+i,.26 if i%2==0 else .17)
        elif drums=="toms":
            for i in(0,1.5,3,4,5.5,7):s.d("t",t+i,.5);s.d("k",t+i,.3)
            if b>=len(cs)-2:
                for i in range(16):s.d("s",t+i*.5,.08+.02*i+.1*(b-len(cs)+2))
        if b%8==7 and drums=="full":
            for i in range(8):s.d("s" if i<4 else "t",t+4+i*.5,.2+.04*i)
        if b%4==0 and drums=="full":s.d("c",t,.42)
    return t0+L
CALM=None                 # the melody's instrument in a version without drums (third argument)
def sec_calm(s,t0,mel,chords,rh,tr,lead,harm,arp,drums):
    ev,L=parse(mel);cs=[(r+tr,c) for r,c in map(chord,chords.split())];assert L==8*len(cs)
    for t,l,m in ev:
        m+=tr;pick=PICK and CALM=="pluck" and l>=1.5          # long notes picked again and again
        for i in range(int(l*2) if pick else 1):
            tt,ll,g=(t0+t+i*.5,.5,.42 if i%2==0 else .33) if pick else (t0+t,l,.42)
            s.n(CALM,m,tt,ll,g)
            if CALM=="pluck":s.n("pluck",m-12,tt,ll,g*.2/.42,.4)
        s.n("str",m-12,t0+t,l,.10,-.3)
        if CALM=="brass":s.n("str",m,t0+t,l,.16,.2)
        if PICK and CALM!="brass":s.n("brass",m-12,t0+t,l,.13)
        if BOSS:s.n("pulse",m,t0+t,l,.13,.3);s.n("brass",m,t0+t,l,.16,-.1)
        if harm:s.n("str" if PICK and CALM=="pluck" else CALM,third(m,cs[int(t//8)]),t0+t,l,.2,-.45);s.n("str",m,t0+t,l,.13,.4)
    for b,(r,c) in enumerate(cs):
        t=t0+b*8;soft=drums=="toms"
        for i,l in RH[rh]:
            s.n("bass",r,t+i,l,.3);g=.34 if not soft else .24
            s.n("spic",r+12,t+i,l,g,-.4);s.n("spic",r+12+c[2],t+i,l,g*.7,-.2);s.n("spic",r+24,t+i,l,g*.6,.2)
        if BOSS:
            for i,l in RH[rh]:s.n("gtr",r+12,t+i,l,.15 if not soft else .2,-.7);s.n("gtr",r+12,t+i+.02,l,.15 if not soft else .2,.7)
            if not soft:
                for i in(0,3,6):
                    for o in c:s.n("stab",r+24+o,t+i,1,.09,-.2)
        for o in c:s.n("str",r+24+o,t,8,.05,.25)
        q=[0,c[1],c[2],12,c[2],c[1],0,c[2]]
        if not soft or arp:
            for i in range(16):
                s.n("spic",r+36+q[i%8],t+i*.5,.5,.16 if arp else .10,.55);s.n("pluck",r+24+q[i%8],t+i*.5,.5,.12 if i%2==0 else .08,-.55)
        if b%4==0 and not soft:
            for o in(0,7,12):s.n("brass",r+12+o,t,3,.10)
    return t0+L
def build(parts,path,bpm):
    s=Song(bpm,sum(len(p[1].split()) for p in parts)+1);t=0
    for p in parts:t=sec(s,t,*p[:3],**p[3])
    r,c=chord(parts[-1][1].split()[0]);last=parts[-1][3].get("end")
    ir=rng.normal(size=(2,int(SR*1.3)))*np.exp(-np.arange(int(SR*1.3))/SR*5);o=[]
    for q,i in((s.L,ir[0]),(s.R,ir[1])):
        w=fftconvolve(q,lfilter(*butter(1,4000/(SR/2)),i))[:len(q)];o.append(q+w*.22*q.std()/w.std())
    x=np.stack(o,1);x=np.tanh(x/np.abs(x).max()*1.1);x/=np.abs(x).max()/.9;x=x[:int(SR*(t*s.e+1.2))]
    wavfile.write(path,SR,(x*32767).astype(np.int16));print(path,round(len(x)/SR,1),"s",flush=True)
T={}
T["storm"]=(192,"gallop","Dm Dm Bb A","D5:1 D5:.5 D5:.5 F5:1 D5:1 A5:1 G#5:1 A5:2 | D5:1 D5:.5 D5:.5 F5:1 D5:1 Bb5:1 A5:1 F5:2 | D5:1 D5:.5 D5:.5 F5:1 D5:1 A5:1 G#5:1 A5:2 | C#5:1 E5:1 G5:1 A5:1 C#6:4",
 "Dm Dm Bb C Dm Dm Gm A","D5:3 E5:1 F5:2 A5:2 | G5:1 F5:1 E5:1 F5:1 D5:4 | Bb4:3 D5:1 F5:2 D5:2 | E5:1 F5:1 E5:1 C5:1 G5:4 | D5:3 E5:1 F5:2 A5:2 | D6:3 C6:1 A5:4 | Bb5:2 A5:1 G5:1 D5:2 G5:2 | E5:2 C#5:2 A4:1 C#5:1 E5:1 A5:1",
 "Bb C Dm F Gm Bb A A","F5:4 D5:2 F5:2 | G5:4 E5:2 G5:2 | A5:6 D5:1 E5:1 | F5:2 A5:2 C6:4 | Bb5:3 A5:1 G5:2 D5:2 | F5:2 G5:2 Bb5:4 | A5:3 G5:1 E5:2 C#5:2 | A5:8")
T["hunt"]=(176,"chug","Em F Em B","E5:1 E5:1 F5:1 E5:1 G5:1 E5:1 F5:1 D#5:1 | E5:1 E5:1 F5:1 E5:1 A5:1 G5:1 F5:1 D#5:1 | E5:1 E5:1 F5:1 E5:1 G5:1 E5:1 F5:1 D#5:1 | B4:1 D#5:1 F#5:1 A5:1 B5:4",
 "Em F Em F Em G F B","E5:1.5 E5:1.5 G5:1 F5:2 E5:2 | F5:1.5 A5:1.5 F5:1 C5:4 | E5:1.5 E5:1.5 G5:1 B5:2 G5:2 | A5:1 G5:1 F5:1 E5:1 F5:4 | E5:1.5 E5:1.5 G5:1 F5:2 E5:2 | D5:1.5 G5:1.5 B5:1 D6:4 | C6:2 A5:2 F5:2 A5:2 | B5:3 F#5:1 D#5:2 B4:2",
 "C D Em Em Am Bm C B","E5:3 G5:1 C6:4 | D6:3 A5:1 F#5:4 | B5:2 G5:1 B5:1 E6:4 | D6:1 B5:1 G5:1 E5:1 B5:4 | C6:3 B5:1 A5:2 E5:2 | F#5:2 D5:2 B5:4 | G5:2 C6:2 E6:2 C6:2 | D#6:4 B5:4")
T["duel"]=(168,"duel","Cm Cm Ab G","C5:.5 D5:.5 Eb5:1 C5:1 G5:1 C5:1 Ab5:1 G5:2 | C5:.5 D5:.5 Eb5:1 C5:1 G5:1 C5:1 C6:1 B5:2 | C5:.5 D5:.5 Eb5:1 C5:1 Ab5:1 C5:1 C6:1 Ab5:2 | G5:1 F5:1 D5:1 B4:1 G4:4",
 "Cm Ab Bb Gm Ab Bb Cm G","C5:2 G5:3 F5:1 Eb5:1 D5:1 | Eb5:3 C5:1 Ab4:4 | D5:2 Bb5:3 Ab5:1 G5:1 F5:1 | G5:3 D5:1 Bb4:4 | C5:2 Eb5:2 Ab5:2 C6:2 | Bb5:3 Ab5:1 F5:2 D5:2 | Eb5:1 F5:1 G5:1 C6:1 G5:4 | F5:2 D5:2 B4:2 G4:2",
 "Ab Bb Cm Eb Ab Fm G G","C6:3 Bb5:1 Ab5:2 Eb5:2 | D6:3 C6:1 Bb5:2 F5:2 | Eb6:4 D6:2 C6:2 | Bb5:2 G5:2 Eb5:4 | Ab5:2 C6:2 Eb6:2 C6:2 | F5:2 Ab5:2 C6:4 | B5:3 D6:1 G5:2 B5:2 | G5:1 G5:1 Ab5:1 B5:1 D6:4")
T["siege"]=(200,"siege","Am Am F E","A4:1 E5:1 A5:1 G#4:1 E5:1 G#5:1 A5:2 | A4:1 E5:1 A5:1 B4:1 E5:1 B5:1 C6:2 | A4:1 F5:1 A5:1 G4:1 F5:1 A5:1 F5:2 | G#4:1 B4:1 D5:1 E5:1 G#5:4",
 "Am Am F E Am Am Dm E","A4:3 A4:3 B4:2 | C5:3 B4:3 A4:2 | F4:3 A4:3 C5:2 | B4:3 G#4:3 E4:2 | A4:3 A4:3 B4:2 | C5:3 E5:3 A5:2 | G5:3 F5:3 D5:2 | E5:6 r:2",
 "F G Am C F G E E","A5:3 G5:3 F5:2 | B5:3 A5:3 G5:2 | C6:3 B5:3 A5:2 | G5:6 E5:2 | A5:3 C6:3 A5:2 | B5:3 D6:3 B5:2 | E6:4 D6:2 B5:2 | G#5:4 E5:4")

T["desert"]=(172,"siege","D Eb D D","D5:1 D5:1 Eb5:1 D5:1 F#5:1 D5:1 Eb5:1 C5:1 | D5:1 D5:1 Eb5:1 F#5:1 G5:1 F#5:1 Eb5:2 | D5:1 D5:1 Eb5:1 D5:1 F#5:1 D5:1 Eb5:1 C5:1 | Bb4:1 C5:1 D5:1 Eb5:1 D5:4",
 "D D Eb D Gm D Cm D","A5:3 Bb5:1 A5:1 G5:1 F#5:2 | G5:1 F#5:1 Eb5:1 F#5:1 D5:4 | G5:3 A5:1 Bb5:2 G5:2 | F#5:1 G5:1 F#5:1 Eb5:1 D5:4 | D5:2 G5:2 Bb5:2 D6:2 | C6:1 Bb5:1 A5:1 Bb5:1 A5:4 | G5:1 F#5:1 Eb5:1 D5:1 C5:2 Eb5:2 | D5:3 Eb5:1 F#5:1 G5:1 A5:2",
 "Gm F Eb D Gm Cm Eb D","Bb5:4 A5:1 G5:1 A5:1 Bb5:1 | C6:3 Bb5:1 A5:4 | G5:2 Bb5:2 Eb6:3 D6:1 | D6:6 C6:1 Bb5:1 | D6:3 C6:1 Bb5:2 A5:2 | C6:3 Bb5:1 G5:2 Eb5:2 | G5:1 A5:1 Bb5:1 A5:1 G5:2 Eb5:2 | F#5:3 Eb5:1 D5:4")
T["ancient"]=(160,"tread","Am Am Am E","A4:2 A4:1 C5:1 B4:2 G#4:2 | A4:2 A4:1 C5:1 D#5:2 E5:2 | A4:2 A4:1 C5:1 B4:2 G#4:2 | F5:2 E5:1 D#5:1 C5:2 B4:2",
 "Am Am F E Am F F E","E5:3 D#5:1 E5:2 A5:2 | G#5:1 A5:1 G#5:1 F5:1 E5:4 | F5:3 E5:1 D#5:2 C5:2 | B4:2 D#5:1 E5:1 G#5:4 | A5:3 B5:1 C6:2 B5:1 A5:1 | A5:1 G#5:1 F5:1 E5:1 F5:4 | D#5:2 F5:2 A5:2 C6:2 | B5:3 A5:1 G#5:4",
 "F E Am Am F Dm E E","C6:6 B5:1 A5:1 | B5:4 G#5:4 | A5:2 C6:2 E6:4 | D#6:2 E6:1 D#6:1 C6:2 A5:2 | C6:3 A5:1 F5:2 A5:2 | F5:2 A5:2 D6:4 | E6:3 D#6:1 B5:2 G#5:2 | E5:2 G#5:2 B5:4")
T["north"]=(172,"gallop","Dm C Dm Bb","D5:1 A4:.5 A4:.5 D5:1 E5:1 F5:1 E5:1 D5:2 | C5:1 G4:.5 G4:.5 C5:1 D5:1 E5:1 D5:1 C5:2 | D5:1 A4:.5 A4:.5 D5:1 E5:1 F5:1 G5:1 A5:2 | Bb5:1 A5:1 G5:1 F5:1 E5:2 C5:2",
 "Dm C Bb C Dm F C Dm","A5:3 G5:1 F5:1 E5:1 D5:2 | E5:3 F5:1 G5:2 C5:2 | D5:3 F5:1 Bb5:2 A5:2 | G5:3 F5:1 E5:4 | A5:3 G5:1 A5:2 D6:2 | C6:2 A5:2 F5:4 | G5:1 F5:1 E5:1 F5:1 G5:2 E5:2 | D5:6 C5:1 D5:1",
 "Bb C Dm Dm Bb F C C","D6:4 C6:2 Bb5:2 | C6:4 G5:4 | A5:3 D6:1 F6:4 | E6:2 D6:2 A5:4 | Bb5:3 C6:1 D6:2 Bb5:2 | A5:3 Bb5:1 C6:4 | G5:2 C6:2 E6:2 C6:2 | D6:2 C6:2 G5:4")
T["grassland"]=(184,"gallop","Gm F Gm C","G5:1 D5:.5 D5:.5 G5:1 A5:1 Bb5:1 A5:1 G5:1 F5:1 | F5:1 C5:.5 C5:.5 F5:1 G5:1 A5:1 G5:1 F5:1 C5:1 | G5:1 D5:.5 D5:.5 G5:1 A5:1 Bb5:1 C6:1 D6:2 | C6:1 Bb5:1 A5:1 G5:1 E5:2 G5:2",
 "Gm F Gm C Gm Bb F D","D5:1 G5:2 A5:1 Bb5:2 A5:1 G5:1 | A5:3 F5:1 C5:4 | D5:1 G5:2 A5:1 Bb5:2 D6:2 | C6:3 G5:1 E5:4 | D6:1 D6:1 C6:1 Bb5:1 A5:2 G5:2 | F5:1 Bb5:2 C6:1 D6:4 | C6:1 A5:1 F5:1 A5:1 C6:2 A5:2 | F#5:2 A5:2 D5:4",
 "Eb F Gm Gm Eb Bb F D","Bb5:3 G5:1 Eb5:2 G5:2 | C6:3 A5:1 F5:4 | D6:4 Bb5:2 D6:2 | G6:3 F6:1 D6:4 | Eb6:3 D6:1 Bb5:2 G5:2 | D6:2 C6:2 Bb5:4 | A5:2 C6:2 F6:2 C6:2 | D6:4 F#5:2 A5:2")
T["mediterranean"]=(186,"duel","Am G F E","A5:1 E5:1 A5:1 B5:1 C6:1 B5:1 A5:2 | G5:1 D5:1 G5:1 A5:1 B5:1 A5:1 G5:2 | F5:1 C5:1 F5:1 G5:1 A5:1 G5:1 F5:2 | E5:1 F5:1 G#5:1 F5:1 E5:1 E5:1 E5:2",
 "Am Am G G F F E E","E5:1.5 A5:1.5 C6:1 B5:2 A5:2 | C6:1 B5:1 A5:1 G#5:1 A5:4 | D5:1.5 G5:1.5 B5:1 A5:2 G5:2 | B5:1 A5:1 G5:1 F#5:1 G5:4 | C5:1.5 F5:1.5 A5:1 G5:2 F5:2 | A5:1 G5:1 F5:1 E5:1 F5:4 | E5:1 F5:1 G#5:1 B5:1 D6:2 B5:2 | G#5:3 F5:1 E5:4",
 "Dm G C F Dm Am F E","D6:3 C6:1 A5:2 F5:2 | B5:3 D6:1 G5:4 | E6:3 D6:1 C6:2 G5:2 | A5:2 C6:2 F6:4 | D6:3 E6:1 F6:2 D6:2 | E6:2 C6:2 A5:4 | A5:1 C6:1 F6:1 E6:1 C6:2 A5:2 | B5:3 G#5:1 E5:4")
D=dict;n=sys.argv[2];CALM=sys.argv[3] if len(sys.argv)>3 else None;V=sys.argv[4] if len(sys.argv)>4 else "";BOSS=V=="boss";PICK=V in("boss","new");bpm,rh,rc,riff,ac,a,bc,b=T[n];pl="gtr" if n in("storm","hunt","duel","siege") else "pluck" if n in("desert","mediterranean","ancient") else "str"
build([(riff,rc,rh,D(lead=pl,drums="toms")),(a,ac,rh,D()),(a,ac,rh,D(harm=True,arp=True)),(b,bc,rh,D(harm=True)),(riff,rc,rh,D(lead="str" if pl=="gtr" else pl,drums="toms")),
 (a,ac,rh,D(lead=pl,harm=True,arp=True)),(b,bc,rh,D(harm=True,arp=True)),(b,bc,rh,D(harm=True,arp=True,tr=2)),(riff,rc,rh,D(lead=pl,harm=True,tr=2))],f"{sys.argv[1]}/{n}{'_'+V if V else ''}.wav",round(bpm*1.06) if BOSS else bpm)
