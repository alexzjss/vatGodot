"""Static checks for the anime URP assets; Unity still owns shader compilation."""

from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory

import yaml


PROJECT = Path(__file__).resolve().parents[1] / "Assets/_Project"


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def checked_shader(path):
    shader = re.sub(r"//[^\n]*|/\*[\s\S]*?\*/", "", path.read_text())
    balanced = []
    for token in re.findall(r'"[^"]*"|[\[\]{}()]', shader):
        if token in "([{":
            balanced.append(token)
        elif token in ")]}":
            require(balanced and balanced.pop() == {"}": "{", ")": "(", "]": "["}[token],
                    f"ShaderLab/HLSL: unexpected delimiter {token}.")
    require(not balanced, "ShaderLab/HLSL: unclosed delimiter.")
    return shader


def shader_contract():
    shader = checked_shader(PROJECT / "Shaders/VAT_AnimeCelLit.shader")
    passes = dict(re.findall(r'Name "(\w+)"\s+Tags \{ "LightMode" = "(\w+)" \}', shader))
    require(passes == {"ForwardLit": "UniversalForwardOnly", "InkOutline": "SRPDefaultUnlit",
                       "ShadowCaster": "ShadowCaster", "DepthOnly": "DepthOnly", "DepthNormals": "DepthNormalsOnly"},
            "ShaderLab: URP pass contract changed.")
    programs = re.findall(r"\bHLSLPROGRAM\b([\s\S]*?)\bENDHLSL\b", shader)
    include = re.findall(r"\bHLSLINCLUDE\b([\s\S]*?)\bENDHLSL\b", shader)
    require(len(programs) == len(passes) and len(include) == 1, "ShaderLab: invalid HLSL blocks.")
    for program in programs:
        for stage in ("vertex", "fragment"):
            entry = re.search(rf"#pragma {stage} (\w+)", program)
            require(entry and re.search(rf"\s{entry[1]}\s*\(", program + include[0]),
                    f"HLSL: missing {stage} entry point.")
    buffers = re.findall(r"CBUFFER_START\(UnityPerMaterial\)([\s\S]*?)CBUFFER_END", shader)
    require(len(buffers) == 1 and buffers[0] in include[0], "HLSL: expected one shared UnityPerMaterial CBUFFER.")
    properties = {name for name, kind in re.findall(r'^\s*(?:\[[^\]]+\]\s*)*(_\w+)\(".*?",\s*(\w+)',
                                                    shader, re.M) if kind != "2D"}
    fields = re.findall(r"\b_\w+\b", buffers[0])
    require(properties and len(fields) == len(set(fields)) and set(fields) == properties | {"_BaseMap_ST"},
            "HLSL: material properties do not match the shared CBUFFER.")
    print("ShaderLab/HLSL: delimiters, five URP passes, entry points, and shared UnityPerMaterial layout OK.")


def sky_contract():
    path = PROJECT / "Shaders/VAT_AnimeSky.shader"
    shader = checked_shader(path)
    require(all(tag in shader for tag in ('Shader "VAT/AnimeSky"', '"Queue" = "Background"',
            '"RenderPipeline" = "UniversalPipeline"', '"PreviewType" = "Skybox"', "ZWrite Off")),
            "Sky shader: invalid URP skybox contract.")
    programs = re.findall(r"\bHLSLPROGRAM\b([\s\S]*?)\bENDHLSL\b", shader)
    require(len(programs) == 1, "Sky shader: expected one HLSL program.")
    for stage in ("vertex", "fragment"):
        entry = re.search(rf"#pragma {stage} (\w+)", programs[0])
        require(entry and re.search(rf"\s{entry[1]}\s*\(", programs[0]), f"Sky shader: missing {stage} entry point.")
    buffer = re.search(r"CBUFFER_START\(UnityPerMaterial\)([\s\S]*?)CBUFFER_END", programs[0])
    require(buffer and set(re.findall(r"\b_\w+\b", buffer[1])) == {"_Zenith", "_MidSky", "_Horizon", "_SunDirection"},
            "Sky shader: unexpected material fields.")
    meta = yaml.safe_load(path.with_suffix(".shader.meta").read_text())
    require(re.fullmatch(r"[a-f0-9]{32}", meta.get("guid", "")) and "ShaderImporter" in meta,
            "Sky shader: invalid .meta file.")
    print("ShaderLab/HLSL: procedural URP skybox, entry points, material layout and .meta OK.")


