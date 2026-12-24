"""Bake deterministic Yard surface colour multipliers. Coordinates follow PalMaps.layout."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
import random, math
OUT=Path(__file__).parent
def bake(n):
    scale=96
    size=n*scale
    rng=np.random.default_rng(150+n)
    rand=random.Random(n)
    ox,oy=(0,0) if n==16 else (2,6)
    def noise(k):
        a=rng.standard_normal((k,k)).astype("f")
        return np.asarray(Image.fromarray(a).resize((size,size),Image.Resampling.BICUBIC))
    def points(pairs):
        return [((x+ox)*scale,(y+oy)*scale) for x,y in pairs]
    trail=Image.new('L',(size,size))
    brush=ImageDraw.Draw(trail)
    for route in [
        [(1.5,13.5),(3,12),(4.5,11.5),(6,11.3),(8,10.6),(10,11.2),(11.5,11.5)],
        [(2.5,7.5),(2.9,9),(2.6,10.4),(4.5,11.5),(6,12.6),(7.5,13.5)],
        [(6,11.3),(6.8,9),(6.4,7.4),(6.5,6.5),(9,5.3),(10.5,4.5)],
        [(8,10.6),(9.5,9.5),(10.5,8.1),(12.5,7.5)],
        [(11.5,11.5),(12.1,12.6),(13.5,14.5)]]:
        brush.line(points(route),fill=255,width=68,joint="curve")
    if n==24:
        for route in [[(3,3),(6,6),(8.5,12.5)],[(9,2),(10,6),(12.5,10.5)],
                      [(14,3),(12.5,10.5)],[(18.5,4.5),(20,9),(14.5,13.5)],
                      [(13.5,17.5),(16,18.5),(19.5,20.5)]]:
            brush.line([(u*scale,v*scale) for u,v in route],fill=200,width=63,joint="curve")
    path=np.asarray(trail.filter(ImageFilter.GaussianBlur(33)),dtype="f")/170
    y,x=np.ogrid[:size,:size]
    border=np.minimum(np.minimum(x,size-x),np.minimum(y,size-y))/scale
    fractal=.55*noise(n*2)+.29*noise(n*5)+.16*noise(n*17)
    path=np.clip(path*(1+.43*fractal),0,1)
    moss=np.clip(1.18-border*.64+.52*fractal,0,1)*(1-path)
    grit=noise(size//2)
    base=1+.12*fractal+.052*grit+.05*noise(n*12)
    rgb=np.stack([base*(.94+.26*path-.39*moss),
                  base*(1.01+.32*path+.065*moss),
                  base*(1.08+.36*path-.26*moss)],axis=2)
    img=Image.fromarray(np.clip(rgb*128,0,255).astype('uint8'))
    draw=ImageDraw.Draw(img)
    for _ in range(n*n*3):
        cx,cy=rand.randrange(size),rand.randrange(size)
        for j in range(rand.randint(3,12)):
            a,b=int(rand.gauss(cx,14)),int(rand.gauss(cy,14))
            if not (0<=a<size and 0<=b<size): continue
            if rand.random()<.54*path[b,a]: continue
            angle=rand.random()*6.28
            if rand.random()<.28+.53*moss[b,a]:
                length=rand.uniform(5,19)
                dx,dy=length*math.cos(angle),length*math.sin(angle)
                draw.line([(a,b),(a+dx,b+dy)],(59,67,62),3)
                draw.line([(a,b-1),(a+dx,b+dy-1)],rand.choice([(175,145,92),(126,140,78),(89,91,71)]),2)
            else:
                r=rand.choices([1.4,2,3,4,6],[25,30,21,12,3])[0]
                shape=[(a+r*math.cos(angle+i*1.25),b+.83*r*math.sin(angle+i*1.25)) for i in range(5)]
                draw.polygon([(u+1,v+2) for u,v in shape],(75,81,83))
                draw.polygon(shape,rand.choice([(142,168,190),(121,152,174),(94,109,124),(167,181,184)]))
                if r>=3: draw.line([(a-.6*r,b-.1*r),(a,b-.62*r),(a+.55*r,b-.28*r)],(197,217,227),2)
    img.save(OUT/f"yard_detail_{n}.png")
for n in (16,24): bake(n)
