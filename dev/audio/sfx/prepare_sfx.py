"""Builds the game's recorded sound effects (v0.12.6). Needs Python with numpy + scipy, and ffmpeg (or set FFMPEG).

  python dev/audio/sfx/prepare_sfx.py design <raw>   raw recordings -> clips/<name>_<n>.flac   (only to change a sound's mix)
  python dev/audio/sfx/prepare_sfx.py pack           clips/*.flac   -> ../sfx.m4a, ../sfx.ogg, sfx-map.json   (then dev/build.py)
  python dev/audio/sfx/prepare_sfx.py desktop        clips/*.flac   -> godot/sfx/*.wav, recorded.json

<raw> holds one folder per pack in PACKS, with the pack's archive unpacked inside it. Every source is CC0 (see README.md).
All the clips travel in one file: a short beep at MARK seconds, then the clips end to end. Browsers disagree by up to ~50 ms
about where a decoded AAC file starts, so the game finds the beep and shifts every start time by the difference.
"""
import sys,os,re,json,glob,subprocess
import numpy as np
from scipy.signal import butter,sosfilt,bilinear,lfilter,resample_poly
HERE=os.path.dirname(os.path.abspath(__file__));CLIPS=os.path.join(HERE,'clips');FF=os.environ.get('FFMPEG','ffmpeg')
SR=48000;MARK=.1;LEAD=.35;GAP=.06;MASTER=.55   # MASTER: the game's own output gain, already in the loudness targets
PACKS=dict(firearms='the-free-firearm-sound-library',bangs='25-cc0-bang-firework-sfx',woodmetal='100-cc0-metal-and-wood-sfx',
  breaking='75-cc0-breaking-falling-hit-sfx',woodcrack='35-wooden-crackshitsdestructions',steps='fantozzis-footsteps-grasssand-stone',
  shotgunreload='shotgun-reload-sound-effects',reload='gun-reload-sounds',cock='gun-reload-sounds',glass='glass-break',swish='swishes-sound-pack',
  misc100='100-cc0-sfx',misc200='100-cc0-sfx-2',water='40-cc0-water-splash-slime-sfx',sword='20-sword-sound-effects-attacks-and-clashes',
  elec='electricity-game-sound-pack',cavein='cave-in')

# ---- small audio toolbox
RAW='';_files={};_cache={}
def find(ref):
    pack,name=ref.split(':')
    if pack not in _files:
        assert pack in PACKS,pack
        _files[pack]=sorted(f for f in glob.glob(f'{RAW}/{pack}/**/*',recursive=True) if re.search(r'\.(wav|ogg|flac|mp3|aif)$',f) and '__MACOSX' not in f and not os.path.basename(f).startswith('._'))
    hit=[f for f in _files[pack] if os.path.splitext(os.path.basename(f))[0]==name]
    assert hit,f'{ref} not found';return hit[0]
def load(ref):
    """one channel, not a mixdown: two spaced microphones cancel each other when summed"""
    if ref not in _cache:
        r=subprocess.run([FF,'-v','error','-i',find(ref),'-af','pan=mono|c0=c0','-ar',str(SR),'-f','f32le','-'],capture_output=True,check=True)
        _cache[ref]=np.frombuffer(r.stdout,np.float32).astype(float)
    return _cache[ref]
db=lambda v:10**(v/20)
def filt(x,kind,f,o=2):return sosfilt(butter(o,f,kind,fs=SR,output='sos'),x)
def rate(x,r):
    """tape speed: r<1 is slower and deeper; a pair glides from the first to the second, like something flying off"""
    if r==1:return x
    if isinstance(r,tuple):
        n=int(len(x)*2/sum(r))-2;p=np.cumsum(np.linspace(r[0],r[1],n));return np.interp(p[p<len(x)-1],np.arange(len(x)),x)
    return np.interp(np.arange(0,len(x)-1,r),np.arange(len(x)),x)
