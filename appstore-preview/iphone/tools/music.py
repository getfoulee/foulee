#!/usr/bin/env python3
"""Synthesises the films' music: an original track, written here note by note.

    tools/music.py extract            # audio/extract.wav, the 12 s style sample
    tools/music.py bouge fr           # audio/bouge-fr.wav, the film « Bouge », 30 s
    tools/music.py bouge en           # its English cut: the miles' bells, not the kilometres'
    tools/music.py commence fr        # likewise « Commence » and « Progresse »

A film's track is its music and its sounds (a press, the wrist's tap, a
kilometre passed, the goal reached), placed on the cues the film itself
reads: assets/<film>.timing.js.

Nothing is sampled or downloaded: every sound is computed (drums from sines
and filtered noise, a plucked string by Karplus-Strong, a bell by FM, a pad
and a bass by additive synthesis), so the track is the project's own and
re-renders identically. 120 BPM in D major: a beat is 0.5 s, 15 frames at
30 fps, and a bar is 2 s, so a cut placed on a bar is on the frame.

Needs numpy and scipy.
"""
import json
import pathlib
import subprocess
import sys

import numpy as np
from scipy import ndimage, signal

SR = 48000
BPM = 120
BEAT = 60 / BPM
BAR = 4 * BEAT
SIXTEENTH = BEAT / 4
ROOT = pathlib.Path(__file__).resolve().parent.parent


def samples(seconds):
    return int(round(seconds * SR))


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def clock(seconds):
    return np.arange(samples(seconds)) / SR


def envelope(t, attack, release, total):
    """Linear attack, flat, then a raised-cosine release ending at `total`."""
    up = np.clip(t / max(attack, 1e-4), 0, 1)
    down = np.clip((total - t) / max(release, 1e-4), 0, 1)
    return up * (0.5 - 0.5 * np.cos(np.pi * down))


def lowpass(x, cutoff, order=2):
    return signal.sosfilt(signal.butter(order, cutoff, "low", fs=SR, output="sos"), x, axis=0)


def highpass(x, cutoff, order=2):
    return signal.sosfilt(signal.butter(order, cutoff, "high", fs=SR, output="sos"), x, axis=0)


def bandpass(x, low, high, order=2):
    return signal.sosfilt(signal.butter(order, [low, high], "band", fs=SR, output="sos"), x, axis=0)


class Bus:
    """A stereo buffer that sounds are placed on, in seconds."""

    def __init__(self, seconds):
        self.data = np.zeros((samples(seconds), 2))

    def add(self, sound, at, gain=1.0, pan=0.0):
        """`sound` is mono (panned, -1 left to 1 right) or stereo."""
        start = samples(at)
        if start >= len(self.data):
            return
        if sound.ndim == 1:
            angle = (pan + 1) * np.pi / 4
            sound = np.stack([sound * np.cos(angle), sound * np.sin(angle)], axis=1) * np.sqrt(2)
        sound = sound[: len(self.data) - start]
        self.data[start : start + len(sound)] += sound * gain


# ---------- Drums ----------


def kick():
    t = clock(0.42)
    frequency = 47 + 135 * np.exp(-t / 0.028)
    body = np.sin(2 * np.pi * np.cumsum(frequency) / SR) * np.exp(-t / 0.15)
    rng = np.random.default_rng(1)
    click = highpass(rng.standard_normal(len(t)), 2500) * np.exp(-t / 0.0025) * 0.22
    return np.tanh((body + click) * 1.6) / np.tanh(1.6) * envelope(t, 0.0005, 0.05, t[-1])


def clap(seed=2):
    t = clock(0.36)
    rng = np.random.default_rng(seed)
    bursts = sum(np.exp(-np.clip(t - d, 0, None) / 0.006) * (t >= d) for d in (0.0, 0.011, 0.023))
    shape = 0.55 * bursts + 0.9 * np.exp(-np.clip(t - 0.03, 0, None) / 0.075) * (t >= 0.03)
    stereo = np.stack([rng.standard_normal(len(t)), rng.standard_normal(len(t))], axis=1)
    noise = bandpass(stereo, 850, 5200) + 0.35 * highpass(stereo, 6000)
    thump = np.sin(2 * np.pi * 185 * t) * np.exp(-t / 0.045) * 0.5
    return noise * shape[:, None] * 0.6 + thump[:, None]


def hat(decay=0.022, seed=3):
    t = clock(decay * 7)
    rng = np.random.default_rng(seed)
    noise = highpass(rng.standard_normal(len(t)), 7200, 4)
    # A little metal under the noise: six detuned squares, as analogue hats do.
    metal = sum(signal.square(2 * np.pi * f * t) for f in (3170, 4010, 5230, 6130, 7610, 8890)) / 6
    return (noise * 0.8 + highpass(metal, 6500, 4) * 0.5) * np.exp(-t / decay) * envelope(t, 0.0004, 0.01, t[-1])


def shaker(seed=4):
    t = clock(0.09)
    rng = np.random.default_rng(seed)
    return bandpass(rng.standard_normal(len(t)), 4200, 9500) * np.clip(t / 0.012, 0, 1) * np.exp(-t / 0.028)


def snare(seed=5):
    t = clock(0.22)
    rng = np.random.default_rng(seed)
    noise = bandpass(rng.standard_normal(len(t)), 1200, 7500) * np.exp(-t / 0.055)
    tone = np.sin(2 * np.pi * (196 + 60 * np.exp(-t / 0.01)) * t) * np.exp(-t / 0.05)
    return noise * 0.7 + tone * 0.6


# ---------- Pitched instruments ----------


def additive_saw(frequency, t, cutoff, phase_seed):
    """A saw built from its harmonics, each one weighted by a low-pass whose
    cutoff may move in time: no aliasing, and a sweep without zipper noise."""
    rng = np.random.default_rng(phase_seed)
    out = np.zeros(len(t))
    top = np.max(cutoff) * 3.2
    harmonic = 1
    while harmonic * frequency < min(top, SR * 0.45):
        f = harmonic * frequency
        weight = 1 / harmonic / np.sqrt(1 + (f / cutoff) ** 4)
        out += weight * np.sin(2 * np.pi * f * t + rng.uniform(0, 2 * np.pi))
        harmonic += 1
    return out


