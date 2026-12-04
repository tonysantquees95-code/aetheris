#!/usr/bin/env python3
"""Compõe a música e os efeitos do jogo (originais, sintetizados). Saída: assets/audio/*.wav"""
import os, wave
import numpy as np

RATE = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
rng = np.random.default_rng(7)

def hz(midi): return 440.0 * 2 ** ((midi - 69) / 12)

def tone(freq, dur, kind="sine", attack=0.01, decay=3.0, end=None):
    n = int(dur * RATE); t = np.arange(n) / RATE
    f = np.linspace(freq, end or freq, n); phase = 2*np.pi*np.cumsum(f)/RATE
    if kind == "sine": w = np.sin(phase)
    elif kind == "tri": w = 2/np.pi*np.arcsin(np.sin(phase))
    elif kind == "square": w = np.tanh(3*np.sin(phase))*0.6
    else: w = np.convolve(rng.uniform(-1,1,n), np.ones(6)/6, "same")*2
    env = np.minimum(1, t/max(attack,1e-4)) * np.exp(-decay*t) * np.minimum(1, (dur-t)/0.01)
    return w*env

def add(buf, sig, at, vol):
    i = int(at*RATE)
    idx = (i + np.arange(len(sig))) % len(buf)
    np.add.at(buf, idx, sig*vol)

def save(name, buf, peak=0.8):
    buf = buf / max(1e-9, np.abs(buf).max()) * peak
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
        w.writeframes((buf*32767).astype("<i2").tobytes())

def song(name, bpm, chords, melody, drums):
    beat = 60/bpm; buf = np.zeros(int(len(chords)*4*beat*RATE))
    for bar, chord in enumerate(chords):
        start = bar*4*beat
        for note in chord: add(buf, tone(hz(note), 4*beat, "sine", 0.25, 0.4), start, 0.13)
        for b in range(4):
            add(buf, tone(hz(chord[0]-12), beat*0.9, "tri", 0.01, 3), start+b*beat, 0.28 if drums else (0.22 if b % 2 == 0 else 0.0))
            for half in range(2):
                add(buf, tone(hz(chord[(b*2+half) % 3]+12), beat*0.5, "tri", 0.005, 7), start+(b+half/2)*beat, 0.09)
            if drums:
                add(buf, tone(110, 0.15, "sine", 0.002, 22, 45), start+b*beat, 0.5)
                add(buf, tone(1, 0.07, "noise", 0.001, 60), start+(b+0.5)*beat, 0.14)
        for pos, note, length in melody[bar % len(melody)]:
            add(buf, tone(hz(note), length*beat, "square" if drums else "sine", 0.02, 1.6), start+pos*beat, 0.13 if drums else 0.2)
    save(name, buf, 0.7)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    C=[60,64,67]; G=[55,59,62]; Am=[57,60,64]; F=[53,57,60]; Dm=[50,53,57]; E=[52,56,59]; Em=[52,55,59]
    song("music_title", 76, [C,Em,F,G], [[(0,76,2),(2,79,2)],[(0,83,3)],[(0,81,2),(2,77,2)],[(0,79,4)]], False)
    song("music_world", 100, [C,G,Am,F,C,G,F,G], [[(0,72,1),(1,76,1),(2,79,2)],[(0,74,2),(2,71,2)],[(0,76,1),(1,72,1),(2,69,2)],[(0,69,1),(1,72,1),(2,77,2)],
         [(0,79,1.5),(1.5,76,.5),(2,72,2)],[(0,74,1),(1,79,3)],[(0,81,2),(2,77,2)],[(0,74,2),(2,79,2)]], False)
    song("music_battle", 138, [Am,Am,F,G,Am,Am,Dm,E], [[(0,69,.5),(.5,72,.5),(1,76,1),(2,74,.5),(2.5,72,.5),(3,71,1)],[(0,69,2),(2.5,76,.5),(3,79,1)],
         [(0,77,1),(1,72,1),(2,69,2)],[(0,74,1),(1,71,1),(2,79,2)]], True)
    sfx = {
        "click": tone(660, 0.07, "tri", 0.002, 40, 880),
        "hit": tone(1, 0.18, "noise", 0.001, 22) + tone(160, 0.18, "sine", 0.001, 18, 60),
        "miss": tone(500, 0.2, "sine", 0.02, 9, 220),
        "capsule": tone(300, 0.35, "tri", 0.01, 5, 900),
        "heal": np.concatenate([tone(hz(n), 0.14, "sine", 0.01, 8) for n in (72,76,79,84)]),
        "catch": np.concatenate([tone(hz(n), 0.12, "tri", 0.005, 8) for n in (67,72,76)] + [tone(hz(79), 0.4, "tri", 0.005, 5)]),
        "victory": np.concatenate([tone(hz(n), d, "square", 0.005, 4) for n,d in ((72,.12),(72,.12),(72,.12),(77,.3),(76,.15),(79,.5))]),
        "defeat": np.concatenate([tone(hz(n), 0.3, "tri", 0.02, 3) for n in (64,60,57,52)]),
        "evolve": np.concatenate([tone(hz(60+i*2), 0.13, "sine", 0.01, 5) for i in range(12)] + [tone(hz(84), 0.8, "tri", 0.02, 3)]),
        "door": tone(420, 0.3, "sine", 0.05, 6, 700),
    }
    for name, data in sfx.items(): save("sfx_" + name, data)
    print("áudios gerados:", 3 + len(sfx))
