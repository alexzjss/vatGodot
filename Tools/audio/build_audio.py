#!/usr/bin/env python3
"""Gera Assets/_Project/Audio e o catálogo a partir das gravações CC0 do vatBattles e da trilha composta aqui.

Precisa de ffmpeg, FluidSynth, um SoundFont General MIDI, numpy e scipy.
"""
import argparse
import hashlib
import json
import shutil
import subprocess
import tempfile
from pathlib import Path

import compose_bgm

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "Assets" / "_Project"
AUDIO = PROJECT / "Audio"
CATALOG = PROJECT / "Data" / "Audio" / "audio_catalog.json"
CONVERT = ROOT / "Tools" / "audio" / "convert_audio.sh"

CATEGORIES = {
    "Combat": "swish whoosh blade clash clang guard punch cut knock thud flesh unsheathe",
    "Abilities": "boom blast spark thunder fire water magic volt gust hiss bubble flame swell roar growl",
    "Foley": "step cloth breath heart",
    "World": "rock glass wood bell gong",
    "UI": "page tap chime",
    "Ambient": "wind crackle",
}


def cue(cue_id, groups, priority, volume=.8, pitch=(.96, 1.04), voices=4, cooldown=.04, bus="sfx",
        loop=False, spatial=True, jitter=.08, duckable=True):
    return dict(id=cue_id, groups=groups.split(), bus=bus, priority=priority, volume=volume,
                volumeJitter=jitter, pitchMin=pitch[0], pitchMax=pitch[1], maxVoices=voices,
                cooldown=cooldown, loop=loop, spatial=spatial, duckable=duckable)


def ui(cue_id, groups, volume=.6, pitch=(1, 1)):
    return cue(cue_id, groups, 90, volume, pitch, 2, .05, "ui", spatial=False, jitter=0, duckable=False)


CUES = [
    cue("combat.swing.light", "swish", 45, .55, (.95, 1.12), 3),
    cue("combat.swing.heavy", "whoosh", 50, .75, (.86, 1.0), 3),
    cue("combat.swing.blade", "blade", 48, .6, (.95, 1.08), 3),
    cue("combat.draw", "unsheathe", 40, .7, voices=2, cooldown=.3),
    cue("combat.hit.blade", "cut flesh", 70, .85, (.92, 1.08), 5),
    cue("combat.hit.blunt", "punch knock", 70, .85, (.92, 1.08), 5),
    cue("combat.hit.heavy", "thud", 75, .95, (.88, 1.0), 3),
    cue("combat.guard.block", "guard", 72, .85, voices=3),
    cue("combat.guard.parry", "clash", 95, 1.0, (1.0, 1.08), 2, duckable=False),
    cue("combat.guard.break", "clang", 85, 1.0, (.85, .95), 2),
    cue("combat.knockdown", "thud", 80, 1.0, (.75, .85), 2, .1),
    cue("combat.dash", "gust", 40, .5, (1.05, 1.2), 2, .1),
    cue("combat.flask", "bubble", 60, .7, voices=1, cooldown=.5),
    cue("combat.rise", "swell", 88, .8, voices=1, cooldown=1),
    cue("combat.death", "breath", 82, .9, (.8, .9), 2, .2),
    cue("skill.generic", "magic", 65, .8, voices=3, cooldown=.1),
    cue("skill.lightning", "volt spark", 66, .8, voices=3, cooldown=.08),
    cue("skill.fire", "fire flame", 66, .8, voices=3, cooldown=.08),
    cue("skill.water", "water", 66, .8, voices=3, cooldown=.08),
    cue("skill.wind", "gust", 66, .8, voices=3, cooldown=.08),
    cue("skill.venom", "hiss", 66, .7, voices=2, cooldown=.08),
    cue("ultimate.cast", "swell", 98, 1.0, (.9, 1.0), 1, 1, duckable=False, spatial=False),
    cue("ultimate.impact", "thunder boom blast", 99, 1.0, (.92, 1.02), 2, .2, duckable=False, spatial=False),
    cue("boss.roar", "roar", 92, 1.0, (.9, 1.0), 1, 2),
    cue("boss.growl", "growl", 55, .7, voices=1, cooldown=2),
    cue("foley.step", "step", 15, .35, (.9, 1.1), 4, .12, jitter=.2),
    cue("foley.step.water", "water", 15, .25, (1.2, 1.5), 3, .2),
    cue("foley.cloth", "cloth", 10, .3, (.95, 1.1), 2, .2),
    cue("foley.heartbeat", "heart", 86, .7, (1, 1), 1, .8, spatial=False, jitter=0),
    cue("world.rock", "rock", 50, .9), cue("world.glass", "glass", 45), cue("world.wood", "wood", 45),
    cue("world.bell", "bell", 60, .8, (1, 1), 2, .5), cue("world.gong", "gong", 62, .9, (1, 1), 1, 1),
    ui("ui.confirm", "chime"), ui("ui.select", "tap", .5, (.98, 1.02)), ui("ui.back", "tap", .5, (.8, .84)),
    ui("ui.page", "page", .55), ui("ui.swap", "chime", .45, (1.25, 1.3)),
    cue("ambient.wind", "wind", 100, .25, (1, 1), 1, 0, "ambient", True, False, 0),
    cue("ambient.fire", "crackle", 30, .5, (1, 1), 3, 0, "ambient", True, True, 0),
]


