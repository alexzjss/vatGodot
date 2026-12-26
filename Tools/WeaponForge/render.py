import argparse
from pathlib import Path
import sys

import bpy
from mathutils import Vector


def area(scene, label, position, target, power, size, color):
    data=bpy.data.lights.new(label,"AREA")
    data.energy=power
    data.shape="DISK"
    data.size=size
    data.color=color
    obj=bpy.data.objects.new(label,data)
    scene.collection.objects.link(obj)
    obj.location=position
    obj.rotation_euler=(target-obj.location).to_track_quat("-Z","Y").to_euler()
    return obj


def equip(scene, cpu):
    scene.render.engine="CYCLES"
    scene.cycles.samples=24
    scene.cycles.use_denoising=True
    if not cpu:
        cycles=bpy.context.preferences.addons["cycles"].preferences
        cycles.compute_device_type="CUDA"
        cycles.get_devices()
        for device in cycles.devices:
            device.use=device.type=="CUDA"
        scene.cycles.device="GPU"
    scene.world=bpy.data.worlds.new("Studio | cool ambient")
    scene.world.use_nodes=True
    scene.world.node_tree.nodes["Background"].inputs["Color"].default_value=(.40,.48,.66,1)
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value=.23
    scene.view_settings.view_transform="AgX"
    scene.render.film_transparent=True
    scene.render.image_settings.file_format="PNG"
    scene.render.image_settings.color_mode="RGBA"
    scene.render.resolution_percentage=100
    camera=bpy.data.cameras.new("Showcase orthographic")
    camera.type="ORTHO"
    eye=bpy.data.objects.new("Showcase orthographic",camera)
    scene.collection.objects.link(eye)
    scene.camera=eye
    target=Vector((0,0,.12))
    area(scene,"Warm broad key",(2.4,1.6,2.8),target,380,2.8,(1,.80,.60))
    area(scene,"Cool soft fill",(1.6,-2.4,.7),target,320,2.5,(.61,.79,1))
    area(scene,"Pale grazing rim",(-1.8,.45,1.72),target,420,1.8,(.93,.96,1))
    area(scene,"Frontal strip",(3,.35,-.93),target,154,2.0,(1,.94,.89))
    return eye


def frame(obj, eye, detail):
    points=[obj.matrix_world @ v.co for v in obj.data.vertices]
    zmin=min(point.z for point in points)
    zmax=max(point.z for point in points)
    mid=(zmin+zmax)*.5
    ylo=min(point.y for point in points)
    yhi=max(point.y for point in points)
    ymid=(ylo+yhi)*.5
    if detail:
        special={
            "Weapon_LancaRa":(.91,.76),
            "Weapon_LancaSerpente":(.99,.64),
            "Weapon_BengalaSnape":(.035,.38),
            "Weapon_PerfuradoraMontanhas":(.26,.78),
            "Weapon_LancaGeada":(.72,.77),
            "Weapon_MachadinhaCombate":(.34,.55),
            "Weapon_MachadoChifre":(.45,.52),
            "Weapon_Marreta":(.50,.64),
        }
        mid,breadth=special.get(obj.name,(.082,.67))
        ymid*=.7
    else:
        breadth=(zmax-zmin)*1.12
    pivot=Vector((0,ymid,mid))
    eye.location=pivot+Vector((3.65,-1.06,.53 if detail else .23))
    eye.rotation_euler=(pivot-eye.location).to_track_quat("-Z","Y").to_euler()
    if not detail:
        eye.rotation_euler.rotate_axis("Z",.19)
    eye.data.ortho_scale=breadth


def render(eye,obj,path,detail):
    frame(obj,eye,detail)
    scene=bpy.context.scene
    scene.render.resolution_x=1280 if detail else 1080
    scene.render.resolution_y=920 if detail else 1440
    scene.render.filepath=str(path)
    bpy.ops.render.render(write_still=True)


def main():
    cli=argparse.ArgumentParser()
    cli.add_argument("scenes",type=Path)
    cli.add_argument("output",type=Path)
    cli.add_argument("--only",nargs="+")
    cli.add_argument("--cpu",action="store_true")
    args=cli.parse_args(sys.argv[sys.argv.index("--")+1:])
    args.output.mkdir(parents=True,exist_ok=True)
    scenes=sorted(args.scenes.glob("Weapon_*.blend"))
    for f in scenes:
        if args.only and f.stem.removeprefix("Weapon_") not in args.only:
            continue
        bpy.ops.wm.open_mainfile(filepath=str(f))
        scene=bpy.context.scene
        weapon=bpy.data.objects[f.stem]
        eye=equip(scene,args.cpu)
        render(eye,weapon,args.output/(f.stem+".png"),False)
        if not f.stem.endswith("_Sheath"):
            render(eye,weapon,args.output/(f.stem+"_Detail.png"),True)


if __name__=="__main__":
    main()