def pad(notes, seconds, cutoff_from, cutoff_to, seed):
    """A chord of detuned saws, three voices a note spread left, centre, right."""
    t = clock(seconds)
    cutoff = cutoff_from * (cutoff_to / cutoff_from) ** (t / t[-1])
    out = np.zeros((len(t), 2))
    for index, note in enumerate(notes):
        for voice, (cents, pan) in enumerate(((-8, -0.8), (0, 0.0), (8, 0.8))):
            mono = additive_saw(hz(note + cents / 100), t, cutoff, seed * 100 + index * 10 + voice)
            angle = (pan + 1) * np.pi / 4
            out[:, 0] += mono * np.cos(angle)
            out[:, 1] += mono * np.sin(angle)
    return out / len(notes) * envelope(t, 0.07, 0.25, t[-1])[:, None]


def bass(note, seconds):
    t = clock(seconds)
    f = hz(note)
    cutoff = 260 + 1100 * np.exp(-t / 0.09)
    tone = additive_saw(f, t, cutoff, note) * 0.75 + np.sin(2 * np.pi * f * t) * 0.9
    return np.tanh(tone * 1.2) * envelope(t, 0.004, 0.035, t[-1])


def pluck(note, seconds, brightness=0.6, seed=0):
    """Karplus-Strong: a burst of noise in a tuned, damped delay line."""
    f = hz(note)
    length = samples(seconds)
    delay = SR / f - 0.5  # the two-tap average below delays by half a sample
    whole = int(np.floor(delay))
    frac = delay - whole
    rng = np.random.default_rng(seed + note)
    burst = np.zeros(length)
    burst[:whole] = lowpass(rng.uniform(-1, 1, whole + 64), 2000 + 10000 * brightness)[64:]
    loss = 0.9965 ** (f / 440) * 0.999
    feedback = np.zeros(whole + 3)
    feedback[0] = 1
    feedback[whole] = -loss * 0.5 * (1 - frac)
    feedback[whole + 1] = -loss * 0.5
    feedback[whole + 2] = -loss * 0.5 * frac
    string = signal.lfilter([1], feedback, burst)
    string = highpass(string, 110)
    t = np.arange(length) / SR
    return string * envelope(t, 0.0005, 0.06, t[-1]) / (np.max(np.abs(string)) + 1e-9)


def bell(note, seconds):
    """A mallet: a slightly bright sine, a struck partial two octaves up."""
    t = clock(seconds)
    phase = 2 * np.pi * hz(note) * t
    body = np.sin(phase + 1.7 * np.exp(-t / 0.2) * np.sin(phase))
    strike = np.sin(4 * phase * 1.003) * np.exp(-t / 0.07) * 0.55
    second = np.sin(2 * phase) * np.exp(-t / 0.22) * 0.22
    return (body + strike + second) * np.exp(-t / 0.42) * envelope(t, 0.002, 0.05, t[-1])


# ---------- Effects ----------


def riser(seconds, seed=7):
    t = clock(seconds)
    u = t / t[-1]
    rng = np.random.default_rng(seed)
    stereo = np.stack([rng.standard_normal(len(t)), rng.standard_normal(len(t))], axis=1)
    low, high = bandpass(stereo, 500, 2500), highpass(stereo, 5000)
    noise = (low * (1 - u)[:, None] + high * u[:, None]) * (u**2.2)[:, None]
    sweep = np.sin(2 * np.pi * np.cumsum(220 * 4**u) / SR) * u**3 * 0.25
    return (noise * 0.5 + sweep[:, None]) * envelope(t, 0.01, 0.012, t[-1])[:, None]


def crash(seed=8):
    t = clock(2.2)
    rng = np.random.default_rng(seed)
    stereo = np.stack([rng.standard_normal(len(t)), rng.standard_normal(len(t))], axis=1)
    return highpass(stereo, 3800, 3) * (np.exp(-t / 0.45) * 0.8 + np.exp(-t / 0.05) * 0.5)[:, None]


def boom():
    t = clock(1.4)
    frequency = 36 + 40 * np.exp(-t / 0.08)
    return np.tanh(np.sin(2 * np.pi * np.cumsum(frequency) / SR) * 1.8) * np.exp(-t / 0.42)


def ping_pong(bus, time, feedback=0.36, taps=6, gain=0.5):
    """Echoes of a bus, bouncing left and right and losing their highs."""
    out = np.zeros_like(bus)
    mono = bus.mean(axis=1)
    for tap in range(1, taps + 1):
        shift = samples(time * tap)
        if shift >= len(mono):
            break
        echo = lowpass(mono, max(900, 5200 * 0.78**tap)) * feedback ** (tap - 1) * gain
        side = tap % 2
        out[shift:, side] += echo[: len(mono) - shift] * 0.9
        out[shift:, 1 - side] += echo[: len(mono) - shift] * 0.25
    return out


def reverb(send, seconds=1.9, seed=11):
    """A room made of decaying noise: lows and highs die sooner than the middle."""
    t = clock(seconds)
    rng = np.random.default_rng(seed)
    response = np.zeros((len(t), 2))
    for channel in range(2):
        noise = rng.standard_normal(len(t))
        response[:, channel] = (
            bandpass(noise, 250, 2200) * np.exp(-t / (seconds / 5.2))
            + highpass(noise, 2200) * np.exp(-t / (seconds / 9)) * 0.7
        )
    response[: samples(0.012)] = 0  # pre-delay
    response /= np.sqrt(np.sum(response**2, axis=0))
    wet = np.stack([signal.fftconvolve(send[:, c], response[:, c])[: len(send)] for c in range(2)], axis=1)
    return highpass(wet, 280)


