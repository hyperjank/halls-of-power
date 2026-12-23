#!/usr/bin/env python3
"""Synthesise all HALLS OF POWER audio (SFX + three looping music tracks).

Run: python3 tools/gen_audio.py
Pure numpy -> 16-bit mono WAV at 22.05 kHz, deliberately crunchy and late-PS1.
"""
import os, wave, math
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "audio")
os.makedirs(OUT, exist_ok=True)
SR = 22050
rng = np.random.default_rng(2001)


def write_wav(name, data, peak=0.86):
    data = np.asarray(data, dtype=float)
    m = np.max(np.abs(data)) or 1.0
    data = data / m * peak
    pcm = (np.clip(data, -1, 1) * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print("wrote", name, round(len(data) / SR, 2), "s")


def t_arr(dur):
    return np.arange(int(dur * SR)) / SR


def env_ad(n, attack=0.01, decay=0.99, power=1.0):
    """Attack-decay envelope over n samples."""
    a = max(1, int(attack * SR))
    e = np.ones(n)
    e[:min(a, n)] = np.linspace(0, 1, min(a, n)) ** 0.6
    d = np.linspace(1, decay, n) ** power
    return e * d


def gate(n, hold_s, rel_s=0.03):
    """Sustain until hold_s, then linear fade out (for sustained notes)."""
    e = np.zeros(n)
    h = min(n, int(hold_s * SR))
    r = min(n - h, max(1, int(rel_s * SR)))
    e[:h] = 1.0
    if r > 0:
        e[h:h + r] = np.linspace(1, 0, r)
    return e


def adsr(n, a=0.008, d=0.06, s=0.6, r=0.08):
    e = np.zeros(n)
    an, dn, rn = int(a * SR), int(d * SR), int(r * SR)
    sn = max(0, n - an - dn - rn)
    parts = [np.linspace(0, 1, max(1, an)), np.linspace(1, s, max(1, dn)), np.full(sn, s), np.linspace(s, 0, max(1, rn))]
    e = np.concatenate(parts)[:n]
    if len(e) < n:
        e = np.pad(e, (0, n - len(e)))
    return e


def osc(freq, dur, kind="square", duty=0.5, vib=0.0, phase=0.0):
    t = t_arr(dur)
    f = np.ones_like(t) * freq
    if vib:
        f = f * (1 + vib * np.sin(2 * np.pi * 5.2 * t))
    ph = np.cumsum(f) / SR + phase
    if kind == "square":
        return np.where((ph % 1.0) < duty, 1.0, -1.0)
    if kind == "saw":
        return 2.0 * (ph % 1.0) - 1.0
    if kind == "tri":
        return 2.0 * np.abs(2.0 * (ph % 1.0) - 1.0) - 1.0
    if kind == "sin":
        return np.sin(2 * np.pi * ph)
    if kind == "noise":
        return rng.uniform(-1, 1, len(t))
    return np.sin(2 * np.pi * ph)


def lowpass(x, k=4):
    if k <= 1:
        return x
    return np.convolve(x, np.ones(k) / k, mode="same")


def sweep(f0, f1, dur, kind="noise", curve=1.0):
    t = t_arr(dur)
    f = f0 + (f1 - f0) * (t / dur) ** curve
    if kind == "noise":
        # crude band sweep: sine-modulate noise then low-pass with varying kernel
        n = rng.uniform(-1, 1, len(t))
        out = np.zeros_like(n)
        step = 64
        for i in range(0, len(t), step):
            fc = f[i] / (SR / 2)
            k = max(1, int(18 * (0.15 + fc)))
            seg = n[max(0, i - k):i + step]
            out[i:i + step] = lowpass(seg, k)[-(min(step, len(t) - i)):]
        return out
    ph = np.cumsum(f) / SR
    if kind == "square":
        return np.where((ph % 1.0) < 0.5, 1.0, -1.0)
    if kind == "saw":
        return 2 * (ph % 1.0) - 1
    return np.sin(2 * np.pi * ph)


def blip(freq, dur, kind="square", vol=1.0, duty=0.5):
    return osc(freq, dur, kind, duty) * env_ad(len(t_arr(dur)), 0.002, 0.25, 2.0) * vol


def mix_at(buf, x, start_s, gain=1.0):
    i = int(start_s * SR)
    j = min(len(buf), i + len(x))
    if j > i:
        buf[i:j] += x[:j - i] * gain


def note_hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12.0)