def env(x,rel=.05):
    a=np.abs(x);k=np.exp(-1/(rel*SR));o=np.empty_like(a);v=0.
    for i,s in enumerate(a):v=s if s>v else v*k;o[i]=v
    return o
def squash(x,amount,rel=.05):
    """lifts the quiet tail towards the crack, the way a mix engineer thickens a gunshot; 0 leaves it alone"""
    if not amount:return x
    e=np.maximum(env(x,rel)/np.abs(x).max(),db(-60));return x*e**-amount
def fades(x,fi=.0008,fo=.05):
    x=x.copy();a=max(1,int(fi*SR));b=min(len(x)-1,max(1,int(fo*SR)));x[:a]*=np.linspace(0,1,a);x[-b:]*=.5+.5*np.cos(np.linspace(0,np.pi,b));return x
def shots(x,sep=1.):
    """start of each separate shot in a take"""
    a=np.abs(x);out=[];th=a.max()*.35;i=0
    while i<len(a):
        j=np.argmax(a[i:]>th)
        if a[i+j]<=th:break
        p=i+j;w=a[max(0,p-int(.004*SR)):p+1];out.append(max(0,p-len(w)+int(np.argmax(w>th*.12))-24));i=p+int(sep*SR)
    return out
def onset(x,th=.06):
    """trims silence before the hit so nothing answers late"""
    return max(0,int(np.argmax(np.abs(x)>np.abs(x).max()*th))-24)
_ab=None
def aweight(x):
    global _ab
    if _ab is None:
        f=[20.598997,107.65265,737.86223,12194.217];w=[2*np.pi*v for v in f];n=[w[3]**2*db(1.9997),0,0,0,0]
        d=np.polymul([1,2*w[3],w[3]**2],[1,2*w[0],w[0]**2]);_ab=bilinear(n,np.polymul(np.polymul(d,[1,w[2]]),[1,w[1]]),SR)
    return lfilter(*_ab,x)
def loud(x,w=.05):
    """loudest 50 ms, in dB"""
    w=min(int(w*SR),len(x));c=np.cumsum(np.r_[0,x*x]);return 10*np.log10((c[w:]-c[:-w]).max()/w+1e-12)

# ---- layers
def L(ref,g=0,at=0,r=1,dur=None,shot=None,t=None,hp=None,lp=None,sq=0,fo=.06,fi=.0008,dec=0,th=.06):
    """one recording. dec: dies away with this time constant. shot: which shot of the take; t: start in seconds (default: the first hit); g in dB after levelling to the same peak"""
    x=load(ref);s=shots(x)[shot] if shot is not None else int(t*SR) if t is not None else onset(x,th)
    n=int((dur or 9)*(sum(r)/2 if isinstance(r,tuple) else r)*SR);x=x[s:s+n];x=rate(x,r)
    if hp:x=filt(x,'high',hp)
    if lp:x=filt(x,'low',lp)
    if dec:x=x*np.exp(-np.arange(len(x))/SR/dec)
    x=squash(x,sq);x=x/np.abs(x).max();return fades(x,fi,min(fo,len(x)/SR*.6))*db(g),at
def sub(f0,f1,dur,g=0,at=0):
    """the chest thump under a blast: small microphones don't catch it"""
    t=np.arange(int(dur*SR))/SR;f=f0*(f1/f0)**(t/dur);x=np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-t/dur*4.5);return fades(x,.003,.02)*db(g),at
def mix(dur,layers,drive=0,fo=.12):
    o=np.zeros(int(dur*SR))
    for x,at in layers:
        a=int(at*SR);n=min(len(x),len(o)-a);o[a:a+n]+=x[:n]
    o=filt(o,'high',28);o/=np.abs(o).max()
    if drive:o=np.tanh(o*db(drive))   # soft clipping: denser, not just louder
    return fades(o/np.abs(o).max(),.0005,fo)