def sidechain(seconds, kicks, depth=0.62, recovery=0.24):
    """The gain the pad and the bass take while the kick sounds."""
    gain = np.ones(samples(seconds))
    curve = 1 - depth * (1 - np.clip(clock(recovery) / recovery, 0, 1) ** 1.6)
    for at in kicks:
        start = samples(at)
        end = min(start + len(curve), len(gain))
        gain[start:end] = np.minimum(gain[start:end], curve[: end - start])
    return ndimage.uniform_filter1d(gain, samples(0.004))[:, None]


def master(mix, target_lufs=-15.0, ceiling_db=-2.6):
    """High-pass, a touch of saturation, a look-ahead limiter, then the
    loudness asked for, measured as a player would (EBU R 128)."""
    mix = highpass(mix, 28)
    mix = mix + highpass(mix, 2600, 1) * 0.45  # an air shelf: about +3 dB above 2.6 kHz
    mix = mix / np.max(np.abs(mix)) * 0.9
    ceiling = 10 ** (ceiling_db / 20)
    gain = 1.0
    out = mix
    for _ in range(6):
        driven = np.tanh(mix * gain * 1.15) / 1.15
        peak = ndimage.maximum_filter1d(np.max(np.abs(driven), axis=1), samples(0.006))
        reduction = np.minimum(1.0, ceiling / np.maximum(peak, 1e-9))
        reduction = ndimage.uniform_filter1d(reduction, samples(0.004))
        out = driven * reduction[:, None]
        loudness = measure_lufs(out)
        if abs(loudness - target_lufs) < 0.15:
            break
        gain *= 10 ** ((target_lufs - loudness) / 20)
    # Between two samples the wave can rise above both: keep the true peak
    # under -1 dB, so that the AAC encoder has room.
    true_peak = np.max(np.abs(signal.resample_poly(out, 4, 1, axis=0)))
    return out * min(1.0, 10 ** (-1.0 / 20) / true_peak)


def write_wav(path, data):
    import wave

    pcm = (np.clip(data, -1, 1) * 32767).astype("<i2")
    with wave.open(str(path), "wb") as file:
        file.setnchannels(2)
        file.setsampwidth(2)
        file.setframerate(SR)
        file.writeframes(pcm.tobytes())


def measure_lufs(data):
    temp = ROOT / "cache" / "measure.wav"
    temp.parent.mkdir(exist_ok=True)
    write_wav(temp, data)
    report = subprocess.run(
        ["ffmpeg", "-hide_banner", "-nostats", "-i", str(temp), "-af", "ebur128=peak=true", "-f", "null", "-"],
        capture_output=True,
        text=True,
    ).stderr
    summary = report[report.rindex("Integrated loudness") :]
    return float(summary.split("I:")[1].split("LUFS")[0])


# ---------- The score ----------

# One chord a bar: its bass note and the pad's voicing (MIDI notes).
G = (31, (59, 62, 66, 69))  # Gmaj9
D = (38, (57, 62, 66, 69))  # D
A = (33, (57, 61, 64, 71))  # Aadd9
BM = (35, (59, 62, 66, 69))  # Bm7
D_OPEN = (38, (57, 62, 64, 69))  # Dadd9, for the intro and the last chord

# The hook, on an eighth-note grid: (eighth, MIDI note).
HOOK = [
    [(0, 78), (3, 81), (4, 83), (6, 81)],
    [(0, 78), (2, 76), (3, 74), (6, 69)],
    [(0, 76), (3, 78), (4, 81), (6, 83)],
    [(0, 86), (3, 83), (4, 81), (6, 78)],
]


def arpeggio(chord):
    """Sixteen plucked notes over a chord's tones, in threes against the beat."""
    tones = list(chord) + [chord[0] + 12, chord[1] + 12]
    order = [0, 2, 4, 1, 3, 5, 2, 4, 0, 3, 5, 1, 4, 2, 5, 3]
    return [tones[i] + 12 for i in order]


