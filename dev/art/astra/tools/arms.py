"""PALISADE FP arms, authored around the existing carbine Grip and Support sockets.
Camera coordinates in metres, +X right, +Y up, -Z forward."""
from pathlib import Path
import bpy,bmesh,math
from mathutils import Vector, Matrix
out=Path(__file__).parent
bpy.ops.wm.read_factory_settings(use_empty=True)
palette=['515734','343d2c','757550','232720','3d4031','121915','81532f','b8904c','918462','26463f']
materials=[]
for h in palette:
    m=bpy.data.materials.new(h)
    m.diffuse_color=tuple((int(h[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1,)
    m.use_nodes=True
    bsdf=m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value=m.diffuse_color
    bsdf.inputs["Roughness"].default_value=.82
    materials.append(m)
def point(p):return Vector((p[0],-p[2],p[1]))
def piece(a,b,r,s,col,d=1):
    A,B=point(a),point(b)
    vec=B-A
    basis=vec.to_track_quat("Z","Y").to_matrix()
    sub=bmesh.new()
    bmesh.ops.create_cone(sub,cap_ends=True,segments=10,radius1=r,radius2=s,depth=vec.length)
    for v in sub.verts:
        v.co.y*=d
        v.co=basis@v.co+(A+B)/2
    merge(sub,col)
def merge(sub,col):
    vs={v:bm.verts.new(v.co) for v in sub.verts}
    for f in sub.faces:bm.faces.new([vs[v] for v in f.verts]).material_index=col
    sub.free()
def block(p,size,col,bvl=.004):
    sub=bmesh.new()
    bmesh.ops.create_cube(sub,size=1)
    for v in sub.verts:
        v.co=point(p)+Vector((v.co.x*size[0],v.co.y*size[2],v.co.z*size[1]))
    bmesh.ops.bevel(sub,geom=list(sub.edges),offset=bvl,segments=1,affect="EDGES",clamp_overlap=True)
    merge(sub,col)
def sleeve(a,b):
    v=Vector(b)-Vector(a)
    for l,h,r,s,c in [(0,.47,.091,.077,0),(.46,.51,.079,.083,1),(.51,.67,.084,.068,0),(.67,.72,.069,.074,2),(.72,.81,.077,.063,0),(.81,.92,.064,.058,1),(.91,.94,.061,.061,6),(.94,1.04,.054,.05,3)]:
        piece(Vector(a)+v*l,Vector(a)+v*h,r,s,c)
for left in (True,False):
    bm=bmesh.new()
    if left:
        sleeve((-.46,-.235,.17),(-.066,-.038,-.318))
        # Support hand wraps under the fore-end, thumb along the left rail.
        piece((-.069,-.037,-.306),(-.029,.012,-.362),.054,.049,3)
        block((-.051,.012,-.346),(.053,.071,.104),4,.012)
        for i in range(4):
            z=-.305-i*.025
            piece((-.048,-.009,z),(.045,-.012,z),.014,.012,3)
            piece((.044,-.012,z),(.052,.046-i*.003,z),.013,.011,4)
            block((-.075,.02,z),(.014,.035,.021),5)
        piece((-.055,.026,-.303),(-.036,.082,-.385),.019,.014,4)
        # Field watch with recessed face and brass index.
        block((-.135,-.007,-.235),(.078,.03,.069),5,.009)
        block((-.135,.01,-.235),(.056,.009,.046),9)
        block((-.135,.016,-.235),(.032,.003,.004),7)
    else:
        sleeve((.35,-.20,.34),(.078,-.036,.053))
        piece((.079,-.036,.055),(.042,.001,-.018),.054,.05,3)
        block((.044,-.011,.004),(.057,.098,.085),4,.012)
        for i in range(4):
            y=.022-.023*i
            piece((.051,y,-.018),(-.02,y,-.044),.014,.011,3)
            block((.069,y,.004),(.017,.019,.046),5)
        piece((.03,.004,.043),(-.032,.04,.011),.02,.015,4)
    mesh=bpy.data.meshes.new('Support' if left else 'Trigger')
    for m in materials:mesh.materials.append(m)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj=bpy.data.objects.new(mesh.name,mesh)
    bpy.context.collection.objects.link(obj)
bpy.ops.wm.save_as_mainfile(filepath=str(out/'arms.blend'))
bpy.ops.export_scene.gltf(filepath=str(out/'arms.glb'),export_format='GLB',export_yup=True)
