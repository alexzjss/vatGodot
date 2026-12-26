from math import sqrt
from pathlib import Path
from struct import unpack
import sys

from io_scene_fbx.parse_fbx import parse

sys.path.insert(0,str(Path(__file__).resolve().parent))
from forge import BUILD, GLOW, MODELS, ROOT, TEXTURES, katanas


def child(node, key):
    return next(item for item in node.elems if item.id==key)


def png_size(path):
    with path.open("rb") as file:
        header=file.read(24)
    if header[:8]!=b"\x89PNG\r\n\x1a\n" or header[12:16]!=b"IHDR":
        raise ValueError(f"Invalid PNG: {path}")
    return unpack(">II",header[16:24])


def inspect(model_id, key):
    path=ROOT/MODELS/(model_id+".fbx")
    file_size=path.stat().st_size
    assert file_size>0, model_id
    doc,_=parse(str(path))
    settings={node.props[0]:node.props[4] for node in
              child(child(doc,b"GlobalSettings"),b"Properties70").elems if node.id==b"P"}
    assert (settings[b"UpAxis"],settings[b"UpAxisSign"],settings[b"FrontAxis"])==(1,1,2),model_id
    meters=settings[b"UnitScaleFactor"]*.01
    nodes=child(doc,b"Objects").elems
    model,=[node for node in nodes if node.id==b"Model"]
    geometry,=[node for node in nodes if node.id==b"Geometry"]
    props={node.props[0]:node.props[4:] for node in child(model,b"Properties70").elems if node.id==b"P"}
    for name,default in ((b"Lcl Translation",[0,0,0]),(b"Lcl Rotation",[0,0,0]),
                         (b"Lcl Scaling",[1,1,1])):
        assert max(abs(v-d) for v,d in zip(props.get(name,default),default))<1e-4,(model_id,props)
    points=child(geometry,b"Vertices").props[0]
    polys=child(geometry,b"PolygonVertexIndex").props[0]
    triangle_count=face=0
    for v in polys:
        face+=1
        if v<0:
            triangle_count+=face-2
            face=0
    mins=[min(points[axis::3])*meters for axis in range(3)]
    maxs=[max(points[axis::3])*meters for axis in range(3)]
    assert maxs[2]>.40 and maxs[2]>(maxs[1]-mins[1]) and min(mins[0],mins[1])<0, (model_id,mins,maxs)
    assert mins[2]<.001 and maxs[2]>abs(mins[2]),(model_id,mins,maxs)
    assert triangle_count>900 and len(points)%3==0, (model_id,triangle_count)
    # A real grip/throat surface must surround the root, not a centered scene helper.
    nearest=meters*min(sqrt(x*x+y*y+z*z) for x,y,z in zip(points[::3],points[1::3],points[2::3]))
    assert nearest < .058,(model_id,nearest)
    tex=ROOT/TEXTURES/("Weapon_"+key)
    for map_ in ("Albedo","MetallicRoughness","Normal","Emission"):
        assert png_size(tex/(map_+".png"))==(2048,2048),(model_id,map_)
    if key in GLOW:
        assert (tex/"Emission.png").stat().st_size>12000,key
    return triangle_count, len(points)//3, mins, maxs, file_size


def main():
    names=[("Weapon_"+key,key) for key in BUILD]
    names.extend(("Weapon_"+key+"_Sheath",key) for key in katanas.SHEATHS)
    print("FBX | Triangles | Vertices | FBX min xyz (m) | FBX max xyz (m) | KiB | 2K PNG")
    for model_id,key in names:
        tri,verts,mins,maxs,file_size=inspect(model_id,key)
        coords=lambda row:",".join(f"{v:.3f}" for v in row)
        print(f"{model_id} | {tri} | {verts} | {coords(mins)} | {coords(maxs)} | {file_size/1024:.0f} | 4")
    print(f"Verified {len(names)} FBX / {len(BUILD)} weapon atlases / {len(BUILD)*4} PNG at 2048×2048")


if __name__=="__main__":
    main()