FA='firearms:'
def recipes():
    R={}
    # guns. (loudness target in dB(A), loudest 50 ms; the synth sounds they replace measured the same way, see README.md)
    R['ar']=-28,[mix(.36,[L(FA+'C_28P',shot=k,sq=.22,hp=70,dur=.36),sub(150,48,.09,-7)],4) for k in range(4)]
    R['smg']=-31.5,[mix(.3,[L(FA+'P_30P',shot=k,sq=.2,hp=130,dur=.3),sub(190,75,.05,-11)],4) for k in range(4)]
    R['rifle']=-32,[mix(.5,[L(FA+'U_14P',shot=k,sq=.4,hp=90,dur=.5)],4) for k in range(4)]
    R['pistol']=-31,[mix(.42,[L(FA+f,shot=k,sq=.35,hp=90,dur=.42),sub(170,60,.06,-9)],3) for f,k in(('A_42P',0),('A_42P',1),('X_39P',0),('X_39P',1))]
    R['sniper']=-26,[mix(1.3,[L(FA+'M_21P',shot=k,sq=.45,hp=45,dur=1.1),L(FA+'M_26P',-9,.02,shot=k,sq=.3,lp=5000,dur=1.25,fo=.6),sub(98,32,.28,-3)],5,.5) for k in range(3)]
    R['shotgun']=-23.5,[mix(.8,[L(FA+f,shot=k,sq=.4,hp=40,dur=.8,fo=.4),sub(88,32,.22,-2)],5,.3) for f,k in(('O_21P',0),('O_21P',1),('K_22P',0),('K_22P',1))]
    R['rack']=-33,[mix(.42,[L('reload:assaultriflereload1_0',t=1.03,dur=.42)]),mix(.42,[L('reload:assaultriflereload1_0',t=1.03,dur=.42,r=.93)])]
    R['pump']=-34,[mix(.4,[L('cock:shotguncock_0',t=.045,dur=.4)]),mix(.4,[L('cock:shotguncock_0',t=.045,dur=.4,r=.94)])]
    R['shellin']=-39,[mix(.2,[L('shotgunreload:4 Shell Reload',t=t,dur=.2,r=.8)]) for t in(1.14,2.2,3.255)]
    R['dry']=-41,[mix(.12,[L('misc100:switch_01',dur=.12,hp=300)])]
    # blasts: a 12-gauge slowed right down is the body, a real cannon the crack, rubble the tail
    deb=lambda n,g,at:L('breaking:bfh1_rock_falling_0%d'%n,g,at,r=.8)
    R['boom']=-19.5,[mix(1.45,[L(FA+f,0,0,r=.42,shot=k,sq=.45,lp=6000,dur=1.4,fo=.7),L('bangs:cannon_0%d'%c,-3),deb(d,-15,.16),deb(e,-19,.42),sub(76,27,.7,1)],6,.6) for f,k,c,d,e in(('O_21P',0,2,1,3),('K_22P',0,4,3,8),('N_30P',0,2,2,9))]
    R['bigboom']=-19.5,[mix(2.2,[L(FA+f,0,0,r=.3,shot=k,sq=.5,lp=5000,dur=2.1,fo=1.2),L('bangs:cannon_01',-1,r=.8),L('misc200:sfx100v2_thunder_01',-8,.1,t=.95,dur=2,fo=1.2),deb(1,-15,.22),deb(3,-17,.5),deb(9,-20,.85),sub(62,21,1.1,2)],7,1.) for f,k in(('O_21P',1),('K_22P',1))]
    R['rocket']=-27,[mix(.95,[L('bangs:cannon_05',0,r=.8,lp=5000),L('misc200:sfx100v2_air_01',-2,.02,r=a,t=.05,dur=.9,lp=6500,dec=.26,fi=.02,fo=.5),sub(150,50,.2,-6)],4,.4) for a in((.95,.3),(1.05,.35))]
    # bullets landing
    crk=lambda n,g:L('woodmetal:wood_cracking_0%d'%n,g,.004,dur=.12)
    R['hit0']=-34,[mix(.2,[L(f,dur=.2,r=r),crk(c,-9)],2,.07) for f,r,c in(('woodmetal:wood_hit_01',1,2),('woodmetal:wood_hit_04',1,3),('misc200:sfx100v2_wood_02',1,2),('breaking:bfh1_wood_hit_03',1.1,4),('misc200:sfx100v2_wood_hit_03',1.15,3))]
    R['hit1']=-32,[mix(.26,[L(f,dur=.26,r=r),L('breaking:bfh1_hit_08',-6,dur=.12)],2,.09) for f,r in(('breaking:bfh1_rock_breaking_03',.85),('breaking:bfh1_rock_falling_08',.95),('breaking:bfh1_rock_falling_02',1.1),('misc200:sfx100v2_stones_01',.8),('breaking:bfh1_rock_breaking_02',.8))]
    R['hit2']=-27.5,[mix(.42,[L(f,dur=.42,r=r)],2,.2) for f,r in(('woodmetal:metal_hit_03',1.1),('woodmetal:metal_hit_01',.9),('misc200:sfx100v2_metal_hit_01',1.15),('woodmetal:metal_sheet_02',.95),('breaking:bfh1_metal_hit_02',1))]
    R['shieldhit']=-32,[mix(.34,[L(f,dur=.34,r=r),L('breaking:bfh1_metal_hit_04',-7,dur=.2)],2,.15) for f,r in(('woodmetal:metal_hit_05',.8),('breaking:bfh1_metal_hit_03',.9),('woodmetal:metal_hit_04',.75))]
    R['collapse']=-28,[mix(1.15,[L('woodcrack:'+c,0,r=.85,dur=1.),L('misc100:slam_02',-3,.05,r=.8),deb(d,-7,.12),deb(e,-10,.4),sub(85,38,.3,-5)],4,.45) for c,d,e in(('crack07.mp3',1,3),('crack08.mp3',3,2),('crack09.mp3',2,9))]
    R['core']=-32,[mix(.45,[L(f,0,r=r,dur=.45),sub(80,38,.3,-3)],3,.2) for f,r in(('woodmetal:wood_slam_04',.85),('woodcrack:impactwood14.mp3',1),('woodmetal:wood_close_01',.8))]
    R['bottle']=-30,[mix(.95,[L(f,0,r=r,dur=.8),L('misc200:sfx100v2_air_01',-5,.05,r=(.5,.25),t=.05,dur=.9,lp=2200,dec=.3,fi=.04,fo=.6),L('bangs:bang_03',-9,.03,r=.8,lp=900)],2,.4) for f,r in(('glass:glass_breaking',1),('breaking:bfh1_glass_breaking_04',.85))]
    R['hurt']=-36,[mix(.26,[L('breaking:bfh1_hit_02',0,r=1.5,dur=.26),L(f,-3,r=.9,dur=.16,lp=5500)],3,.12) for f in('breaking:bfh1_hit_03','misc200:sfx100v2_hit_02','breaking:bfh1_hit_08')]
    # building and moving
    R['place0']=-34,[mix(.36,[L('woodmetal:wood_hammer_01',0,r=r),L('woodmetal:wood_hit_04',-4,.13,r=r*1.05),L('woodmetal:wood_hit_01',-12,.0,r=r)],2) for r in(1,.93,1.07)]
    R['place1']=-34,[mix(.5,[L(f,0,r=.8,dur=.5),L('breaking:bfh1_hit_08',-3,.02,r=.8),L('misc200:sfx100v2_stones_03',-9,.2,r=.75)],2,.2) for f in('misc200:sfx100v2_stones_02','breaking:bfh1_rock_falling_02','breaking:bfh1_rock_falling_01')]
    R['place2']=-29,[mix(.75,[L('woodmetal:hammer_0%d'%a,-3,r=.9),L('woodmetal:hammer_0%d'%b,-1,.17,r=.9),L('misc200:sfx100v2_metal_hit_01',0,.33,r=1.05,dur=.42)],2,.25) for a,b in((1,4),(3,1))]
    R['gather']=-41,[mix(.2,[L(f,dur=.2,r=r)],0,.08) for f,r in(('breaking:bfh1_metal_falling_04',.8),('breaking:bfh1_metal_hit_01',.8),('breaking:bfh1_metal_falling_03',.8))]
    R['drop']=-40,[mix(.4,[L(f,0,r=r,dur=.3),L('steps:Fantozzi-Sand'+s,-13,.03,lp=4000)],2,.15) for f,r,s in(('misc200:sfx100v2_footstep_wood_03',.8,'L1'),('breaking:bfh1_hit_07',.9,'R1'),('misc100:slam_04',.75,'L2'))]
    R['step']=-47,[mix(.24,[L('steps:Fantozzi-Stone'+s,0,dur=.24),L('misc200:sfx100v2_footstep_wood_01',-6)],0,.1) for s in('L1','R1','L2','R2')]
    R['roll']=-39,[mix(.5,[L('steps:Fantozzi-Sand'+a,-2,0,r=.8),L('steps:Fantozzi-Sand'+b,-5,.15,r=.75),L('misc200:sfx100v2_footstep_wood_03',0,.33,r=.8)],2,.12) for a,b in(('L1','R1'),('R2','L3'))]
    R['lob']=-37,[mix(.26,[L('swish:'+s,0,r=r),L('misc200:sfx100v2_air_03',-6,.01,r=(.8,.45),dur=.2,lp=5000,dec=.06)],0,.1) for s,r in(('swish-9',1.2),('swish-7',1.3),('swish-1',1.1))]
    R['slash']=-29,[mix(.42,[L('sword:sword.%d'%n,0,r=r,dur=.4),L('swish:swish-9',-3,0,r=.7)],2,.2) for n,r in((8,.8),(6,.7),(4,.75))]
    # water, chain, machines, rock, electricity
    R['splash']=-29.5,[mix(.75,[L('water:'+f,0,r=.85,dur=.75),L('water:splash_04',-5,r=.9,dur=.4)],2,.3) for f in('splash_12','splash_02','splash_14')]
    R['harpoon']=-32,[mix(.45,[L('breaking:bfh1_metal_hit_06',0,r=.85),L('bangs:shot_01',-2,r=.9),L('swish:swish-9',-3,.04,r=.7)],3,.2)]
    R['chain']=-42,[mix(.4,[L('woodmetal:'+f,0,r=.8,dur=.4,th=.2)],2,.12) for f in('keys_02','keys_05')]
    R['drill']=-36.5,[mix(.72,[L('misc200:sfx100v2_loop_machine_04',0,t=t,dur=.72,r=1.15,fi=.05,fo=.15),deb(3,-13,.1)],4,.15) for t in(.3,2.)]
    R['rumble']=-42,[mix(1.,[L('misc200:sfx100v2_thunder_01',0,t=t,dur=1.,lp=420,fi=.06,fo=.5),sub(46,33,.9,-2)],3,.4) for t in(.95,2.)]
    R['rockfall']=-32,[mix(1.35,[deb(a,0,0),deb(b,-2,.17),deb(c,-4,.42),L('misc100:slam_02',-1,.02,r=.7),L('cavein:cave_in_-_starninjas_0',-10,.05,t=.4,dur=1.25,r=.7,dec=.5,fo=.7),sub(62,30,.7,-1)],4,.5) for a,b,c in((1,3,2),(2,1,9))]
    R['flood']=-38,[mix(1.55,[L('misc200:sfx100v2_loop_water_03',0,t=.5,dur=1.5,r=.8,fi=.12,fo=.6),L('misc200:sfx100v2_loop_water_02',-3,t=.5,dur=1.5,fi=.12,fo=.6)],3,.5)]
    R['zap']=-21.5,[mix(.42,[L('elec:snaploop',0,t=t,dur=.38,sq=.45,hp=300),L('bangs:shot_02',-3,r=1.1),sub(105,48,.24,-6)],5,.15) for t in(.26,1.,2.4)]
    return R

