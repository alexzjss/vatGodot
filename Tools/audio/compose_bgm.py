#!/usr/bin/env python3
"""Compõe a trilha original em camadas e a renderiza com FluidSynth.

As quatro camadas têm o mesmo andamento, harmonia e número de amostras: o jogo as toca juntas e só muda os volumes.
A cauda de cada uma volta para o começo, então o loop não tem emenda.
"""
import random
import struct
import subprocess
import warnings
from pathlib import Path

import numpy as np
from scipy.io import wavfile

RATE = 48000
BPM = 96
BEATS = 4
BARS = 32
TPB = 480
LOOP_SAMPLES = RATE * 60 * BEATS * BARS // BPM
LAYERS = ("exploration", "tension", "combat", "boss")

DM, BB, F, C, GM, A, AM = "Dm", "Bb", "F", "C", "Gm", "A", "Am"
CHORDS = {DM: (50, 53, 57), BB: (46, 50, 53), F: (53, 57, 60), C: (48, 52, 55),
          GM: (43, 46, 50), A: (45, 49, 52), AM: (45, 48, 52)}
PROGRESSION = ([DM, BB, F, C, DM, GM, BB, A] + [DM, BB, F, C, GM, DM, BB, C] +
               [GM, C, F, BB, GM, DM, A, A] + [DM, BB, F, C, DM, GM, A, DM])

# (tempo em que entra, duração, nota) dentro de cada frase de oito compassos
THEME_A = [(0, 1.5, 74), (1.5, .5, 76), (2, 2, 77), (4, 1, 74), (5, 1, 70), (6, 2, 72),
           (8, 1.5, 72), (9.5, .5, 74), (10, 2, 69), (12, 3, 67),
           (16, 1.5, 74), (17.5, .5, 77), (18, 2, 81), (20, 1.5, 79), (21.5, .5, 77), (22, 2, 74),
           (24, 1, 77), (25, 1, 74), (26, 2, 70), (28, 3.5, 73)]
THEME_B = [(0, 2, 70), (2, 2, 74), (4, 3, 72), (7, 1, 74), (8, 2, 77), (10, 2, 72), (12, 3, 74),
           (16, 2, 79), (18, 2, 77), (20, 3, 74), (23, 1, 76), (24, 4, 76), (28, 2, 73), (30, 2, 69)]
HORN = [(0, 3, 62), (3, 1, 64), (4, 4, 65), (8, 3, 65), (11, 1, 64), (12, 4, 60),
        (16, 3, 62), (19, 1, 65), (20, 4, 67), (24, 2, 65), (26, 2, 62), (28, 4, 61)]


class Part:
    def __init__(self, channel, program, volume=100, pan=64, reverb=60):
        self.channel = channel
        self.events = [(0, bytes([0xC0 | channel, program])),
                       (0, bytes([0xB0 | channel, 7, volume])),
                       (0, bytes([0xB0 | channel, 10, pan])),
                       (0, bytes([0xB0 | channel, 91, reverb]))]
        self.rng = random.Random(channel * 101 + program)

    def note(self, beat, length, key, velocity, human=True):
        start = int(round(beat * TPB)) + (self.rng.randint(0, 6) if human else 0)
        end = int(round((beat + length) * TPB)) - 4
        velocity = max(1, min(127, velocity + (self.rng.randint(-5, 5) if human else 0)))
        self.events.append((start, bytes([0x90 | self.channel, key, velocity])))
        self.events.append((max(end, start + 1), bytes([0x80 | self.channel, key, 0])))


def varlen(value):
    out = [value & 0x7F]
    while value > 0x7F:
        value >>= 7
        out.insert(0, 0x80 | (value & 0x7F))
    return bytes(out)