def meta(path, body):
    guid = hashlib.md5(("vat:" + path.relative_to(ROOT).as_posix()).encode()).hexdigest()
    target = path.parent / (path.name + ".meta")
    if not target.exists():
        target.write_text(f"fileFormatVersion: 2\nguid: {guid}\n{body}")


def write_metas():
    """Cria os .meta que faltam nas pastas de áudio, para o Git manter GUIDs estáveis."""
    default = "  externalObjects: {}\n"
    paths = [PROJECT / "Data" / "Audio", PROJECT / "Core" / "Audio", PROJECT / "Runtime" / "Audio",
             PROJECT / "Editor" / "VatAudioBootstrap.cs", CATALOG]
    for folder in (AUDIO, PROJECT / "Data" / "Audio", PROJECT / "Core" / "Audio", PROJECT / "Runtime" / "Audio"):
        paths += sorted(folder.rglob("*"))
    for path in paths:
        if not path.exists() or path.suffix in (".meta", "") and path.is_file():
            continue
        if path.is_dir():
            meta(path, "folderAsset: yes\nDefaultImporter:\n" + default)
        elif path.suffix == ".cs":
            meta(path, "MonoImporter:\n" + default + "  serializedVersion: 2\n  defaultReferences: []\n"
                       "  executionOrder: 0\n  icon: {instanceID: 0}\n")
        elif path.suffix == ".json":
            meta(path, "TextScriptImporter:\n" + default)
        elif path.suffix in (".wav", ".ogg"):
            meta(path, "AudioImporter:\n" + default + "  serializedVersion: 7\n")


def convert(kind, source, target):
    subprocess.run(["bash", str(CONVERT), kind, str(source), str(target)], check=True, stdout=subprocess.DEVNULL)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=ROOT.parent / "vatBattles" / "sounds")
    parser.add_argument("--soundfont", type=Path, default=Path("/usr/share/sounds/sf2/FluidR3_GM.sf2"))
    args = parser.parse_args()
    if not args.soundfont.is_file():
        parser.error(f"SoundFont não encontrado: {args.soundfont}")

    group_folder = {group: folder for folder, groups in CATEGORIES.items() for group in groups.split()}
    sources = sorted(args.source.glob("*.mp3"), key=lambda p: (p.stem.rsplit("_", 1)[0], int(p.stem.rsplit("_", 1)[1])))
    unknown = {p.stem.rsplit("_", 1)[0] for p in sources} - set(group_folder)
    if not sources or unknown:
        parser.error(f"gravações ausentes ou grupos sem categoria: {sorted(unknown)}")

    required = {group for entry in CUES for group in entry["groups"]}
    groups = {p.stem.rsplit("_", 1)[0] for p in sources}
    if required != groups:
        parser.error(f"grupos sem gravação: {sorted(required - groups)}; sem nenhum cue: {sorted(groups - required)}")

    takes = {}
    with tempfile.TemporaryDirectory() as temporary:
        work = Path(temporary)
        for source in sources:
            group = source.stem.rsplit("_", 1)[0]
            staged = work / "sfx" / group_folder[group] / source.name
            staged.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source, staged)
            takes.setdefault(group, []).append(f"SFX/{group_folder[group]}/{source.stem}.wav")
        convert("sfx", work / "sfx", AUDIO / "SFX")
        compose_bgm.compose(args.soundfont, work, work / "bgm")
        convert("bgm", work / "bgm", AUDIO / "BGM")

    cues = []
    for entry in CUES:
        entry = dict(entry)
        entry["files"] = [name for group in entry.pop("groups") for name in takes[group]]
        cues.append(entry)
    catalog = {
        "schemaVersion": 1,
        "sampleRate": compose_bgm.RATE,
        "music": {
            "bpm": compose_bgm.BPM, "beatsPerBar": compose_bgm.BEATS, "bars": compose_bgm.BARS,
            "loopSamples": compose_bgm.LOOP_SAMPLES,
            "layers": [{"id": name, "file": f"BGM/{name}.ogg"} for name in compose_bgm.LAYERS],
            "stingers": [{"id": name, "file": f"BGM/{name}.ogg"} for name in ("victory", "defeat")],
        },
        "cues": cues,
    }
    expected = {name for files in takes.values() for name in files}
    for stale in (AUDIO / "SFX").rglob("*.wav"):
        if stale.relative_to(AUDIO).as_posix() not in expected:
            stale.unlink()
            Path(f"{stale}.meta").unlink(missing_ok=True)

    CATALOG.parent.mkdir(parents=True, exist_ok=True)
    CATALOG.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n")
    (AUDIO / "CREDITS.md").write_text(
        "# Áudio\n\n## Efeitos\n\n" + (args.source / "CREDITS.md").read_text().split("\n", 2)[2].replace(
            "`tools/sounds.mjs`", "`tools/sounds.mjs` (vatBattles)") +
        "\n## Trilha\n\nComposição original em `Tools/audio/compose_bgm.py`, renderizada com FluidSynth e o SoundFont "
        "FluidR3 GM (Frank Wen, licença MIT).\n")
    write_metas()
    print(f"{len(sources)} efeitos, {len(cues)} cues, {len(compose_bgm.LAYERS)} camadas, 2 vinhetas")


if __name__ == "__main__":
    main()