def design(raw):
    global RAW;RAW=raw;os.makedirs(CLIPS,exist_ok=True)
    for f in glob.glob(CLIPS+'/*.flac'):os.remove(f)
    gains={}
    for name,(target,vs) in recipes().items():
        gs=[]
        for n,x in enumerate(vs,1):
            x=x*db(-1.5);gs.append(target-loud(aweight(x)))   # stored just under full scale; the game applies the gain
            r=subprocess.run([FF,'-v','error','-y','-f','f64le','-ar',str(SR),'-ac','1','-i','-','-sample_fmt','s16','-map_metadata','-1','-fflags','+bitexact','-flags:a','+bitexact',f'{CLIPS}/{name}_{n}.flac'],input=x.tobytes(),check=True)
        gains[name]=[round(float(db(g))/MASTER,3) for g in gs]
    json.dump(gains,open(HERE+'/gains.json','w'),indent=0);print(len(gains),'sounds,',sum(map(len,gains.values())),'clips')

def pack():
    gains=json.load(open(HERE+'/gains.json'));at=LEAD;out=[];m={}
    o=np.zeros(int(LEAD*SR));k=int(MARK*SR);t=np.arange(int(.004*SR))/SR;o[k:k+len(t)]=.8*np.sin(2*np.pi*3000*t);out.append(o)
    for name,gs in gains.items():
        m[name]=[]
        for n,g in enumerate(gs,1):
            r=subprocess.run([FF,'-v','error','-i',f'{CLIPS}/{name}_{n}.flac','-f','f32le','-'],capture_output=True,check=True);x=np.frombuffer(r.stdout,np.float32)
            m[name].append([round(at,4),round(len(x)/SR,3),g]);pad=int(round(GAP*SR));out+=[x,np.zeros(pad)];at+=(len(x)+pad)/SR
    x=np.concatenate(out).astype(np.float32);base=['-f','f32le','-ar',str(SR),'-ac','1','-i','-','-map_metadata','-1','-fflags','+bitexact','-flags:a','+bitexact']
    for ext,enc in(('m4a',['-c:a','aac','-b:a','112k','-movflags','+faststart']),('ogg',['-c:a','libopus','-b:a','80k'])):
        subprocess.run([FF,'-v','error','-y',*base,*enc,os.path.join(HERE,'..','sfx.'+ext)],input=x.tobytes(),check=True)
    json.dump({'mark':MARK,'s':m},open(HERE+'/sfx-map.json','w'),separators=(',',':'));print('%.1f s'%(len(x)/SR),{e:os.path.getsize(os.path.join(HERE,'..','sfx.'+e)) for e in('m4a','ogg')})