def extract():
    """Twelve seconds: a bar of intro, the four-bar groove, the last chord ringing."""
    seconds = 6 * BAR + 0.6
    drums, low, chords, plucks, bells, effects = (Bus(seconds) for _ in range(6))
    rng = np.random.default_rng(42)
    k, c, s = kick(), clap(), snare()
    closed, opened, shake = hat(), hat(0.085, 6), shaker()
    bars = [D_OPEN, G, D, A, BM]

    kicks = []
    for bar, (root, voicing) in enumerate(bars):
        start = bar * BAR
        intro = bar == 0
        last = bar == len(bars) - 1

        # Pad: the filter opens through the intro, then breathes with each bar.
        if intro:
            chords.add(pad(voicing, BAR, 420, 3600, bar), start, 0.5)
        else:
            chords.add(pad(voicing, BAR + 0.08, 2300, 4600, bar), start, 0.5)

        # Plucked arpeggio, quieter and darker in the intro.
        for step, note in enumerate(arpeggio(voicing)):
            accent = 1.0 if step % 3 == 0 else 0.62
            level = (0.34 + 0.4 * step / 16 if intro else 0.8) * accent * rng.uniform(0.92, 1.0)
            brightness = (0.2 + 0.6 * step / 16) if intro else 0.75 + 0.25 * (step % 3 == 0)
            plucks.add(pluck(note, 0.55, brightness, step), start + step * SIXTEENTH, level * 0.42, 0.35 if step % 2 else -0.35)

        if intro:
            effects.add(riser(BAR), start, 0.34)
            for step, level in ((13, 0.35), (14, 0.5), (15, 0.7)):
                drums.add(s, start + step * SIXTEENTH, level * 0.5)
            continue

        # Drums.
        for beat in range(4):
            kicks.append(start + beat * BEAT)
            drums.add(k, start + beat * BEAT, 0.95)
            if beat in (1, 3):
                drums.add(c, start + beat * BEAT, 0.72)
            drums.add(opened, start + beat * BEAT + BEAT / 2, 0.2, 0.25)
        for step in range(16):
            level = (0.42 if step % 4 == 2 else 0.24 if step % 2 == 0 else 0.13) * rng.uniform(0.85, 1.0)
            drums.add(closed, start + step * SIXTEENTH, level, 0.3)
            drums.add(shake, start + step * SIXTEENTH, (0.22 if step % 2 else 0.11) * rng.uniform(0.85, 1.0), -0.45)
        if last:
            for step, level in ((12, 0.3), (13, 0.4), (14, 0.55), (15, 0.75)):
                drums.add(s, start + step * SIXTEENTH, level * 0.55)
            effects.add(riser(BEAT * 2, 9), start + BEAT * 2, 0.26)

        # Bass: eighths on the root, an octave up on the fourth and the seventh.
        for eighth in range(8):
            note = root + 12 if eighth in (3, 6) else root
            low.add(bass(note, BEAT / 2 * 0.86), start + eighth * BEAT / 2, 0.8 if eighth % 2 else 0.68)

        # The hook.
        for eighth, note in HOOK[bar - 1]:
            bells.add(bell(note, 0.9), start + eighth * BEAT / 2, 0.36)

    # The last chord, left to ring.
    end = len(bars) * BAR
    kicks.append(end)
    root, voicing = D_OPEN
    drums.add(k, end, 0.95)
    drums.add(crash(), end, 0.2)
    effects.add(boom(), end, 0.55)
    low.add(bass(root, 1.6), end, 0.7)
    chords.add(pad(voicing, 2.4, 2800, 900, 9), end, 0.55)
    for note in (74, 81, 86):
        bells.add(bell(note, 2.2), end, 0.3)
    for step, note in enumerate((62, 69, 74, 78, 81, 86)):
        plucks.add(pluck(note, 2.0, 0.7, step), end + step * 0.028, 0.34, -0.5 + step * 0.2)

    duck = sidechain(seconds, kicks)
    pad_bus = lowpass(chords.data, 9000) * duck
    low_bus = low.data * (0.35 + 0.65 * duck)
    pluck_bus = plucks.data + ping_pong(plucks.data, BEAT * 0.75, gain=0.42)
    bell_bus = bells.data + ping_pong(bells.data, BEAT * 0.75, feedback=0.3, taps=4, gain=0.3)

    send = pad_bus * 0.35 + pluck_bus * 0.3 + bell_bus * 0.45 + drums.data * 0.07 + effects.data * 0.3
    mix = drums.data * 0.9 + low_bus * 0.5 + pad_bus * 0.5 + pluck_bus * 1.0 + bell_bus * 0.9 + effects.data * 0.7
    mix = mix + reverb(send) * 0.95

    # The tail fades with the last chord.
    t = np.arange(len(mix)) / SR
    mix *= np.clip((seconds - t) / 0.9, 0, 1)[:, None] ** 1.5
    return master(mix)


# ---------- Sounds of the app, for the films ----------


def press():
    """A finger on a button: a short falling blip over a soft thud."""
    t = clock(0.09)
    blip = np.sin(2 * np.pi * np.cumsum(1500 * np.exp(-t / 0.02) + 500) / SR) * np.exp(-t / 0.012)
    thud = np.sin(2 * np.pi * 150 * t) * np.exp(-t / 0.025)
    return (blip * 0.6 + thud) * envelope(t, 0.0005, 0.02, t[-1])


def wrist_tap():
    """The watch's tap on the wrist: two short, low knocks."""
    t = clock(0.28)
    out = np.zeros(len(t))
    for start, level in ((0.0, 1.0), (0.11, 0.8)):
        local = np.clip(t - start, 0, None)
        knock = np.sin(2 * np.pi * (95 + 70 * np.exp(-local / 0.012)) * local) * np.exp(-local / 0.03) * (t >= start)
        out += knock * level
    return np.tanh(out * 1.5)


def whoosh(seconds=0.7, rising=True, seed=21):
    t = clock(seconds)
    u = t / t[-1]
    if not rising:
        u = 1 - u
    rng = np.random.default_rng(seed)
    stereo = np.stack([rng.standard_normal(len(t)), rng.standard_normal(len(t))], axis=1)
    low, mid, high = bandpass(stereo, 250, 900), bandpass(stereo, 900, 3200), highpass(stereo, 3200)
    sweep = low * np.clip(1 - 2 * u, 0, 1)[:, None] + mid * (1 - np.abs(2 * u - 1))[:, None] + high * np.clip(2 * u - 1, 0, 1)[:, None]
    swell = np.sin(np.pi * t / t[-1]) ** 2
    return sweep * swell[:, None]


def chime(notes, gap=0.045, ring=1.4):
    """Bells one after the other: two for the wrist, five for the goal."""
    out = np.zeros(samples(gap * len(notes) + ring))
    for index, note in enumerate(notes):
        sound = bell(note, ring)
        start = samples(gap * index)
        out[start : start + len(sound)] += sound * (0.8 + 0.2 * index / max(len(notes) - 1, 1))
    return out


def shimmer(seconds=1.1, seed=23):
    t = clock(seconds)
    rng = np.random.default_rng(seed)
    stereo = np.stack([rng.standard_normal(len(t)), rng.standard_normal(len(t))], axis=1)
    grains = (rng.random(len(t)) > 0.9985).astype(float)
    sparkle = signal.fftconvolve(grains, np.exp(-clock(0.03) / 0.006))[: len(t)]
    return highpass(stereo, 7000, 3) * (sparkle * np.exp(-t / 0.45))[:, None]


def cues(film):
    """The cues the film reads, from assets/<film>.timing.js."""
    text = (ROOT / "assets" / f"{film}.timing.js").read_text()
    return json.loads(text[text.index("{", text.index(f"FouleeTiming.{film} =")) : text.rindex("}") + 1])


# ---------- A film's score ----------

# The drums of a bar: (kick beats, clap level, hat level, shaker level).
DRUMS = {
    "none": ((), 0.0, 0.0, 0.0),
    "pulse": ((0,), 0.0, 0.5, 0.0),
    "walk": ((0, 2), 0.42, 0.7, 0.8),
    "run": ((0, 1, 2, 3), 0.72, 1.0, 1.0),
    "outro": ((0, 1, 2, 3), 0.5, 0.75, 0.6),
}


