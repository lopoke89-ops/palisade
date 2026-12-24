"""Generate a padded albedo atlas. Columns match Pal.MAT, rows are walls, caps, door inserts."""
import numpy as np
from PIL import Image
from pathlib import Path
rng=np.random.default_rng(31415)
N=360
pad=N//30

y,x=(np.indices((N,N))+.5)/N
def noise(w,h,source=rng):
    return np.asarray(Image.fromarray(source.standard_normal((h,w)).astype("f")).resize((N,N),Image.Resampling.BICUBIC))
def edge(t):
    return abs((t+.5)%1-.5)
def band(t,w):
    return np.clip(1-t/w,0,1)
def surface(rgb,f):
    return f[:,:,None]*np.array(rgb)
def inset(d,width,lip):
    return 1-.69*band(d,width)+.23*band(abs(d-width),lip)
def studs(a,u,v,r):
    d=np.hypot(u,v)
    a[d<r*1.23]=[42,37,31]
    a[d<r*.78]=[103,103,94]
    a[(d<r*.7)&(v<-.1*r)]=[206,195,166]
def tile(m,row):
    fine=noise(N,N)
    ex,ey=edge(x),edge(y)
    rim=np.minimum(ex,ey)
    if row==2:
        # Narrow doors get wide stiles and two iron straps visible at gameplay zoom.
        t=x*(3 if m<2 else 2)
        a=surface([(138,89,50),(117,68,39),(78,96,105),(91,95,93)][m],
                  (1+.065*noise(60,5)+.03*fine)*inset(edge(t),.08,.035))
        rail=abs(ey-.19)
        if m>=2:
            rail=np.minimum(rail,abs(y-.5))
        mask=(rail<.049)|(ex<.09)
        a[mask]=surface((57,61,60),1+.07*fine)[mask]
        a*=inset(abs(rail-.049),.017,.009)[:,:,None]
        studs(a,(ex-.165)*.5,ey-.19,.026)
        a*=inset(np.minimum(.5*ex,ey),.033,.013)[:,:,None]
    elif m==0:
        # Quarter-sawn planks with fibres curving around elliptical knots.
        u,v=(x,y) if row==0 else (y,x)
        n=4 if row==0 else 5
        t=v*n
        k=np.minimum(np.hypot((u-.29)*.55,v-1.48/n),np.hypot((u-.74)*.68,v-3.54/n))
        warp=v+.006*np.sin(9*u+v*25)+.018*np.exp(-k*28)+.002*noise(5,18)
        rings=edge(warp*32+.34*np.sin(warp*52+4*u))
        fibre=noise(9,126) if row==0 else noise(126,9)
        f=1+.045*fine+.071*fibre-.19*band(rings,.21)
        f*=1+.105*np.sin(np.floor(t)*4+1)-.55*band(k,.031)-.22*band(abs(k-.029),.006)
        f*=inset(edge(t+.007*noise(14,13)),.093,.06)
        f*=1-.43*(edge(t)<.023+.008*fine)
        a=surface((174,125,78),f)
        studs(a,edge(u)-.081,(edge(t)-.5)/n,.017)
    elif m==1:
        # Running bond, half-bricks at the corners and a recessed lime joint.
        t=y*(5 if row==0 else 4)
        u=x*2+.5*(np.floor(t)%2)
        j=np.minimum(edge(t),edge(u)*2)+.016*noise(75,75)+.009*fine
        shade=np.sin(np.floor(t)*17.3+np.floor(u)*8.8+1.3)
        f=1+.15*shade+.053*noise(22,22)+.085*fine-.22*(fine>1.28)
        f*=1-.37*band(abs(j-.075),.063)+.18*band(edge(t-.128),.064)
        a=surface((158,78,53),f)
        a[:,:,1]+=9*shade
        a[j<.061]=surface((148,130,108),1+.095*fine)[j<.061]
    elif m==2:
        # Folded steel perimeter channel and broad inset plates. Oxide follows cut edges.
        seams=np.minimum(abs(rim-.105),abs(x-.5))
        grain=.034*fine+.045*noise(4,158)
        f=1+grain-.145*(rim<.10)+.05*(x>.5)
        f*=inset(seams,.028,.012)
        f+=.24*band(abs(rim-.024),.012)
        if row==0:
            f*=1-.32*band(abs(edge(x*2)-.49),.06)+.18*band(abs(edge(x*2)-.43),.045)
        a=surface((126,143,149),f)
        rust=(seams<.012+.017*noise(28,19))&(noise(13,13)+.33*fine>.19)
        a[rust]=surface((125,69,40),1+.2*fine)[rust]
        studs(a,ex-.057,ey-.057,.024)
        studs(a,x-.5,ey-.057,.021)
    else:
        # Cast concrete, recessed tie holes, formwork joint and chipped aggregate.
        grit=noise(100,100)
        f=1+.077*fine+.043*noise(21,23)-.29*(grit>1.18)+.13*(grit< -1.25)
        if row==0:
            f*=inset(abs(y-.5),.019,.008)
            f+=.027*noise(65,3)
            d=np.hypot(ex-.15,ey-.18)
            f*=1-.78*(d<.024)+.22*band(abs(d-.031),.009)
        f*=1-.38*(rim<.012+.015*noise(44,44))
        a=surface((149,145,133),f)
    a*=inset(rim,.023,.012)[:,:,None]
    return np.pad(np.clip(a,0,255).astype("uint8"),((pad,pad),(pad,pad),(0,0)),mode="edge")
Image.fromarray(np.vstack([np.hstack([tile(m,r) for m in range(4)]) for r in range(3)])).save(Path(__file__).with_name("blocks.png"))