def desktop():
    # the desktop game's copies: <name>.wav, <name>_2.wav, ... at half level (PalAudio.HEADROOM). Only names it already has
    gains=json.load(open(HERE+'/gains.json'));dst=os.path.join(HERE,'..','..','..','godot','sfx');done={};left=[]
    for name,gs in gains.items():
        if not os.path.exists(f'{dst}/{name}.wav'):left.append(name);continue
        for f in glob.glob(f'{dst}/{name}_[0-9]*.wav'):os.remove(f)
        for n,g in enumerate(gs,1):
            subprocess.run([FF,'-v','error','-y','-i',f'{CLIPS}/{name}_{n}.flac','-af',f'volume={g*.5:.4f}','-ar','44100','-c:a','pcm_s16le','-map_metadata','-1','-fflags','+bitexact','-flags:a','+bitexact',f'{dst}/{name}{"" if n==1 else "_%d"%n}.wav'],check=True)
        done[name]=len(gs)
    json.dump(done,open(dst+'/recorded.json','w'),indent=0,sort_keys=True);print(len(done),'sounds,',sum(done.values()),'takes; not in the desktop game:',left)

if __name__=='__main__':
    if sys.argv[1:2]==['design'] and len(sys.argv)==3:design(sys.argv[2])
    elif sys.argv[1:]==['pack']:pack()
    elif sys.argv[1:]==['desktop']:desktop()
    else:sys.exit(__doc__)