def score(bars, seconds):
    """Plays `bars`, a list of dicts (chord, drums, bass, pluck, pad, hook,
    build, hit), and returns the buses and the kicks' times."""
    drums, low, chords, plucks, bells, effects = (Bus(seconds) for _ in range(6))
    rng = np.random.default_rng(42)
    k, c, s = kick(), clap(), snare()
    closed, opened, shake = hat(), hat(0.085, 6), shaker()
    kicks = []
    for index, bar in enumerate(bars):
        start = index * BAR
        root, voicing = bar["chord"]
        hold = bar.get("hold", BAR + 0.08)

        if bar.get("pad"):
            low_cut, high_cut = bar["pad"]
            chords.add(pad(voicing, hold, low_cut, high_cut, index), start, 0.5)

        level = bar.get("pluck", 0.0)
        if level:
            rise = bar.get("pluck_rise", 0.0)
            for step, note in enumerate(arpeggio(voicing)):
                accent = 1.0 if step % 3 == 0 else 0.62
                gain = (level + rise * step / 16) * accent * rng.uniform(0.92, 1.0)
                brightness = min(1.0, bar.get("bright", 0.75) + 0.25 * (step % 3 == 0))
                plucks.add(pluck(note, 0.55, brightness, step), start + step * SIXTEENTH, gain * 0.42, 0.35 if step % 2 else -0.35)

        beats, clap_level, hat_level, shaker_level = DRUMS[bar.get("drums", "none")]
        for beat in beats:
            kicks.append(start + beat * BEAT)
            drums.add(k, start + beat * BEAT, 0.95)
        if clap_level:
            for beat in (1, 3):
                drums.add(c, start + beat * BEAT, clap_level)
        if hat_level:
            for beat in range(4):
                drums.add(opened, start + beat * BEAT + BEAT / 2, 0.2 * hat_level, 0.25)
            for step in range(16):
                gain = (0.42 if step % 4 == 2 else 0.24 if step % 2 == 0 else 0.13) * rng.uniform(0.85, 1.0)
                drums.add(closed, start + step * SIXTEENTH, gain * hat_level, 0.3)
        if shaker_level:
            for step in range(16):
                gain = (0.22 if step % 2 else 0.11) * rng.uniform(0.85, 1.0)
                drums.add(shake, start + step * SIXTEENTH, gain * shaker_level, -0.45)

        build = bar.get("build")
        if build == "roll":  # a whole bar of snare, louder and louder, under a riser
            for step in range(16):
                drums.add(s, start + step * SIXTEENTH, (0.12 + 0.5 * (step / 15) ** 1.6) * (1.0 if step % 2 == 0 or step > 9 else 0.6))
            effects.add(riser(BAR, 9 + index), start, 0.36)
        elif build == "fill":  # the last beat
            for step, gain in ((12, 0.3), (13, 0.4), (14, 0.55), (15, 0.75)):
                drums.add(s, start + step * SIXTEENTH, gain * 0.55)
            effects.add(riser(BEAT * 2, 9 + index), start + BEAT * 2, 0.26)
        elif build == "rise":  # a riser alone, and three snares into the next bar
            effects.add(riser(BAR, 9 + index), start, 0.34)
            for step, gain in ((13, 0.35), (14, 0.5), (15, 0.7)):
                drums.add(s, start + step * SIXTEENTH, gain * 0.5)

        style = bar.get("bass")
        if style == "eighths":
            for eighth in range(8):
                note = root + 12 if eighth in (3, 6) else root
                low.add(bass(note, BEAT / 2 * 0.86), start + eighth * BEAT / 2, 0.8 if eighth % 2 else 0.68)
        elif style == "quarters":
            for beat in range(4):
                low.add(bass(root + 12 if beat == 3 else root, BEAT * 0.7), start + beat * BEAT, 0.74)
        elif style == "long":
            low.add(bass(root, hold * 0.8), start, 0.7)

        hook = bar.get("hook")
        if hook is not None:
            for eighth, note in HOOK[hook]:
                bells.add(bell(note, 0.9), start + eighth * BEAT / 2, 0.36 * bar.get("hook_level", 1.0))

        if bar.get("hit"):  # a downbeat that lands: kick, crash, a low boom, the chord struck
            if not beats:
                kicks.append(start)
                drums.add(k, start, 0.95)
            drums.add(crash(index), start, 0.2)
            effects.add(boom(), start, 0.5)
            for step, note in enumerate((voicing[0] + 5, voicing[1] + 12, voicing[2] + 12, voicing[3] + 12)):
                plucks.add(pluck(note, 2.0, 0.7, step), start + step * 0.028, 0.32, -0.5 + step * 0.3)
            for note in (voicing[1] + 12, voicing[3] + 12):
                bells.add(bell(note, 2.2), start, 0.28)
    return {"drums": drums, "low": low, "chords": chords, "plucks": plucks, "bells": bells, "effects": effects}, kicks


