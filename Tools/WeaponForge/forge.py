import argparse
from concurrent.futures import ThreadPoolExecutor
from math import pi
import os
from pathlib import Path
import subprocess
import sys

import bmesh
import bpy
from mathutils import Matrix

sys.path.insert(0, str(Path(__file__).resolve().parent))
import arms
import katanas
import polearms
import unity_assets


ROOT=Path(__file__).resolve().parents[2]
MODELS=Path("Assets/_Project/Art/Models/Weapons")
TEXTURES=Path("Assets/_Project/Art/Textures/Weapons")
PAINT=Path(__file__).with_name("paint.py")
PALETTES={**{id_:k[-1] for id_,k in katanas.KATANAS.items()},**polearms.PALETTES,**arms.PALETTES}
GLOW=katanas.EMISSIVE|polearms.EMISSIVE|arms.EMISSIVE
BUILD={**{id_:(lambda k=id_:katanas.katana(k)) for id_ in katanas.KATANAS},
       **polearms.MODELS,**arms.MODELS}


def export_material(key, folder):
    name="VAT_Weapon_"+key
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    nt=mat.node_tree
    bsdf=nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value=.4
    bsdf.inputs["Emission Strength"].default_value=1.85 if key in GLOW else 0
    nodes={}
    for index,file in enumerate(("Albedo","MetallicRoughness","Normal","Emission")):
        px=nt.nodes.new("ShaderNodeTexImage")
        px.image=bpy.data.images.load(str((folder/(file+".png")).resolve()),check_existing=True)
        px.label=file
        px.location=(-630,240-250*index)
        if file in {"Normal","MetallicRoughness"}:
            px.image.colorspace_settings.name="Non-Color"
        nodes[file]=px
    nt.links.new(nodes["Albedo"].outputs["Color"],bsdf.inputs["Base Color"])
    data=nt.nodes.new("ShaderNodeSeparateColor")
    data.location=(-350,-30)
    nt.links.new(nodes["MetallicRoughness"].outputs["Color"],data.inputs["Color"])
    nt.links.new(data.outputs["Red"],bsdf.inputs["Metallic"])
    nt.links.new(data.outputs["Green"],bsdf.inputs["Roughness"])
    normal=nt.nodes.new("ShaderNodeNormalMap")
    normal.location=(-340,-300)
    nt.links.new(nodes["Normal"].outputs["Color"],normal.inputs["Color"])
    nt.links.new(normal.outputs["Normal"],bsdf.inputs["Normal"])
    nt.links.new(nodes["Emission"].outputs["Color"],bsdf.inputs["Emission Color"])
    return mat


def paint_key(key, python):
    folder=TEXTURES/("Weapon_"+key)
    args=[python,str(PAINT),str(folder),key,str(int(key in GLOW))]
    args.extend(f"{slot}={color}" for slot,color in PALETTES[key].items())
    subprocess.run(args,check=True)
    return folder


def build_export(id_, key, build, folder, mat_path, scene_dir):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for data in (bpy.data.meshes,bpy.data.materials,bpy.data.images):
        for item in list(data):
            if item.users==0:
                data.remove(item)
    build()
    mat=export_material(key,folder)
    parts=list(bpy.context.scene.objects)
    for obj in parts:
        obj.data.materials.append(mat)
        bm=bmesh.new()
        bm.from_mesh(obj.data)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4])
        bm.to_mesh(obj.data)
        bm.free()
        obj.select_set(True)
    bpy.context.view_layer.objects.active=parts[0]
    bpy.ops.object.join()
    obj=bpy.context.object
    obj.name=id_
    obj.data.name=id_+"_Mesh"
    obj["SocketAnchor"]="Saya opening" if id_.endswith("_Sheath") else "Hand grip"
    obj["Pivot"]=[0.0,0.0,0.0]
    if key=="BengalaSnape":
        anatomical=Matrix.Translation((0,0,.140)) @ Matrix.Rotation(pi,4,"X")
        obj.data.transform(anatomical)
    mesh=obj.data
    mesh.calc_loop_triangles()
    triangles=len(mesh.loop_triangles)
    if scene_dir:
        scene_dir.mkdir(parents=True,exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=str(scene_dir/(id_+".blend")),relative_remap=False)
    # Blender's Y forward and Z up become FBX -Z forward and +Y up.
    # Map the authored cutting plane so raw FBX has +Y edge and +Z tip.
    mesh.transform(Matrix.Rotation(pi/2,4,"X"))
    path=MODELS/(id_+".fbx")
    bpy.ops.export_scene.fbx(filepath=str(path),use_selection=True,object_types={"MESH"},
        axis_forward="-Z",axis_up="Y",bake_space_transform=True,bake_anim=False,
        apply_unit_scale=True,add_leaf_bones=False,use_custom_props=True,path_mode="RELATIVE")
    unity_assets.model(path,mat.name,mat_path)
    print(f"{id_}: {len(mesh.vertices)} vertices / {triangles} triangles",flush=True)


def chosen(names):
    if not names:
        return list(BUILD)
    for n in names:
        if n not in BUILD:
            raise ValueError(f"Unknown weapon {n}; available: {', '.join(BUILD)}")
    return list(dict.fromkeys(names))


def main():
    cli=argparse.ArgumentParser()
    cli.add_argument("--only",nargs="+")
    cli.add_argument("--python",default="python3")
    cli.add_argument("--scene-dir",type=Path)
    cli.add_argument("--skip-paint",action="store_true")
    args=cli.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    scene_dir=args.scene_dir.resolve() if args.scene_dir else None
    os.chdir(ROOT)
    for path in (MODELS,TEXTURES):
        path.mkdir(parents=True,exist_ok=True)
        unity_assets.folder_meta(path)
    keys=chosen(args.only)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    with ThreadPoolExecutor(max_workers=4) as pool:
        pending={}
        if not args.skip_paint:
            pending={key:pool.submit(paint_key,key,args.python) for key in keys}
        for key in keys:
            id_="Weapon_"+key
            folder=pending[key].result() if key in pending else TEXTURES/id_
            unity_assets.folder_meta(folder)
            mat_path=unity_assets.material(folder,"VAT_Weapon_"+key,key in GLOW)
            build_export(id_,key,BUILD[key],folder,mat_path,scene_dir)
            if key in katanas.SHEATHS:
                build_export(id_+"_Sheath",key,lambda:katanas.sheath(key),folder,mat_path,scene_dir)


if __name__=="__main__":
    main()