def write_midi(path, parts, end_beat):
    events = [(0, b"\xff\x51\x03" + (60_000_000 // BPM).to_bytes(3, "big"))]
    for part in parts:
        events += part.events
    events.append((int(end_beat * TPB), b"\xff\x2f\x00"))
    # note off antes de note on no mesmo instante
    events.sort(key=lambda e: (e[0], (e[1][0] & 0xF0) == 0x90))
    track, last = b"", 0
    for tick, data in events:
        track += varlen(tick - last) + data
        last = tick
    path.write_bytes(b"MThd" + struct.pack(">IHHH", 6, 0, 1, TPB) + b"MTrk" + struct.pack(">I", len(track)) + track)


def bars():
    for bar, name in enumerate(PROGRESSION):
        yield bar, bar * BEATS, CHORDS[name]


def phrase(part, notes, phrase_index, velocity, transpose=0):
    for beat, length, key in notes:
        part.note(phrase_index * 32 + beat, length, key + transpose, velocity)


def exploration():
    flute, oboe = Part(0, 73, 96, 54, 80), Part(1, 68, 82, 76, 80)
    harp, pad, bass = Part(2, 46, 92, 40, 70), Part(3, 49, 70, 64, 90), Part(4, 42, 70, 72, 60)
    phrase(flute, THEME_A, 0, 72)
    phrase(oboe, THEME_A, 1, 64, -12)
    phrase(flute, THEME_B, 2, 76)
    phrase(flute, THEME_A, 3, 70)
    for bar, beat, (root, third, fifth) in bars():
        arpeggio = [root, fifth, root + 12, third + 12, fifth + 12, third + 12, root + 12, fifth]
        for step, key in enumerate(arpeggio):
            if bar // 8 != 1 or step % 2 == 0:
                harp.note(beat + step * .5, 1.0, key, 52 if step else 64)
        for key in (root + 12, third + 12, fifth + 12):
            pad.note(beat, 4, key, 46)
        bass.note(beat, 4, root - 12 if root > 47 else root, 50)
    return [flute, oboe, harp, pad, bass]


def tension():
    tremolo, cello, pizz = Part(0, 44, 84, 46, 70), Part(1, 42, 96, 76, 50), Part(2, 45, 88, 58, 50)
    timpani = Part(3, 47, 90, 64, 70)
    for bar, beat, (root, third, fifth) in bars():
        for key in (root + 12, fifth + 12):
            tremolo.note(beat, 4, key, 48 + (bar % 8) * 4)
        for step in (0, 1.5, 2, 3.5):
            cello.note(beat + step, .4, root, 70)
        for step, key in enumerate((root + 24, fifth + 12, third + 24, fifth + 12)):
            pizz.note(beat + step + .5, .25, key, 54)
        if bar % 2 == 0:
            timpani.note(beat, 1, root - 12 if root > 47 else root, 58)
    return [tremolo, cello, pizz, timpani]


def combat():
    taiko, strings, bass = Part(0, 116, 116, 64, 45), Part(1, 48, 104, 44, 45), Part(2, 43, 104, 76, 35)
    brass, drums, timpani = Part(3, 61, 92, 70, 55), Part(9, 0, 100, 64, 40), Part(4, 47, 100, 56, 55)
    for bar, beat, (root, third, fifth) in bars():
        for step, velocity in ((0, 118), (.75, 80), (1.5, 96), (2, 112), (2.75, 76), (3, 90), (3.5, 100)):
            taiko.note(beat + step, .25, 45 if step in (0, 2) else 52, velocity)
        if bar % 4 == 3:
            for step in range(4):
                taiko.note(beat + 3 + step * .25, .2, 50, 80 + step * 12)
        pattern = (root, root, fifth, root, third, root, fifth, third)
        for step, key in enumerate(pattern * 2):
            strings.note(beat + step * .25, .2, key + 12, 100 if step % 4 == 0 else 74)
        for step in range(8):
            bass.note(beat + step * .5, .4, root - 12 if root > 47 else root, 96 if step % 2 == 0 else 76)
        for step in (0, 2.5):
            for key in (root, third, fifth):
                brass.note(beat + step, .4, key + 12, 88)
        for step in (1, 3):
            drums.note(beat + step, .2, 38, 70)
        for step in range(8):
            drums.note(beat + step * .5, .1, 42, 48)
        if bar % 8 == 0:
            drums.note(beat, 2, 49, 92)
            timpani.note(beat, 2, root - 12 if root > 47 else root, 104)
    return [taiko, strings, bass, brass, drums, timpani]


def boss():
    choir, horn, low = Part(0, 52, 104, 58, 100), Part(1, 60, 110, 74, 80), Part(2, 57, 96, 50, 60)
    bells, timpani, violins = Part(3, 14, 90, 40, 100), Part(4, 47, 112, 64, 60), Part(5, 48, 90, 30, 60)
    for index in range(4):
        phrase(horn, HORN, index, 96 if index != 2 else 108)
    for bar, beat, (root, third, fifth) in bars():
        for key in (root + 12, third + 12, fifth + 12):
            choir.note(beat, 4, key, 78 if bar < 16 else 92)
        low.note(beat, 1.5, root - 12 if root > 47 else root, 100)
        low.note(beat + 2.5, 1.5, root - 12 if root > 47 else root, 90)
        if bar % 4 == 0:
            bells.note(beat, 4, root + 12, 84)
        if bar % 4 == 3:
            for step in range(16):
                timpani.note(beat + step * .25, .2, 38 + (step // 8) * 7, 52 + step * 4)
        if bar // 8 >= 2:
            for step in range(8):
                violins.note(beat + step * .5, .4, (root, fifth, third, fifth)[step % 4] + 24, 66)
    return [choir, horn, low, bells, timpani, violins]


def victory():
    horn, harp, strings, timpani = Part(0, 61, 104), Part(1, 46, 100), Part(2, 48, 92), Part(3, 47, 100)
    for beat, length, key in ((0, .4, 69), (.5, .4, 69), (1, .4, 69), (1.5, 1.5, 74), (3, 1, 72), (4, 4, 74)):
        horn.note(beat, length, key, 100)
    for step, key in enumerate((50, 57, 62, 66, 69, 74, 78, 81, 86)):
        harp.note(4 + step * .12, 3, key, 80)
    for key in (50, 57, 62, 66):
        strings.note(4, 4, key, 76)
    timpani.note(1.5, 1, 38, 96)
    timpani.note(4, 2, 38, 110)
    return [horn, harp, strings, timpani]


def defeat():
    strings, oboe, bass = Part(0, 49, 100), Part(1, 68, 90), Part(2, 43, 100)
    for beat, chord in ((0, GM), (3, A), (6, DM)):
        for key in CHORDS[chord]:
            strings.note(beat, 3 if beat < 6 else 4, key + 12, 62)
        bass.note(beat, 3 if beat < 6 else 4, CHORDS[chord][0] - 12 if CHORDS[chord][0] > 47 else CHORDS[chord][0], 70)
    for beat, length, key in ((0, 2, 70), (2, 1, 69), (3, 3, 64), (6, 4, 62)):
        oboe.note(beat, length, key, 66)
    return [strings, oboe, bass]


def render(parts, end_beat, soundfont, midi, wav):
    write_midi(midi, parts, end_beat)
    subprocess.run(["fluidsynth", "-ni", "-q", "-g", "0.35", "-r", str(RATE), "-O", "float", "-T", "wav",
                    "-F", str(wav), str(soundfont), str(midi)], check=True, stdout=subprocess.DEVNULL)
    with warnings.catch_warnings():
        warnings.simplefilter("ignore", wavfile.WavFileWarning)  # o bloco PEAK do FluidSynth
        rate, data = wavfile.read(wav)
    if rate != RATE:
        raise RuntimeError(f"FluidSynth devolveu {rate} Hz")
    return data.astype(np.float64)


def fold(audio):
    if len(audio) < LOOP_SAMPLES:
        audio = np.pad(audio, ((0, LOOP_SAMPLES - len(audio)), (0, 0)))
    out, tail = audio[:LOOP_SAMPLES].copy(), audio[LOOP_SAMPLES:]
    out[:len(tail)] += tail[:LOOP_SAMPLES]
    return out


def compose(soundfont, work, output):
    """Grava WAVs float em `output`: as quatro camadas em loop e as duas vinhetas."""
    work, output = Path(work), Path(output)
    output.mkdir(parents=True, exist_ok=True)
    stems = {name: fold(render(build(), BARS * BEATS + 8, soundfont, work / f"{name}.mid", work / f"{name}.wav"))
             for name, build in zip(LAYERS, (exploration, tension, combat, boss))}
    # cada camada tem seu volume médio; depois um ganho comum deixa a mistura mais cheia em no máximo -2 dBFS
    for name, target in zip(LAYERS, (-22, -25, -20, -20)):
        stems[name] *= 10 ** (target / 20) / np.sqrt((stems[name] ** 2).mean())
    loudest = max(np.abs(sum(stems[n] for n in names)).max()
                  for names in (("exploration",), ("exploration", "tension"), ("tension", "combat"),
                                ("tension", "combat", "boss")))
    gain = min(1.0, 10 ** (-2 / 20) / loudest)
    for name, audio in stems.items():
        wavfile.write(output / f"{name}.wav", RATE, (audio * gain).astype(np.float32))
    for name, build, beats in (("victory", victory, 11), ("defeat", defeat, 13)):
        audio = render(build(), beats, soundfont, work / f"{name}.mid", work / f"{name}.wav")
        audio *= 10 ** (-3 / 20) / np.abs(audio).max()
        fade = min(RATE, len(audio))
        audio[-fade:] *= np.linspace(1, 0, fade)[:, None]
        wavfile.write(output / f"{name}.wav", RATE, audio.astype(np.float32))