def bouge(locale):
    """« Bouge »: fifteen bars. An intro on the home and the wrist, a walking
    groove on the map, a held breath while the watch tells the run, the full
    groove for the run, a hit when the outing stops, and an outro on the summary."""
    cue = cues("bouge")
    seconds = cue["duration"]
    bars = [
        {"chord": D_OPEN, "pad": (380, 1500), "pluck": 0.2, "pluck_rise": 0.2, "bright": 0.2},
        {"chord": A, "pad": (900, 3400), "pluck": 0.38, "pluck_rise": 0.36, "bright": 0.45, "build": "rise"},
        {"chord": G, "pad": (1900, 3600), "pluck": 0.8, "drums": "walk", "bass": "quarters"},
        {"chord": D, "pad": (1900, 3600), "pluck": 0.8, "drums": "walk", "bass": "quarters", "hook": 1, "hook_level": 0.7},
        {"chord": A, "pad": (1900, 3800), "pluck": 0.8, "drums": "walk", "bass": "quarters", "hook": 2, "hook_level": 0.7},
        {"chord": BM, "pad": (1500, 2400), "pluck": 0.34, "bright": 0.4, "drums": "pulse", "bass": "long"},
        {"chord": A, "pad": (1200, 4200), "pluck": 0.3, "pluck_rise": 0.5, "bright": 0.5, "build": "roll", "bass": "long"},
        {"chord": G, "pad": (2300, 4600), "pluck": 0.8, "drums": "run", "bass": "eighths", "hook": 0, "hit": True},
        {"chord": D, "pad": (2300, 4600), "pluck": 0.8, "drums": "run", "bass": "eighths", "hook": 1},
        {"chord": A, "pad": (2300, 4600), "pluck": 0.8, "drums": "run", "bass": "eighths", "hook": 2},
        {"chord": BM, "pad": (2300, 4600), "pluck": 0.8, "drums": "run", "bass": "eighths", "hook": 3, "build": "fill"},
        {"chord": G, "pad": (2600, 1200), "pluck": 0.3, "bright": 0.45, "bass": "long", "hit": True},
        {"chord": D, "pad": (2000, 3800), "pluck": 0.7, "drums": "outro", "bass": "eighths", "hook": 0, "hook_level": 0.8},
        {"chord": A, "pad": (2000, 3800), "pluck": 0.7, "drums": "outro", "bass": "eighths", "hook": 2, "hook_level": 0.8, "build": "fill"},
        {"chord": D_OPEN, "pad": (2800, 900), "hold": 2.0, "bass": "long", "hit": True},
    ]
    buses, kicks = score(bars, seconds)

    # The app's sounds, on the film's cues.
    sounds = Bus(seconds)
    sounds.add(press(), cue["tap"], 0.5)
    sounds.add(wrist_tap(), cue["wrist"], 0.55)
    sounds.add(chime((81, 86)), cue["wrist"] + 0.05, 0.3)
    sounds.add(whoosh(0.8, True, 21), cue["map"] - 0.35, 0.34)
    for index, at in enumerate(cue["marks"][locale]):  # a kilometre passed, or a mile
        sounds.add(chime((90,), ring=0.7), at, 0.34, 0.2 if index % 2 else -0.2)
    sounds.add(whoosh(0.6, False, 22), cue["watch"] - 0.05, 0.22)
    sounds.add(wrist_tap(), cue["change"], 0.7)
    sounds.add(chime((86, 93)), cue["change"] + 0.06, 0.42)
    sounds.add(whoosh(0.6, True, 24), cue["run"][0] - 0.7, 0.2)
    sounds.add(chime((74, 78, 81, 86, 90), gap=0.05, ring=1.8), cue["goal"], 0.46)
    sounds.add(shimmer(), cue["goal"], 0.5)
    sounds.add(chime((93,), ring=0.9), cue["run"][1], 0.3)
    sounds.add(whoosh(0.9, True, 25), cue["summary"] - 0.15, 0.3)
    sounds.add(whoosh(0.7, False, 26), cue["scroll"], 0.14)

    return mixdown(buses, kicks, sounds, seconds)


def mixdown(buses, kicks, sounds, seconds):
    """A film's buses and sounds to its master: the pad and the bass duck
    under the kick, echoes and a room, then the loudness the films share."""
    duck = sidechain(seconds, kicks)
    pad_bus = lowpass(buses["chords"].data, 9000) * duck
    low_bus = buses["low"].data * (0.35 + 0.65 * duck)
    pluck_bus = buses["plucks"].data + ping_pong(buses["plucks"].data, BEAT * 0.75, gain=0.42)
    bell_bus = buses["bells"].data + ping_pong(buses["bells"].data, BEAT * 0.75, feedback=0.3, taps=4, gain=0.3)
    sound_bus = sounds.data + ping_pong(sounds.data, BEAT * 0.75, feedback=0.25, taps=3, gain=0.18)
    drum_bus, effect_bus = buses["drums"].data, buses["effects"].data

    send = pad_bus * 0.35 + pluck_bus * 0.3 + bell_bus * 0.45 + drum_bus * 0.07 + effect_bus * 0.3 + sound_bus * 0.4
    mix = drum_bus * 0.9 + low_bus * 0.5 + pad_bus * 0.5 + pluck_bus * 1.0 + bell_bus * 0.9 + effect_bus * 0.7 + sound_bus * 1.0
    mix = mix + reverb(send) * 0.95

    # The last chord rings, then the film ends in silence.
    t = np.arange(len(mix)) / SR
    mix *= np.clip((seconds - 0.25 - t) / 1.2, 0, 1)[:, None] ** 1.4
    return master(mix)


