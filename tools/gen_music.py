"""Compose Under the Roots' original 88-second woodland miniature, offline.

Only synthesized oscillators and deterministic filtered noise are used. Voices
and rustle envelopes wrap across the loop, including their overlapping releases;
there is no endpoint fade/silence gap or runtime synthesis. Sparse soft plucks,
breathing flute phrases and occasional very quiet forest accents leave space
around the colony. Standard library only.
"""
from array import array
import argparse
import json
import math
from pathlib import Path
import random
import struct
import wave

RATE = 22050
SECONDS = 88.0
TARGET_RMS_DBFS = -23.0
TAU = math.tau


def frequency(note):
    return 440.0 * 2.0 ** ((note - 69) / 12.0)


def cosine_ramp(value):
    return 0.5 - 0.5 * math.cos(math.pi * max(0.0, min(1.0, value)))


def render(destination):
    count = round(RATE * SECONDS)
    samples = array('d', [0.0]) * count
    lead = array('d', [0.0]) * count
    rustle_envelope = array('d', [0.0]) * count
    rng = random.Random(639128)

    def pad(start, duration, midi, gain, part):
        hz = frequency(midi) * (1.0 + (-0.0002 if part % 2 else 0.0002))
        offset = round(start * RATE)
        phase = rng.uniform(0.0, TAU)
        for i in range(round(duration * RATE)):
            t = i / RATE
            envelope = cosine_ramp(t / 1.8) * cosine_ramp((duration - t) / 3.4)
            # Warm, restrained supporting voicings rather than a continuous drone.
            fundamental = TAU * hz * t
            sway = 0.93 + 0.07 * math.sin(TAU * t / duration + phase)
            tone = math.sin(fundamental + phase) + 0.045 * math.sin(2 * fundamental + phase)
            samples[(offset + i) % count] += tone * gain * envelope * sway

    def soft_pluck(start, midi, gain, duration=5.8):
        hz = frequency(midi)
        offset = round(start * RATE)
        for i in range(round(duration * RATE)):
            t = i / RATE
            # Damped harmonic strings with a rounded fingertip attack. Removing
            # the old high inharmonic mallet modes avoids a glassy repeated tick.
            attack = cosine_ramp(t / 0.13)
            release = cosine_ramp((duration - t) / 1.5)
            fundamental = TAU * hz * t
            tone = (math.sin(fundamental) * math.exp(-t / 2.2)
                    + 0.12 * math.sin(2.0 * fundamental) * math.exp(-t / 0.9)
                    + 0.025 * math.sin(3.0 * fundamental) * math.exp(-t / 0.48))
            lead[(offset + i) % count] += tone * gain * attack * release

    def breathing_flute(start, duration, midi, gain):
        hz = frequency(midi)
        offset = round(start * RATE)
        phase = rng.uniform(0.0, TAU)
        for i in range(round(duration * RATE)):
            t = i / RATE
            breath = cosine_ramp(t / 0.52) * cosine_ramp((duration - t) / 1.0)
            # Restrained vibrato begins after the onset, with a slow breath sway.
            vibrato = hz * 0.0014 / 4.8 * math.sin(TAU * 4.8 * t) * cosine_ramp(t / 0.8)
            fundamental = TAU * hz * t + phase + vibrato
            sway = 0.94 + 0.06 * math.sin(TAU * t / duration + phase)
            tone = math.sin(fundamental) + 0.085 * math.sin(2 * fundamental) + 0.009 * math.sin(3 * fundamental)
            lead[(offset + i) % count] += tone * gain * breath * sway

    def forest_accent(start, duration, hz, bend, gain):
        offset = round(start * RATE)
        for i in range(round(duration * RATE)):
            t = i / RATE
            fraction = t / duration
            envelope = math.sin(math.pi * fraction) ** 2
            # A single soft chirp/drop, far below the melody rather than an
            # ongoing bird track or bright, attention-grabbing whistle.
            phase = TAU * (hz * t + bend * t * t / (2 * duration))
            samples[(offset + i) % count] += math.sin(phase) * envelope * gain

    # Quiet open voicings leave real breathing space between changing beds.
    # The closing C-G bed wraps over the seam to meet the first F-C response.
    chord_plan = [(0.0, 9.0, (53, 60)), (11.0, 8.7, (50, 57)),
                  (22.0, 10.1, (48, 55)), (34.0, 7.8, (53, 60)),
                  (44.5, 9.5, (53, 60)), (56.0, 8.0, (50, 57)),
                  (66.0, 10.1, (55, 62)), (77.8, 12.8, (48, 55))]
    for start, duration, chord in chord_plan:
        for part, note in enumerate(chord):
            pad(start + part * 0.18, duration, note, 0.0060 if part == 0 else 0.0040, part)

    phrases = [
        [(0.90, 65), (6.10, 60), (11.10, 62)],
        [(0.50, 65), (7.40, 69), (15.70, 62)],
        [(1.20, 60), (9.50, 65), (16.80, 57)],
        [(0.70, 62), (7.90, 67), (20.10, 60)]
    ]
    for phrase, notes in enumerate(phrases):
        for n, (start, note) in enumerate(notes):
            # No regular every-bar strike: timing and velocity follow the phrase.
            human_time = rng.uniform(-0.065, 0.065)
            strength = (0.0165 if n == 0 else 0.0140) * rng.uniform(0.90, 1.06)
            soft_pluck(phrase * 22.0 + start + human_time, note, strength)

    for start, duration, note in [(4.4, 3.8, 67), (12.4, 4.3, 65),
                                   (25.2, 3.9, 69), (31.8, 4.8, 67), (37.9, 3.6, 65),
                                   (48.2, 4.2, 65), (58.2, 4.8, 62),
                                   (69.2, 3.9, 67), (75.4, 4.1, 65), (82.0, 4.9, 60)]:
        breathing_flute(start, duration, note, 0.0125 * rng.uniform(0.93, 1.04))

    for args in [(18.15, 0.17, 1130, 180, 0.00055),
                 (18.48, 0.20, 1270, -260, 0.00038),
                 (43.65, 0.20, 680, -210, 0.0007),
                 (64.25, 0.18, 1190, 160, 0.00048),
                 (64.58, 0.22, 1320, -230, 0.00034),
                 (80.25, 0.24, 620, -170, 0.0006)]:
        forest_accent(*args)

    # Diffuse, short room reflections make mono phrases feel spacious without
    # introducing a rhythmic echo, percussion track or continuous noise floor.
    taps = [(0, 1.0), (round(0.071 * RATE), 0.115),
            (round(0.137 * RATE), 0.070), (round(0.263 * RATE), 0.040)]
    for i in range(count):
        samples[i] += sum(lead[(i - delay) % count] * gain for delay, gain in taps)

    # Quiet occasional leaf movements, with no persistent hiss. Entirely
    # synthesized, and spaced around the musical breaths rather than every bar.
    for start, duration, strength in [(3.1, 4.0, 0.40), (17.7, 5.3, 0.80),
                                      (29.4, 3.6, 0.50), (42.8, 4.8, 0.35),
                                      (51.4, 3.9, 0.45), (61.8, 5.0, 0.85),
                                      (75.5, 4.5, 0.45), (85.8, 4.6, 0.55)]:
        length = round(duration * RATE)
        offset = round(start * RATE)
        for i in range(length):
            envelope = math.sin(math.pi * i / (length - 1)) ** 2
            rustle_envelope[(offset + i) % count] += envelope * strength
    noise = array('d', (rng.uniform(-1.0, 1.0) for _ in range(count)))
    fast = slow = 0.0
    # Warm the noise filters from their circular tail to avoid a startup jump.
    for value in noise[-4096:]:
        fast += 0.20 * (value - fast)
        slow += 0.014 * (value - slow)
    for i, value in enumerate(noise):
        fast += 0.20 * (value - fast)
        slow += 0.014 * (value - slow)
        samples[i] += (fast - slow) * 0.0012 * rustle_envelope[i]

    # Normalize perceived level, not only the loudest peak. Keep generous
    # headroom without compression, which would amplify the forest texture.
    mean = sum(samples) / count
    for i in range(count):
        samples[i] -= mean
    peak = max(abs(value) for value in samples)
    rms = math.sqrt(sum(value * value for value in samples) / count)
    gain = min(10 ** (TARGET_RMS_DBFS / 20.0) / rms, 0.44 / peak)
    pcm = array('h', (round(sample * gain * 32767) for sample in samples))
    if struct.pack('=h', 1) != struct.pack('<h', 1):
        pcm.byteswap()
    destination.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(destination), 'wb') as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(RATE)
        wav.writeframes(pcm.tobytes())
    return analyze(destination)