def csharp_syntax():
    files = [PROJECT / "Editor" / name for name in
             ("ImportedWebModelMaterials.cs", "MikhailMotionBuilder.cs", "VatProjectBootstrap.cs",
              "VatTrainingSandboxBuilder.cs")]
    with TemporaryDirectory(prefix="vat-anime-validator-") as folder:
        folder = Path(folder)
        project = folder / "Syntax.csproj"
        project.write_text("""<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup><TargetFramework>net8.0</TargetFramework><OutputType>Exe</OutputType></PropertyGroup>
  <ItemGroup>
    <Reference Include="Microsoft.CodeAnalysis" HintPath="$(MSBuildSDKsPath)/../Roslyn/bincore/Microsoft.CodeAnalysis.dll" />
    <Reference Include="Microsoft.CodeAnalysis.CSharp" HintPath="$(MSBuildSDKsPath)/../Roslyn/bincore/Microsoft.CodeAnalysis.CSharp.dll" />
  </ItemGroup>
</Project>
""")
        (folder / "Program.cs").write_text("""using System;
using System.IO;
using System.Linq;
using Microsoft.CodeAnalysis;
using Microsoft.CodeAnalysis.CSharp;

foreach (var path in args)
{
    var tree = CSharpSyntaxTree.ParseText(File.ReadAllText(path), new CSharpParseOptions(LanguageVersion.CSharp9), path);
    var errors = tree.GetDiagnostics().Where(item => item.Severity == DiagnosticSeverity.Error).ToArray();
    foreach (var error in errors) Console.Error.WriteLine(error);
    if (errors.Length > 0) Environment.ExitCode = 1;
    else Console.WriteLine($"C# Roslyn syntax: {Path.GetFileName(path)} OK.");
}
""")
        subprocess.run(["dotnet", "run", "--project", str(project), "--", *map(str, files)], check=True)


def volume_contract():
    profile = PROJECT / "Settings/VAT_AnimeVolumeProfile.asset"
    text = profile.read_text()
    headers = re.findall(r"^--- !u!114 &(\d+)$", text, re.M)
    text = re.sub(r"^%.*\n", "", text, flags=re.M)
    documents = list(yaml.safe_load_all(re.sub(r"^--- !u!114 &\d+$", "---", text, flags=re.M)))
    require(len(documents) == len(set(headers)) == 6, "Volume: invalid or duplicate asset IDs.")
    objects = {int(key): value["MonoBehaviour"] for key, value in zip(headers, documents)}
    root = objects[11400000]
    require(root["m_Script"]["guid"] == "d7fd9488000d3734a9e00ee676215985", "Volume: not a VolumeProfile asset.")
    overrides = {objects[item["fileID"]]["m_Name"]: objects[item["fileID"]] for item in root["components"]}
    expected = {"Tonemapping": "97c23e3b12dc18c42a140437e53d3951", "Bloom": "0b2db86121404754db890f4c8dfe81b2",
                "Color Adjustments": "66f335fb1ffd8684294ad653bf1c7564",
                "Split Toning": "70afe9e12c7a7ed47911bb608a23a8ff", "Vignette": "899c54efeace73346a0a16faa3afe726"}
    require(set(overrides) == set(expected) and all(overrides[name]["m_Script"]["guid"] == guid
            and overrides[name]["active"] == 1 for name, guid in expected.items()), "Volume: invalid URP overrides.")
    require(overrides["Tonemapping"]["mode"] == {"m_OverrideState": 1, "m_Value": 2}, "Volume: expected ACES.")
    threshold = overrides["Bloom"]["threshold"]
    require(threshold["m_OverrideState"] == 1 and threshold["m_Value"] > 1, "Volume: expected selective Bloom.")
    shadows, highlights = (overrides["Split Toning"][name] for name in ("shadows", "highlights"))
    require(shadows["m_OverrideState"] == highlights["m_OverrideState"] == 1
            and shadows["m_Value"]["b"] > shadows["m_Value"]["r"]
            and highlights["m_Value"]["r"] > highlights["m_Value"]["b"],
            "Volume: expected cool shadows and warm highlights.")
    vignette = overrides["Vignette"]["intensity"]
    require(vignette["m_OverrideState"] == 1 and 0 < vignette["m_Value"] < 0.3, "Volume: expected subtle Vignette.")
    meta = yaml.safe_load(profile.with_suffix(".asset.meta").read_text())
    require(meta["NativeFormatImporter"]["mainObjectFileID"] == 11400000, "Volume: mismatched .meta asset ID.")
    print("URP Volume YAML: ACES, selective Bloom, Color Adjustments, Split Toning, Vignette and .meta OK.")


if __name__ == "__main__":
    shader_contract()
    sky_contract()
    volume_contract()
    csharp_syntax()