def progresse(locale):
    """« Progresse »: a light pulse on the Home Screen and the wrist, the
    walking groove for the Bilan, the full groove while the week is shared,
    a hit for the last card, and the same ending as the two other films."""
    cue = cues("progresse")
    seconds = cue["duration"]
    bars = [
        {"chord": D_OPEN, "pad": (700, 2200), "pluck": 0.42, "bright": 0.4, "drums": "pulse", "hook": 0, "hook_level": 0.55},
        {"chord": A, "pad": (1000, 3400), "pluck": 0.46, "pluck_rise": 0.3, "bright": 0.5, "drums": "pulse", "bass": "long", "build": "rise"},
        {"chord": G, "pad": (1900, 3600), "pluck": 0.8, "drums": "walk", "bass": "quarters", "hook": 0, "hook_level": 0.7, "hit": True},
        {"chord": D, "pad": (1900, 3600), "pluck": 0.8, "drums": "walk", "bass": "quarters", "hook": 1, "hook_level": 0.7},
        {"chord": A, "pad": (1900, 3800), "pluck": 0.8, "drums": "walk", "bass": "quarters", "hook": 2, "hook_level": 0.7},
        {"chord": BM, "pad": (1900, 3800), "pluck": 0.8, "drums": "walk", "bass": "quarters", "hook": 3, "hook_level": 0.7, "build": "fill"},
        {"chord": G, "pad": (2300, 4600), "pluck": 0.8, "drums": "run", "bass": "eighths", "hook": 0, "hit": True},
        {"chord": D, "pad": (2300, 4600), "pluck": 0.8, "drums": "run", "bass": "eighths", "hook": 1, "build": "fill"},
        {"chord": A, "pad": (2300, 4600), "pluck": 0.8, "drums": "run", "bass": "eighths", "hook": 2, "hit": True},
        {"chord": BM, "pad": (2300, 4600), "pluck": 0.8, "drums": "run", "bass": "eighths", "hook": 3},
        {"chord": G, "pad": (2300, 4600), "pluck": 0.8, "drums": "run", "bass": "eighths", "hook": 0, "build": "fill"},
        {"chord": D, "pad": (2600, 1400), "pluck": 0.34, "bright": 0.45, "bass": "long", "hit": True},
        {"chord": A, "pad": (2000, 3800), "pluck": 0.7, "drums": "outro", "bass": "eighths", "hook": 2, "hook_level": 0.8},
        {"chord": G, "pad": (2000, 3800), "pluck": 0.7, "drums": "outro", "bass": "eighths", "hook": 0, "hook_level": 0.8, "build": "fill"},
        {"chord": D_OPEN, "pad": (2800, 900), "hold": 2.0, "bass": "long", "hit": True},
    ]
    buses, kicks = score(bars, seconds)

    sounds = Bus(seconds)
    sounds.add(whoosh(0.8, True, 31), cue["watch"] - 0.1, 0.24)
    for at in (cue["open"], cue["week"], cue["share"], cue["format"], cue["send"], cue["like"]):
        sounds.add(press(), at, 0.5)
    sounds.add(whoosh(0.6, True, 32), cue["open"] + 0.05, 0.28)
    sounds.add(whoosh(0.7, True, 33), cue["week"] + 0.1, 0.2)
    sounds.add(whoosh(0.9, False, 34), cue["scroll"], 0.14)
    sounds.add(whoosh(0.7, True, 35), cue["share"] + 0.1, 0.2)
    sounds.add(chime((86,), ring=0.6), cue["format"] + 0.06, 0.22)
    sounds.add(whoosh(0.7, True, 36), cue["story"] - 0.2, 0.26)
    sounds.add(chime((81, 86, 90), ring=1.4), cue["story"] + 0.05, 0.36)
    sounds.add(chime((93, 98), gap=0.07, ring=0.9), cue["like"] + 0.05, 0.32)
    sounds.add(shimmer(0.8, 37), cue["like"] + 0.05, 0.3)
    sounds.add(whoosh(0.9, True, 38), cue["end"] - 0.5, 0.3)
    sounds.add(chime((86,), ring=0.8), cue["end"] + 2.0, 0.26)
    return mixdown(buses, kicks, sounds, seconds)


def commence(locale):
    """« Commence »: a chord for the title, a pulse for the cover, the walking
    groove through the setup, a lighter groove on the home, the full groove
    for the eighteen sports, and the same ending as the two other films."""
    cue = cues("commence")
    seconds = cue["duration"]
    bars = [
        {"chord": D_OPEN, "pad": (500, 2400), "pluck": 0.3, "pluck_rise": 0.2, "bright": 0.3, "bass": "long", "hit": True},
        {"chord": A, "pad": (900, 3400), "pluck": 0.42, "pluck_rise": 0.3, "bright": 0.45, "drums": "pulse", "bass": "long", "build": "fill"},
        {"chord": G, "pad": (1900, 3600), "pluck": 0.8, "drums": "walk", "bass": "quarters", "hook": 0, "hook_level": 0.7, "hit": True},
        {"chord": D, "pad": (1900, 3600), "pluck": 0.8, "drums": "walk", "bass": "quarters", "hook": 1, "hook_level": 0.7},
        {"chord": A, "pad": (1900, 3800), "pluck": 0.8, "drums": "walk", "bass": "quarters", "hook": 2, "hook_level": 0.7, "build": "fill"},
        {"chord": BM, "pad": (2000, 3800), "pluck": 0.74, "drums": "outro", "bass": "eighths", "hook": 3, "hook_level": 0.8, "hit": True},
        {"chord": G, "pad": (2000, 3800), "pluck": 0.74, "drums": "outro", "bass": "eighths", "hook": 0, "hook_level": 0.8},
        {"chord": A, "pad": (2000, 4000), "pluck": 0.74, "drums": "outro", "bass": "eighths", "hook": 2, "hook_level": 0.8, "build": "fill"},
        {"chord": G, "pad": (2300, 4600), "pluck": 0.8, "drums": "run", "bass": "eighths", "hook": 0, "build": "fill"},
        {"chord": D, "pad": (2300, 4600), "pluck": 0.8, "drums": "run", "bass": "eighths", "hook": 1, "hit": True},
        {"chord": A, "pad": (2300, 4600), "pluck": 0.8, "drums": "run", "bass": "eighths", "hook": 2},
        {"chord": BM, "pad": (2300, 4600), "pluck": 0.8, "drums": "run", "bass": "eighths", "hook": 3, "build": "fill"},
        {"chord": G, "pad": (2000, 3800), "pluck": 0.7, "drums": "outro", "bass": "eighths", "hook": 0, "hook_level": 0.8, "hit": True},
        {"chord": A, "pad": (2000, 3800), "pluck": 0.7, "drums": "outro", "bass": "eighths", "hook": 2, "hook_level": 0.8, "build": "fill"},
        {"chord": D_OPEN, "pad": (2800, 900), "hold": 2.0, "bass": "long", "hit": True},
    ]
    buses, kicks = score(bars, seconds)

    sounds = Bus(seconds)
    sounds.add(whoosh(0.8, True, 41), cue["phone"] - 0.45, 0.28)
    for at in (cue["begin"], cue["pick"], cue["next"], cue["goal"], cue["allow"], cue["sport"], cue["final"]):
        sounds.add(press(), at, 0.5)
    sounds.add(chime((81,), ring=0.5), cue["pick"] + 0.05, 0.2)
    start, end = cue["slide"]
    for share, note in ((0.4, 78), (0.9, 81)):  # the slider passes 25, then 30 minutes
        sounds.add(chime((note,), ring=0.4), start + (end - start) * share, 0.2)
    for index, note in enumerate((86, 90)):  # the two permissions, asked
        sounds.add(chime((note,), ring=0.7), cue["allow"] + 0.3 + index * 0.22, 0.26)
    sounds.add(whoosh(0.6, True, 42), cue["home"] - 0.3, 0.24)
    sounds.add(whoosh(0.7, True, 43), cue["sport"] + 0.1, 0.2)
    sounds.add(whoosh(0.9, True, 44), cue["wall"] - 0.45, 0.32)
    sounds.add(whoosh(0.8, False, 45), cue["back"] - 0.3, 0.26)
    for at in cue["pulse"]:
        sounds.add(chime((74, 81), gap=0.06, ring=0.8), at, 0.22)
    return mixdown(buses, kicks, sounds, seconds)