def analyze(path):
    with wave.open(str(path), 'rb') as wav:
        assert wav.getnchannels() == 1 and wav.getsampwidth() == 2 and wav.getframerate() == RATE
        pcm = array('h')
        pcm.frombytes(wav.readframes(wav.getnframes()))
        if struct.pack('=h', 1) != struct.pack('<h', 1):
            pcm.byteswap()
    values = [sample / 32768.0 for sample in pcm]
    count = len(values)
    peak = max(abs(sample) for sample in values)
    rms = math.sqrt(sum(sample * sample for sample in values) / count)
    rms_db = 20 * math.log10(rms)
    mean = sum(values) / count
    seam = values[0] - values[-1]
    adjacent = max(abs(a - b) for a, b in zip(values, values[1:]))
    local_step = max(abs(a - b) for segment in [values[-2048:], values[:2048]]
                     for a, b in zip(segment, segment[1:]))
    seam_slope_change = max(abs(seam - (values[-1] - values[-2])),
                            abs((values[1] - values[0]) - seam))
    edge_rms = math.sqrt(sum(v * v for v in values[-RATE:] + values[:RATE]) / (2 * RATE))
    half = count // 2
    covariance = sum(a * b for a, b in zip(values[:half], values[half:]))
    half_energy = math.sqrt(sum(v * v for v in values[:half]) * sum(v * v for v in values[half:]))
    half_correlation = covariance / half_energy
    assert count == round(RATE * SECONDS), 'Wrong loop duration'
    assert -24.0 < rms_db < -22.0, 'Loop missed its quiet perceived-level target'
    assert peak <= 10 ** (-6 / 20.0), 'Insufficient headroom'
    assert abs(mean) < 0.0001, 'DC offset'
    assert abs(seam) < local_step * 1.15 + 2 / 32768, 'Loop seam jumps relative to nearby samples'
    assert seam_slope_change < 0.012, 'Loop seam slope has a sharp discontinuity'
    assert adjacent < 0.065, 'Abrupt sample discontinuity'
    assert edge_rms > rms * 0.35, 'Loop boundary contains a silence/breath gap'
    assert abs(half_correlation) < 0.35, 'Second half is too similar to the first'
    assert path.stat().st_size < 4 * 1024 * 1024, 'Asset exceeds mobile budget'
    return {'seconds': count / RATE, 'sample_rate': RATE, 'channels': 1,
            'bytes': path.stat().st_size, 'peak_dbfs': round(20 * math.log10(peak), 2),
            'rms_dbfs': round(rms_db, 2), 'dc_offset': round(mean, 8),
            'seam_delta': round(abs(seam), 6), 'seam_slope_change': round(seam_slope_change, 6),
            'maximum_sample_step': round(adjacent, 6),
            'boundary_rms_dbfs': round(20 * math.log10(edge_rms), 2),
            'half_correlation': round(half_correlation, 4)}


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--check', action='store_true', help='Validate the existing WAV without regeneration')
    parser.add_argument('--output', type=Path,
                        default=Path(__file__).resolve().parents[1] / 'assets/audio/woodland_loop.wav')
    args = parser.parse_args()
    print(json.dumps(analyze(args.output) if args.check else render(args.output), indent=2))
