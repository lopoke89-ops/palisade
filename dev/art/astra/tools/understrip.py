"""Understrip surface atlas. Each region has a 2x2 floor, a vertical panel and a wall cap."""
from pathlib import Path
import numpy as np
from PIL import Image
rng=np.random.default_rng(713)
N=360
y,x=(np.indices((N,N))+.5)/N
def noise(n,m):
    return np.asarray(Image.fromarray(rng.standard_normal((m,n)).astype('f')).resize((N,N),Image.Resampling.BICUBIC))
def edge(t):return abs((t+.5)%1-.5)
def band(d,w):return np.maximum(0,1-abs(d)/w)
def joint(d,w):return 1-.69*band(d,w)+.25*band(d-w,w*.46)
def tint(a,b,f):return a+(np.array(b)-a)*np.clip(f,0,1)[:,:,None]
def tile(region,row):
    grain=noise(N,N)
    grit=noise(86,86)
    stain=noise(7,7)+.45*noise(24,24)
    rim=np.minimum(edge(x),edge(y))
    base=[[(83,91,90),(81,80,65),(95,110,122)],[(98,108,108),(101,105,86),(125,145,155)],[(97,109,111),(108,111,93),(142,162,170)]][row][region]
    a=base*(1+.055*grain+.04*grit+.045*stain)[:,:,None]
    if row==0:
        seam=np.minimum(edge(x*2),edge(y*2))
        if region==0:
            # Spalled joints, silty deposits and irregular dark wet patches.
            seam+=.009*grit
            a=tint(a,(32,57,60),.51*(stain-.4))
            a*= (1-.27*(grit>1.4)+.075*noise(24,24))[:,:,None]
            a=tint(a,(123,109,82),.43*(noise(12,9)-1))
        elif region==1:
            # Pressed steel tread plate in the shelter.
            chevron=band(edge(14*y+1.4*edge(12*x)),.14)
            a*= (1+.19*chevron-.15*band(edge(14*y+1.4*edge(12*x)-.21),.15))[:,:,None]
            a=tint(a,(123,76,40),.45*(stain+.6-seam*14))
        else:
            # Porcelain panels, recessed graphite seals, service latch.
            a*=joint(abs(seam-.064),.012)[:,:,None]
            a=tint(a,(38,56,65),((edge(x*2)<.08)&(edge(y*2-.5)<.08)).astype(float))
        a*=joint(seam,.039)[:,:,None]
        bolt=np.hypot(edge(x*2)-.085,edge(y*2)-.085)
    elif row==1:
        seams=edge(y/.35)
        a*=joint(seams,.057)[:,:,None]
        a*=joint(rim,.033)[:,:,None]
        a*= (1-.4*y**3-.08*noise(49,3)*y)[:,:,None]
        if region==0:
            a=tint(a,(42,61,52),.8*(y-.69)*3+.1*stain)
            a=tint(a,(132,78,48),band(edge(x)-.13,.068)*np.maximum(0,1-y*1.6))
        elif region==1:
            a=tint(a,(195,120,52),band(y-.5,.055))
            a*=joint(edge(x)-.0,.065)[:,:,None]
        else:
            a=tint(a,(40,72,85),band(y-.84,.071))
            a=tint(a,(110,195,202),band(y-.82,.013))
        bolt=np.hypot(edge(x)-.105,edge(y)-.14)
    else:
        a*=joint(rim,.045)[:,:,None]*joint(abs(rim-.105),.025)[:,:,None]
        a=tint(a,[(67,77,76),(65,65,51),(77,94,105)][region],(rim<.067)*.8)
        if region==0:
            a=tint(a,(93,68,44),.24*(stain+1))
            a*= (1-.28*(grit>1.1))[:,:,None]
        elif region==1:
            a=tint(a,(189,132,67),((edge(y)<.071)&((x+y)% .24<.125))*.88)
        else:
            a*=joint(abs(y-.5),.011)[:,:,None]
            a=tint(a,(34,71,82),((edge(x)<.185)&(edge(y-.5)<.093))*.88)
        bolt=np.hypot(edge(x)-.152,edge(y)-.152)
    a*= (1-.8*band(bolt,.036)+.31*band(bolt-.033,.014))[:,:,None]
    return np.pad(np.clip(a,0,255).astype('uint8'),((12,12),(12,12),(0,0)),mode='edge')
Image.fromarray(np.vstack([np.hstack([tile(r,k) for r in range(3)]) for k in range(3)])).save(Path(__file__).with_name('understrip.png'))