def reddit(locale):
    """The Reddit cut: twenty-one bars. A quiet start under the story, the
    walking groove from the first picture of the app, a held breath while the
    watch tells the run, the full groove from the goal, a hit for the last card."""
    cue = cues("reddit")
    seconds = cue["duration"]
    walk = {"pad": (1900, 3700), "pluck": 0.8, "drums": "walk", "bass": "quarters", "hook_level": 0.7}
    run = {"pad": (2300, 4600), "pluck": 0.8, "drums": "run", "bass": "eighths"}
    outro = {"pad": (2000, 3800), "pluck": 0.7, "drums": "outro", "bass": "eighths", "hook_level": 0.8}
    bars = [
        {"chord": D_OPEN, "pad": (500, 1900), "pluck": 0.3, "pluck_rise": 0.1, "bright": 0.3, "bass": "long"},
        {"chord": A, "pad": (800, 2400), "pluck": 0.38, "pluck_rise": 0.1, "bright": 0.35, "drums": "pulse", "bass": "long"},
        {"chord": BM, "pad": (1000, 2800), "pluck": 0.42, "pluck_rise": 0.2, "bright": 0.45, "drums": "pulse", "bass": "long", "build": "rise"},
        {"chord": G, "pad": (1700, 3200), "pluck": 0.6, "bright": 0.6, "drums": "pulse", "bass": "long", "hook": 0, "hook_level": 0.6, "hit": True},
        {"chord": D, "pad": (1700, 3200), "pluck": 0.6, "bright": 0.6, "drums": "pulse", "bass": "long", "hook": 1, "hook_level": 0.6},
        {"chord": A, "pad": (1500, 4200), "pluck": 0.5, "pluck_rise": 0.3, "bright": 0.55, "drums": "pulse", "bass": "long", "build": "rise"},
        {"chord": G, "hook": 0, "hit": True, **walk},
        {"chord": D, "hook": 1, **walk},
        {"chord": A, "hook": 2, **walk},
        {"chord": BM, "hook": 3, "build": "fill", **walk},
        {"chord": G, "hook": 0, **walk},
        {"chord": D, "hook": 1, **walk},
        {"chord": BM, "pad": (1500, 2400), "pluck": 0.34, "bright": 0.4, "drums": "pulse", "bass": "long"},
        {"chord": A, "pad": (1200, 4200), "pluck": 0.3, "pluck_rise": 0.5, "bright": 0.5, "bass": "long", "build": "roll"},
        {"chord": G, "hook": 0, "hit": True, **run},
        {"chord": D, "hook": 1, **run},
        {"chord": A, "hook": 2, **run},
        {"chord": BM, "hook": 3, "build": "fill", **run},
        {"chord": G, "hook": 0, "hit": True, **outro},
        {"chord": A, "hook": 2, "build": "fill", **outro},
        {"chord": D_OPEN, "pad": (2800, 900), "hold": 2.0, "bass": "long", "hit": True},
    ]
    buses, kicks = score(bars, seconds)

    sounds = Bus(seconds)
    sounds.add(whoosh(0.6, True, 51), cue["run"] - 0.3, 0.16)
    for at, note in zip(cue["figures"], (81, 86, 90)):
        sounds.add(chime((note,), ring=0.9), at, 0.34)
    sounds.add(whoosh(0.7, True, 52), cue["app"] - 0.3, 0.2)
    for index, (at, *_) in enumerate(cue["cuts"]):
        sounds.add(whoosh(0.5, True, 53 + index), at - 0.3, 0.16)
    # The app's own sounds, where the pieces of the films put them.
    for at, name, start, stop in cue["cuts"]:
        own = cues(name)
        def add(sound, moment, gain):
            if start <= moment < stop:
                sounds.add(sound, at + moment - start, gain)
        if name == "bouge":
            add(wrist_tap(), own["wrist"], 0.55)
            add(wrist_tap(), own["change"], 0.7)
            add(chime((86, 93)), own["change"] + 0.06, 0.42)
            add(chime((74, 78, 81, 86, 90), gap=0.05, ring=1.8), own["goal"], 0.46)
            add(shimmer(), own["goal"], 0.5)
    sounds.add(chime((86,), ring=0.8), cue["end"] + 1.0, 0.26)
    return mixdown(buses, kicks, sounds, seconds)


FILMS = {"commence": commence, "bouge": bouge, "progresse": progresse, "reddit": reddit}


def main():
    piece = sys.argv[1] if len(sys.argv) > 1 else "extract"
    out = ROOT / "audio"
    out.mkdir(exist_ok=True)
    if piece == "extract":
        name, data = "extract", extract()
    else:
        locale = sys.argv[2] if len(sys.argv) > 2 else "fr"
        name, data = f"{piece}-{locale}", FILMS[piece](locale)
    write_wav(out / f"{name}.wav", data)
    print(out / f"{name}.wav", f"{len(data) / SR:.2f} s", f"{measure_lufs(data):.1f} LUFS")


if __name__ == "__main__":
    main()