# ---------------------------------------------------------------- SFX
def sfx_all():
    # light swing whoosh
    d = 0.20
    x = sweep(2400, 500, d, "noise") * env_ad(len(t_arr(d)), 0.02, 0.05, 1.3)
    mix_at(x, blip(320, 0.05, "tri", 0.15), 0.02)
    write_wav("sfx_swing_light.wav", x, 0.55)

    # heavy swing whoosh
    d = 0.42
    x = sweep(1600, 220, d, "noise") * env_ad(len(t_arr(d)), 0.06, 0.1, 1.1)
    mix_at(x, sweep(180, 70, 0.32, "saw") * env_ad(int(0.32 * SR), 0.03, 0.2) * 0.25, 0.05)
    write_wav("sfx_swing_heavy.wav", x, 0.65)

    # hit light: thump + noise smack
    d = 0.16
    x = np.zeros(int(d * SR))
    th = sweep(210, 70, 0.12, "sin") * env_ad(int(0.12 * SR), 0.002, 0.05, 1.4)
    mix_at(x, th, 0, 1.0)
    n = osc(0, 0.08, "noise") * env_ad(int(0.08 * SR), 0.001, 0.03, 1.7)
    mix_at(x, lowpass(n, 2), 0.0, 0.7)
    mix_at(x, blip(880, 0.035, "square", 0.35), 0.0)
    write_wav("sfx_hit_light.wav", x, 0.8)

    # hit heavy: bigger boom + crack
    d = 0.30
    x = np.zeros(int(d * SR))
    mix_at(x, sweep(150, 38, 0.24, "sin") * env_ad(int(0.24 * SR), 0.002, 0.03, 1.3), 0.0, 1.0)
    n = osc(0, 0.16, "noise") * env_ad(int(0.16 * SR), 0.001, 0.02, 1.6)
    mix_at(x, lowpass(n, 3), 0.0, 0.85)
    mix_at(x, blip(150, 0.08, "square", 0.3), 0.0)
    write_wav("sfx_hit_heavy.wav", x, 0.92)

    # crit
    d = 0.22
    x = np.zeros(int(d * SR))
    mix_at(x, sweep(300, 80, 0.14, "square") * env_ad(int(0.14 * SR), 0.002, 0.03, 1.5), 0.0, 0.6)
    mix_at(x, blip(1320, 0.09, "square", 0.5), 0.01)
    mix_at(x, blip(1760, 0.14, "tri", 0.5), 0.05)
    write_wav("sfx_crit.wav", x, 0.85)

    # hurt
    d = 0.22
    x = sweep(300, 110, d, "square") * env_ad(len(t_arr(d)), 0.004, 0.1, 1.2)
    x = lowpass(x, 2)
    write_wav("sfx_hurt.wav", x, 0.7)

    # dash
    d = 0.22
    x = sweep(500, 2800, d, "noise") * env_ad(len(t_arr(d)), 0.01, 0.04, 1.4)
    write_wav("sfx_dash.wav", x, 0.5)

    # special cast: rising shimmer + boom
    d = 1.25
    x = np.zeros(int(d * SR))
    mix_at(x, sweep(180, 1400, 0.5, "saw") * env_ad(int(0.5 * SR), 0.05, 0.3, 1.0) * 0.55, 0.0)
    mix_at(x, sweep(80, 40, 0.5, "sin") * env_ad(int(0.5 * SR), 0.004, 0.05, 1.4), 0.42, 1.0)
    mix_at(x, osc(0, 0.36, "noise") * env_ad(int(0.36 * SR), 0.002, 0.02, 1.7) * 0.5, 0.42)
    for i, f in enumerate((660, 880, 1100, 1320, 1760)):
        mix_at(x, blip(f, 0.18, "tri", 0.24), 0.1 + i * 0.07)
    write_wav("sfx_special.wav", x, 0.9)

    # pickup
    x = np.zeros(int(0.34 * SR))
    for i, f in enumerate((660, 880, 1320)):
        mix_at(x, blip(f, 0.12, "square", 0.5, 0.25), i * 0.055)
    write_wav("sfx_pickup.wav", x, 0.65)

    # coin
    x = np.zeros(int(0.22 * SR))
    mix_at(x, blip(1320, 0.05, "square", 0.5, 0.125), 0.0)
    mix_at(x, blip(1760, 0.14, "square", 0.5, 0.125), 0.045)
    write_wav("sfx_coin.wav", x, 0.5)

    # heal / snack
    x = np.zeros(int(0.55 * SR))
    for i, f in enumerate((523, 659, 784, 1047, 1319)):
        mix_at(x, blip(f, 0.2, "tri", 0.5), i * 0.07)
    write_wav("sfx_heal.wav", x, 0.65)

    # level up fanfare
    x = np.zeros(int(1.7 * SR))
    for i, m in enumerate((60, 64, 67, 72, 76, 79, 84)):
        f = note_hz(m)
        n = int(0.36 * SR)
        tone = (osc(f, 0.36, "square", 0.25) * 0.45 + osc(f * 2, 0.36, "tri") * 0.2) * adsr(n, 0.005, 0.08, 0.5, 0.18)
        mix_at(x, tone, i * 0.085)
    mix_at(x, blip(84, 0.7, "tri", 0.4), 0.62)
    write_wav("sfx_levelup.wav", x, 0.85)

    # enemy down
    d = 0.38
    x = sweep(420, 90, d, "square") * env_ad(len(t_arr(d)), 0.005, 0.08, 1.2)
    x = lowpass(x, 2)
    write_wav("sfx_enemy_down.wav", x, 0.55)

    # leader down (long crash + fanfare)
    x = np.zeros(int(2.2 * SR))
    mix_at(x, sweep(200, 40, 0.8, "sin") * env_ad(int(0.8 * SR), 0.004, 0.03, 1.3), 0.0, 1.0)
    mix_at(x, lowpass(osc(0, 0.9, "noise"), 3) * env_ad(int(0.9 * SR), 0.002, 0.02, 1.5), 0.0, 0.7)
    for i, m in enumerate((48, 55, 60, 64, 67, 72)):
        mix_at(x, (osc(note_hz(m), 0.6, "square", 0.3) * 0.5) * adsr(int(0.6 * SR), 0.01, 0.1, 0.6, 0.3), 0.55 + i * 0.12)
    write_wav("sfx_leader_down.wav", x, 0.9)

    # victory fanfare (original bouncy brass-ish)
    x = np.zeros(int(3.0 * SR))
    seq = [(0.0, 67, 0.16), (0.16, 67, 0.10), (0.28, 67, 0.10), (0.40, 72, 0.34), (0.78, 69, 0.16), (0.96, 72, 0.16),
           (1.14, 76, 0.5), (1.70, 74, 0.18), (1.90, 76, 0.9)]
    for (st, m, dur) in seq:
        f = note_hz(m)
        tone = (osc(f, dur, "square", 0.4) * 0.5 + osc(f, dur, "saw") * 0.28 + osc(f * 0.5, dur, "tri") * 0.3)
        tone *= adsr(int(dur * SR), 0.01, 0.05, 0.72, 0.12)
        mix_at(x, tone, st, 0.75)
        mix_at(x, osc(note_hz(m - 12), dur, "saw") * adsr(int(dur * SR), 0.01, 0.05, 0.6, 0.1) * 0.3, st)
    for i in range(6):
        mix_at(x, lowpass(osc(0, 0.09, "noise"), 4) * env_ad(int(0.09 * SR), 0.001, 0.03, 1.4) * 0.4, 1.9 + i * 0.06)
    write_wav("sfx_victory.wav", x, 0.9)

    # defeat (sad descending)
    x = np.zeros(int(2.2 * SR))
    for i, (m, st) in enumerate(((67, 0.0), (63, 0.34), (60, 0.68), (55, 1.02))):
        dur = 0.5 if i == 3 else 0.32
        f = note_hz(m)
        tone = (osc(f, dur, "tri") * 0.6 + osc(f * 0.5, dur, "square", 0.5) * 0.25) * adsr(int(dur * SR), 0.01, 0.08, 0.5, 0.25)
        mix_at(x, tone, st, 0.8)
    write_wav("sfx_defeat.wav", x, 0.7)

    # UI
    write_wav("sfx_ui_click.wav", blip(760, 0.06, "square", 0.5, 0.25), 0.45)
    write_wav("sfx_ui_hover.wav", blip(1080, 0.035, "tri", 0.4), 0.3)
    x = np.zeros(int(0.24 * SR))
    mix_at(x, blip(660, 0.08, "square", 0.5, 0.25), 0.0)
    mix_at(x, blip(990, 0.12, "square", 0.5, 0.25), 0.08)
    write_wav("sfx_ui_confirm.wav", x, 0.55)
    write_wav("sfx_ui_back.wav", blip(360, 0.1, "square", 0.5, 0.25), 0.45)

    # projectile throw / whoosh / bounce
    d = 0.26
    write_wav("sfx_throw.wav", sweep(900, 300, d, "noise") * env_ad(len(t_arr(d)), 0.02, 0.1, 1.0), 0.45)
    x = np.zeros(int(0.18 * SR))
    mix_at(x, sweep(260, 90, 0.12, "sin") * env_ad(int(0.12 * SR), 0.002, 0.06, 1.3), 0.0, 1.0)
    mix_at(x, blip(420, 0.05, "tri", 0.4), 0.0)
    write_wav("sfx_bounce.wav", x, 0.6)

    # leader roar / taunt
    d = 0.8
    t = t_arr(d)
    f = 120 + 40 * np.sin(np.pi * t / d)
    ph = np.cumsum(f) / SR
    x = (np.where((ph % 1) < 0.35, 1.0, -1.0) * 0.6 + osc(60, d, "saw") * 0.45) * adsr(len(t), 0.05, 0.2, 0.75, 0.3)
    x = lowpass(x, 3)
    write_wav("sfx_roar.wav", x, 0.8)

    # slam / shockwave
    d = 0.85
    x = np.zeros(int(d * SR))
    mix_at(x, sweep(110, 30, 0.7, "sin") * env_ad(int(0.7 * SR), 0.003, 0.02, 1.25), 0, 1.0)
    mix_at(x, lowpass(osc(0, 0.7, "noise"), 5) * env_ad(int(0.7 * SR), 0.003, 0.02, 1.3), 0, 0.8)
    write_wav("sfx_slam.wav", x, 0.95)

    # gong / capture
    x = np.zeros(int(2.4 * SR))
    for f, g in ((196, 1.0), (294, 0.5), (392, 0.35), (588, 0.2)):
        t = t_arr(2.2)
        tone = (np.sin(2 * np.pi * f * t) + 0.3 * np.sin(2 * np.pi * f * 2.01 * t)) * np.exp(-t * 2.2)
        mix_at(x, tone, 0.0, g * 0.4)
    write_wav("sfx_capture.wav", x, 0.8)

    # crowd cheer-ish (noise swell)
    d = 2.4
    t = t_arr(d)
    x = lowpass(osc(0, d, "noise"), 8) * np.clip(np.sin(np.pi * t / d), 0, 1) ** 0.7 * (0.8 + 0.2 * np.sin(2 * np.pi * 3.1 * t))
    write_wav("sfx_crowd.wav", x, 0.45)

    # door / enter battle
    d = 0.45
    write_wav("sfx_whoosh.wav", sweep(180, 1500, d, "noise") * env_ad(len(t_arr(d)), 0.08, 0.15, 1.0), 0.5)


