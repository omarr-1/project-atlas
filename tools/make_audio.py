#!/usr/bin/env python3
"""Generates Project Atlas's original sound effects and music (numpy -> WAV -> OGG via ffmpeg).
Run from the project root: python3 tools/make_audio.py"""
import os, subprocess, tempfile
import numpy as np
from scipy.io import wavfile

SR = 44100


def env(n, a=0.005, r=0.2):
    t = np.arange(n) / SR
    e = np.minimum(1.0, t / max(a, 1e-4)) * np.exp(-t / max(r, 1e-4))
    return e


def tone(f, dur, kind="sine", a=0.005, r=0.2):
    n = int(SR * dur)
    t = np.arange(n) / SR
    if kind == "sine":
        w = np.sin(2 * np.pi * f * t)
    elif kind == "tri":
        w = 2 * np.abs(2 * ((f * t) % 1) - 1) - 1
    else:
        w = np.sign(np.sin(2 * np.pi * f * t)) * 0.5
    return w * env(n, a, r)


def noise(dur, r=0.1, lp=0.2):
    n = int(SR * dur)
    x = np.random.default_rng(1).standard_normal(n)
    y = np.zeros(n)
    acc = 0.0
    for i in range(n):
        acc += lp * (x[i] - acc)
        y[i] = acc
    return y / (np.abs(y).max() + 1e-9) * env(n, 0.002, r)


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def seq(*parts):
    return np.concatenate(parts)


def write_ogg(path, x, loop=False):
    x = x / (np.abs(x).max() + 1e-9) * 0.85
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as f:
        wavfile.write(f.name, SR, (x * 32767).astype(np.int16))
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", f.name, "-c:a", "libvorbis", "-q:a", "5", path], check=True)
        os.unlink(f.name)


SFX = {
    "click": tone(1400, 0.05, "sine", 0.001, 0.02) * 0.6,
    "tick": tone(2000, 0.03, "sine", 0.001, 0.01) * 0.4,
    "build": mix(noise(0.25, 0.08, 0.15) * 0.6, tone(180, 0.25, "sine", 0.002, 0.08), seq(np.zeros(int(SR * 0.05)), tone(660, 0.2, "tri", 0.003, 0.08) * 0.4)),
    "road": mix(noise(0.3, 0.12, 0.05) * 0.7, tone(120, 0.2, "sine", 0.002, 0.07) * 0.6),
    "zone": mix(tone(520, 0.12, "tri", 0.002, 0.06) * 0.5, seq(np.zeros(int(SR * 0.06)), tone(780, 0.12, "tri", 0.002, 0.06) * 0.4)),
    "demolish": mix(noise(0.6, 0.25, 0.08), tone(70, 0.5, "sine", 0.003, 0.2) * 0.8),
    "error": seq(tone(220, 0.09, "square", 0.002, 0.05) * 0.4, tone(170, 0.14, "square", 0.002, 0.07) * 0.4),
    "notify": seq(tone(880, 0.1, "sine", 0.002, 0.08) * 0.5, tone(1320, 0.18, "sine", 0.002, 0.12) * 0.5),
    "warning": seq(tone(440, 0.14, "tri", 0.002, 0.1) * 0.5, tone(330, 0.22, "tri", 0.002, 0.15) * 0.5),
    "money": mix(tone(1568, 0.25, "sine", 0.001, 0.08) * 0.4, seq(np.zeros(int(SR * 0.07)), tone(2093, 0.3, "sine", 0.001, 0.1) * 0.4)),
    "event": seq(tone(392, 0.16, "tri", 0.005, 0.15), tone(523, 0.16, "tri", 0.005, 0.15), tone(659, 0.35, "tri", 0.005, 0.3)) * 0.5,
    "success": seq(tone(523, 0.12, "sine"), tone(659, 0.12, "sine"), tone(784, 0.12, "sine"), tone(1047, 0.45, "sine", 0.005, 0.35)) * 0.5,
}


def music():
    """Calm 32-bar ambient loop (I-vi-IV-V style pads + soft arpeggio), seamless."""
    bpm = 84
    beat = 60 / bpm
    bars = 16
    n = int(SR * beat * 4 * bars)
    t = np.arange(n) / SR
    out = np.zeros(n)
    chords = [[261.63, 329.63, 392.0], [220.0, 261.63, 329.63], [174.61, 220.0, 261.63], [196.0, 246.94, 293.66]]
    bar_n = int(SR * beat * 4)
    for b in range(bars):
        ch = chords[(b // 2) % 4]
        s = b * bar_n
        seg = np.arange(bar_n) / SR
        fade = np.minimum(1, seg / 0.4) * np.minimum(1, (bar_n / SR - seg) / 0.4)
        for f in ch:
            out[s:s + bar_n] += 0.12 * np.sin(2 * np.pi * f / 2 * seg) * fade
            out[s:s + bar_n] += 0.05 * np.sin(2 * np.pi * f * seg + 0.3) * fade
        for k in range(8):
            f = ch[k % 3] * (2 if k % 4 < 2 else 1)
            st = s + int(k * bar_n / 8)
            note = tone(f, beat * 0.9, "sine", 0.01, beat * 0.6) * 0.09
            out[st:st + len(note)] += note[: max(0, min(len(note), n - st))]
    out += 0.02 * np.sin(2 * np.pi * 65.41 * t)
    return out


if __name__ == "__main__":
    os.makedirs("audio/sfx", exist_ok=True)
    os.makedirs("audio/music", exist_ok=True)
    for k, v in SFX.items():
        write_ogg(f"audio/sfx/{k}.ogg", v)
    write_ogg("audio/music/city_theme.ogg", music())
    print("wrote", len(SFX), "sfx + music")
