#!/usr/bin/env python3
"""Synthesises the films' music: an original track, written here note by note.

    tools/music.py extract            # audio/extract.wav, the 12 s style sample

Nothing is sampled or downloaded: every sound is computed (drums from sines
and filtered noise, a plucked string by Karplus-Strong, a bell by FM, a pad
and a bass by additive synthesis), so the track is the project's own and
re-renders identically. 120 BPM in D major: a beat is 0.5 s, 15 frames at
30 fps, and a bar is 2 s, so a cut placed on a bar is on the frame.

Needs numpy and scipy.
"""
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


def master(mix, target_lufs=-15.0, ceiling_db=-1.0):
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
    return out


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


def main():
    piece = sys.argv[1] if len(sys.argv) > 1 else "extract"
    out = ROOT / "audio"
    out.mkdir(exist_ok=True)
    data = {"extract": extract}[piece]()
    write_wav(out / f"{piece}.wav", data)
    print(out / f"{piece}.wav", f"{len(data) / SR:.2f} s", f"{measure_lufs(data):.1f} LUFS")


if __name__ == "__main__":
    main()
