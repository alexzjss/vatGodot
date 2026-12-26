from pathlib import Path
from uuid import NAMESPACE_URL, uuid5


URP_LIT = "933532a4fcc9baf4fa0491de14d08ed7"


def guid(path):
    rel_path=str(path).replace("\\","/")
    return uuid5(NAMESPACE_URL, "vatGodot/campaign-weapons/"+rel_path).hex


def write_meta(path, importer):
    header=f"fileFormatVersion: 2\nguid: {guid(path)}\n"
    Path(str(path)+".meta").write_text(header + importer)


def folder_meta(path):
    write_meta(path,"folderAsset: yes\nDefaultImporter:\n  externalObjects: {}\n  userData:\n  assetBundleName:\n  assetBundleVariant:\n")


def texture_meta(folder, id_):
    normal=id_=="Normal"
    srgb=id_ in {"Albedo","Emission"}
    path=folder/(id_+".png")
    write_meta(path,f"""TextureImporter:
  serializedVersion: 13
  mipmaps:
    enableMipMap: 1
    sRGBTexture: {int(srgb)}
  isReadable: 0
  maxTextureSize: 2048
  textureSettings:
    serializedVersion: 2
    filterMode: 1
    aniso: 8
    wrapU: 1
    wrapV: 1
    wrapW: 1
  nPOTScale: 0
  textureType: {1 if normal else 0}
  textureShape: 1
  alphaSource: {1 if id_=="MetallicRoughness" else 0}
  alphaIsTransparency: 0
""")


def material(folder, name, glow):
    for texture in ("Albedo","MetallicRoughness","Normal","Emission"):
        texture_meta(folder,texture)
    path=folder/(name+".mat")
    props={"_BaseMap":"Albedo","_MetallicGlossMap":"MetallicRoughness","_BumpMap":"Normal",
           "_EmissionMap":"Emission"}
    tex="".join(f"""    - {prop}:
        m_Texture: {{fileID: 2800000, guid: {guid(folder/(file+".png"))}, type: 3}}
        m_Scale: {{x: 1, y: 1}}
        m_Offset: {{x: 0, y: 0}}
""" for prop,file in props.items())
    strength=1.85 if glow else 0
    keywords="  - _METALLICSPECGLOSSMAP\n  - _NORMALMAP\n"
    if glow:
        keywords="  - _EMISSION\n"+keywords
    path.write_text(f"""%YAML 1.1
%TAG !u! tag:unity3d.com,2011:
--- !u!21 &2100000
Material:
  serializedVersion: 8
  m_ObjectHideFlags: 0
  m_CorrespondingSourceObject: {{fileID: 0}}
  m_PrefabInstance: {{fileID: 0}}
  m_PrefabAsset: {{fileID: 0}}
  m_Name: {name}
  m_Shader: {{fileID: 4800000, guid: {URP_LIT}, type: 3}}
  m_Parent: {{fileID: 0}}
  m_ModifiedSerializedProperties: 0
  m_ValidKeywords:
{keywords}  m_InvalidKeywords: []
  m_LightmapFlags: {2 if glow else 4}
  m_EnableInstancingVariants: 1
  m_DoubleSidedGI: 0
  m_CustomRenderQueue: -1
  stringTagMap: {{}}
  disabledShaderPasses: []
  m_LockedProperties:
  m_SavedProperties:
    serializedVersion: 3
    m_TexEnvs:
{tex}    m_Ints: []
    m_Floats:
    - _BumpScale: 1
    - _Cull: 2
    - _Metallic: 1
    - _Smoothness: 1
    - _SmoothnessTextureChannel: 0
    - _Surface: 0
    - _ZWrite: 1
    m_Colors:
    - _BaseColor: {{r: 1, g: 1, b: 1, a: 1}}
    - _Color: {{r: 1, g: 1, b: 1, a: 1}}
    - _EmissionColor: {{r: {strength}, g: {strength}, b: {strength}, a: 1}}
  m_BuildTextureStacks: []
""")
    write_meta(path,"NativeFormatImporter:\n  externalObjects: {}\n  mainObjectFileID: 2100000\n")
    return path


def model(path, mat_name, mat_path):
    write_meta(path,f"""ModelImporter:
  serializedVersion: 22200
  internalIDToNameTable: []
  externalObjects:
  - first:
      type: UnityEngine:Material
      assembly: UnityEngine.CoreModule
      name: {mat_name}
    second: {{fileID: 2100000, guid: {guid(mat_path)}, type: 2}}
  materials:
    materialImportMode: 2
  meshes:
    globalScale: 1
    useFileScale: 1
    bakeAxisConversion: 1
    preserveHierarchy: 1
    weldVertices: 1
  tangentSpace:
    normalImportMode: 0
    tangentImportMode: 3
  importAnimation: 0
  animationType: 0
  avatarSetup: 0
""")