# ---------------------------------------------------------------- MUSIC
def mk_track(name, bpm, bars, style="battle"):
    spb = 60.0 / bpm
    beats = bars * 4
    total = int(beats * spb * SR) + SR // 2
    buf = np.zeros(total + SR)  # tail room for echo wrap
    t = t_arr(1.0)
    kick = (sweep(160, 45, 0.16, "sin") * env_ad(int(0.16 * SR), 0.001, 0.02, 1.2))
    snare = np.zeros(int(0.13 * SR))
    mix_at(snare, lowpass(osc(0, 0.13, "noise"), 2) * env_ad(int(0.13 * SR), 0.001, 0.05, 1.5), 0.0, 0.8)
    mix_at(snare, sweep(230, 150, 0.09, "tri") * env_ad(int(0.09 * SR), 0.001, 0.2), 0.0, 0.4)
    hat = lowpass(osc(0, 0.035, "noise"), 1) * env_ad(int(0.035 * SR), 0.001, 0.05, 1.8) * 0.35
    ohat = lowpass(osc(0, 0.12, "noise"), 2) * env_ad(int(0.12 * SR), 0.002, 0.05, 1.6) * 0.28

    def add_kick(b, beat, g=1.0):
        mix_at(b, kick, beat * spb, 0.95 * g)

    def add_snare(b, beat, g=1.0):
        mix_at(b, snare, beat * spb, 0.8 * g)

    def add_hat(b, beat, g=1.0, open_=False):
        mix_at(b, ohat if open_ else hat, beat * spb, (0.9 if open_ else 1.0) * g)

    # Music theory: A minor / C major-ish.  Progression per 2 bars: Am | F | C | G  (or Am | Dm | G | E)
    if style == "battle":
        prog = [[45, 52, 57, 60], [41, 48, 53, 57], [36, 48, 52, 55], [43, 50, 55, 59]]  # Am F C G
        lead_scale = [69, 72, 74, 76, 79, 81, 84, 86]  # A minor pentatonic-ish
    elif style == "boss":
        prog = [[45, 52, 57, 60], [45, 52, 57, 61], [41, 48, 53, 57], [40, 47, 52, 56]]  # Am Am F E
        lead_scale = [69, 72, 74, 76, 79, 81, 84, 88]
    else:  # campaign theme: bright, bouncy
        prog = [[48, 55, 60, 64], [45, 52, 57, 60], [41, 48, 53, 57], [43, 50, 55, 59]]  # C Am F G
        lead_scale = [72, 74, 76, 79, 81, 84, 86, 88]

    # --- drums + bass
    for bar in range(bars):
        chord = prog[(bar // 1) % len(prog)] if style != "campaign" else prog[(bar // 2) % len(prog)]
        root = chord[0] - 12 if style != "campaign" else chord[0] - 24 + 12  # bass around C2-C3
        base_beat = bar * 4
        if style == "battle":
            for k in range(4):
                add_kick(buf, base_beat + k)
            add_snare(buf, base_beat + 1); add_snare(buf, base_beat + 3)
            for k in np.arange(0, 4, 0.5):
                add_hat(buf, base_beat + k, 0.7 if (k * 2) % 2 else 0.9, open_=(k == 3.5))
            # syncopated bass: 8ths with octave jumps
            for i in range(8):
                beat = base_beat + i * 0.5
                m = root + (12 if i in (3, 6) else 0) + (7 if i == 7 else 0)
                dur = spb * 0.42
                note = osc(note_hz(m), dur, "saw") * 0.55 + osc(note_hz(m), dur, "square", 0.5) * 0.35
                note *= adsr(int(dur * SR), 0.004, 0.04, 0.65, 0.05)
                mix_at(buf, lowpass(note, 3), beat * spb, 0.55)
        elif style == "boss":
            for k in range(4):
                add_kick(buf, base_beat + k, 1.0 if k in (0, 2) else 0.8)
            add_snare(buf, base_beat + 1); add_snare(buf, base_beat + 3)
            add_kick(buf, base_beat + 2.5, 0.8)
            for k in range(8):
                add_hat(buf, base_beat + k * 0.5, 0.7)
            for i in range(8):
                beat = base_beat + i * 0.5
                m = root + (12 if i in (1, 4, 7) else 0) + (3 if i == 6 else 0)
                dur = spb * 0.4
                note = osc(note_hz(m), dur, "saw") * 0.6 + osc(note_hz(m + 12), dur, "square", 0.25) * 0.25
                note *= adsr(int(dur * SR), 0.003, 0.03, 0.6, 0.04)
                mix_at(buf, lowpass(note, 2), beat * spb, 0.55)
        else:  # campaign: lighter funk groove
            add_kick(buf, base_beat + 0); add_kick(buf, base_beat + 1.5, 0.8); add_kick(buf, base_beat + 2.5, 0.9)
            add_snare(buf, base_beat + 1, 0.85); add_snare(buf, base_beat + 3, 0.9)
            add_snare(buf, base_beat + 3.75, 0.35)
            for i in range(8):
                add_hat(buf, base_beat + i * 0.5, 0.75 if i % 2 else 0.5, open_=(i == 7))
            for i in range(8):
                beat = base_beat + i * 0.5
                m = root + 12
                if i in (2, 5): m += 7
                if i in (3,): m += 12
                if i == 6: m += 10
                dur = spb * 0.42
                note = (osc(note_hz(m), dur, "tri") * 0.75 + osc(note_hz(m), dur, "square", 0.35) * 0.25)
                note *= adsr(int(dur * SR), 0.006, 0.05, 0.75, 0.06)
                mix_at(buf, lowpass(note, 2), beat * spb, 0.62)

    # --- chord pads / stabs (every chord change)
    chord_len = 8 if style == "campaign" else 4  # beats per chord
    n_changes = int(beats // chord_len)
    for ci in range(n_changes):
        chord = prog[ci % len(prog)]
        st = ci * chord_len * spb
        dur = chord_len * spb * 0.92
        for j, m in enumerate(chord[1:]):
            f = note_hz(m + 12)
            tone = osc(f, dur, "tri" if style == "campaign" else "saw", vib=0.003) * 0.16
            if style != "campaign":
                tone += osc(f * 1.005, dur, "square", 0.3) * 0.07
            tone *= gate(len(tone), dur * 0.7, 0.25)
            mix_at(buf, tone, st, 0.55)
        # arpeggio 16ths (battle/boss) or 8ths sparkle (campaign)
        step = 0.25 if style != "campaign" else 0.5
        nsteps = int(chord_len / step)
        arp_notes = [chord[1] + 24, chord[2] + 24, chord[3] + 24, chord[2] + 24, chord[3] + 24, chord[1] + 36]
        for s in range(nsteps):
            m = arp_notes[s % len(arp_notes)] + (12 if (style == "boss" and s % 4 == 3) else 0)
            d2 = spb * step * 0.8
            tone = osc(note_hz(m), d2, "square", 0.25) * env_ad(int(d2 * SR), 0.002, 0.12, 1.6) * 0.15
            mix_at(buf, tone, st + s * step * spb, 0.75 if s % 2 == 0 else 0.5)

    # --- melody (hand-written 4-bar phrases, repeated with variation)
    if style == "campaign":
        phrase = [(0, 76, .75), (.75, 79, .5), (1.25, 81, .75), (2.0, 79, .5), (2.5, 76, .5), (3.0, 74, .75), (3.75, 76, .25),
                  (4.0, 72, .75), (4.75, 76, .5), (5.25, 79, .75), (6.0, 76, .5), (6.5, 74, .5), (7.0, 72, .75),
                  (8.0, 69, .5), (8.5, 72, .5), (9.0, 76, .75), (9.75, 79, .5), (10.25, 81, .5), (10.75, 79, .25),
                  (11.0, 76, .75), (11.75, 79, .25), (12.0, 74, .75), (12.75, 76, .5), (13.25, 79, .75), (14.0, 76, .5),
                  (14.5, 74, .5), (15.0, 72, .75), (15.75, 74, .25)]
        phrase_len = 16
    else:
        phrase = [(0, 69, .5), (.5, 72, .5), (1.0, 74, .75), (1.75, 76, .25), (2.0, 74, .5), (2.5, 72, .5), (3.0, 69, .75),
                  (3.75, 67, .25), (4.0, 69, .5), (4.5, 72, .5), (5.0, 76, .75), (5.75, 74, .25), (6.0, 72, .5), (6.5, 74, .5),
                  (7.0, 76, .75), (7.75, 79, .25),
                  (8.0, 79, .5), (8.5, 76, .5), (9.0, 74, .75), (9.75, 72, .25), (10.0, 74, .5), (10.5, 76, .5), (11.0, 79, .75),
                  (11.75, 81, .25), (12.0, 79, .5), (12.5, 76, .5), (13.0, 74, .75), (13.75, 72, .25), (14.0, 74, .5), (14.5, 76, .5),
                  (15.0, 72, .75), (15.75, 69, .25)]
        phrase_len = 16
    repeats = max(1, int(math.ceil(beats / phrase_len)))
    for rep in range(repeats):
        for (bt, m, d) in phrase:
            beat = rep * phrase_len + bt
            if beat >= beats:
                continue
            if rep % 2 == 1 and style != "campaign":
                m = m + (12 if m < 76 else 0)  # lift on repeat
            dur = d * spb
            tone = (osc(note_hz(m), dur, "square", 0.35, vib=0.004) * 0.38 +
                    osc(note_hz(m), dur, "tri", vib=0.003) * 0.30)
            tone *= adsr(int(dur * SR), 0.008, 0.06, 0.62, 0.09)
            mix_at(buf, tone, beat * spb, 0.62)
            mix_at(buf, tone * 0.25, beat * spb + spb * 0.5, 0.28)  # echo

    # --- simple echo + fold the tail back onto the start for a seamless loop
    loop_n = int(beats * spb * SR)
    out = buf[:loop_n].copy()
    tail = buf[loop_n:loop_n + SR // 2]
    out[:len(tail)] += tail * 0.5
    # tiny fade at both ends to avoid clicks; loop remains tight
    f = int(0.006 * SR)
    out[:f] *= np.linspace(0, 1, f)
    out[-f:] *= np.linspace(1, 0, f)
    write_wav(name, out, 0.82)


def music_all():
    mk_track("music_campaign.wav", 104, 16, "campaign")
    mk_track("music_battle.wav", 138, 16, "battle")
    mk_track("music_boss.wav", 152, 16, "boss")


if __name__ == "__main__":
    sfx_all()
    music_all()
    print("audio done")
