"""Blender 5.2: one unit-space mesh per material and damage band, projected atlas in Godot."""
from pathlib import Path
import bpy, bmesh
from mathutils import Vector
root=Path(__file__).parent
bpy.ops.wm.read_factory_settings(use_empty=True)
def part(x,z,y,X,Z,Y,cut=0,dent=0):
    sub=bmesh.new()
    bmesh.ops.create_cube(sub,size=1)
    for v in sub.verts:
        a,b,c=v.co
        u=x+(a+.5)*(X-x)
        w=z+(.5-b)*(Z-z)
        h=y+(c+.5)*(Y-y)
        if a>0 and b<0 and c>0:
            h-=cut
            u-=dent
            w-=dent
        v.co=(u,-w,h)
    bmesh.ops.bevel(sub,geom=list(sub.edges),offset=min(.016,(Y-y)*.22,(X-x)*.22,(Z-z)*.22),segments=1,affect='EDGES',clamp_overlap=True)
    verts={v:bm.verts.new(v.co) for v in sub.verts}
    for f in sub.faces: bm.faces.new([verts[v] for v in f.verts])
    sub.free()
for m in range(4):
    for state in range(3):
        bm=bmesh.new()
        if m==0:
            for k in range(4):
                for r in range(4):
                    if state==2 and k==3 and r==3: continue
                    end=1-.013*((k+r)%3)
                    if state and r>=2 and k>=2: end-=.11*state*((k+r)%2+1)
                    part(0,k*.25+.004,r*.25,end,(k+1)*.25-.004,(r+1)*.25-.006,.07 if state and r==3 else 0)
        elif m==1:
            for r in range(5):
                spans=[0,.5,1] if r%2==0 else [0,.25,.75,1]
                for a,b in zip(spans,spans[1:]):
                    for z in (0,.5):
                        if state and z and b==1 and r>=5-state: continue
                        part(a+.003,z+.003,r*.2,b-.003,z+.497,r*.2+.196,.075 if state and r>1 else 0)
        elif m==2:
            part(.025,.025,0,.975,.975,.935,.14*state,.075*state)
            for a in (0,.915):
                for b in (0,.915):
                    part(a,b,0,a+.085,b+.085,1-.14*state if a and b else 1)
            for a in (0,.5):
                part(a+.006,.01,.934,a+.494,.99,1,.13*state if a else 0,.08*state if a else 0)
        else:
            for r in range(2):
                part(0,0,.5*r,1,1,.5*r+.496,.14*state if r else 0,.09*state if r else 0)
        name=f"Fort_{m}_{state}"
        mesh=bpy.data.meshes.new(name)
        bm.normal_update()
        bm.to_mesh(mesh)
        bm.free()
        obj=bpy.data.objects.new(name,mesh)
        bpy.context.collection.objects.link(obj)
bpy.ops.wm.save_as_mainfile(filepath=str(root/'forts.blend'))
bpy.ops.export_scene.gltf(filepath=str(root/'forts.glb'),export_format='GLB',export_yup=True,export_materials='NONE')
