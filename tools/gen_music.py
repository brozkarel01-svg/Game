"""Render Under the Roots' two original, explicitly scored chiptune miniatures.

The score is authored below: no random melody/chords or external recordings.
Muted pulse, triangle, pluck and noise voices are synthesized offline using only
Python's standard library. Releases and quiet echoes wrap around each loop.
"""
from array import array
import argparse
from functools import lru_cache
import hashlib
import json
import math
from pathlib import Path
import random
import struct
import wave

RATE = 22050
BARS = 32
TABLE_SIZE = 2048
TRACKS = {
    'woodland': {'file': 'woodland_loop.wav', 'bpm': 96, 'rms_dbfs': -23.0},
    'combat': {'file': 'combat_loop.wav', 'bpm': 128, 'rms_dbfs': -22.0},
}
# Each voicing lasts two bars. Dorian's B-natural gives the home theme its
# hopeful colour; the closing A dominant in combat turns back towards D minor.
CHORDS = {
    'Dm': (50, 57, 60, 64), 'G': (43, 55, 59, 64),
    'C': (48, 55, 59, 64), 'Bb': (46, 53, 57, 62),
    'Am': (45, 57, 60, 64), 'Em': (52, 59, 62, 67),
    'Asus': (45, 57, 62, 64), 'A7': (45, 55, 61, 64),
}
HARMONY = {
    'woodland': ('Dm', 'G', 'Dm', 'C', 'Bb', 'C', 'G', 'Am',
                 'Dm', 'Em', 'Bb', 'G', 'Dm', 'G', 'Dm', 'Asus'),
    'combat': ('Dm', 'Bb', 'G', 'A7', 'Dm', 'C', 'Bb', 'A7',
               'Bb', 'C', 'G', 'A7', 'Dm', 'Bb', 'G', 'A7'),
}
# (beat within a four-bar phrase, MIDI pitch, held beats). The five-note call
# D-A-C-B-F is heard at the opening and return; answers and the middle sections
# are written individually, leaving space rather than continuously arpeggiating.
HOME_CALL = [(0, 62, 1.25), (1.5, 69, .4), (2, 72, 1.75),
             (4.5, 71, 1.25), (6, 65, 1.65)]
HOME_SCORE = [
    HOME_CALL + [(8.5, 64, 1.1), (10, 67, .65), (11, 69, 1.25), (13, 67, .65), (14, 62, 1.6)],
    HOME_CALL + [(8, 64, 1.25), (9.5, 67, .4), (10, 71, 1.7), (12.5, 69, .8), (14, 67, 1.65)],
    [(0, 69, 1.5), (2, 65, 1.5), (4, 62, 2.25), (7, 65, .65),
     (8, 67, 1.5), (10, 71, .7), (11, 72, 1.5), (13, 76, .7), (14, 74, 1.65)],
    [(0, 71, 2.5), (3, 69, .7), (4, 67, 1.6), (6, 64, 1.6),
     (8.5, 64, .8), (10, 69, 1.25), (11.5, 67, .75), (13, 64, 1.7)],
    [(0, 62, 2.3), (3, 57, 1.5), (5, 60, 1.4), (7, 59, .65),
     (9, 64, 1.7), (12, 67, 1.4), (14, 62, 1.7)],
    [(0, 65, 1.25), (1.5, 69, .7), (3, 74, 2.1), (6, 72, 1.5),
     (8, 71, 1.6), (10, 69, .65), (11, 67, 1.3), (13, 64, 2.3)],
    HOME_CALL + [(8.5, 64, 1.1), (10, 67, .65), (11, 69, 1.25), (13, 71, .65), (14, 74, 1.5)],
    [(0, 72, 1.25), (1.5, 69, .7), (3, 65, 1.3), (5, 64, .7), (6, 62, 1.5),
     (8, 64, 1.3), (10, 62, 1.3), (12, 57, 2.2), (15, 60, .65)],
]
# The combat call preserves the same contour in quicker, punctuated gestures.
# The flattened B and C-sharp cadence belong to the changing harmony, rather
# than pitches selected randomly from a scale.
BATTLE_CALL = [(0, 62, .65), (1, 69, .4), (1.5, 72, 1.05),
               (3, 71, .65), (4, 65, 1.5)]
COMBAT_SCORE = [
    BATTLE_CALL + [(6, 64, .65), (7, 62, .65), (8, 65, 1.25), (10, 69, .65),
                   (11, 74, 1.25), (13, 72, .65), (14, 69, 1.5)],
    [(0, 67, .65), (1, 71, .4), (1.5, 74, 1.05), (3, 72, .65), (4, 69, 1.5),
     (6, 67, .65), (7, 64, .65), (8, 61, 1.25), (10, 64, .65), (11, 67, 1.25),
     (13, 69, .65), (14, 61, 1.4), (15.5, 64, .3)],
    BATTLE_CALL + [(6, 64, .65), (7, 62, .65), (8, 64, 1.25), (10, 67, .65),
                   (11, 72, 1.25), (13, 71, .65), (14, 67, 1.4)],
    [(0, 69, 1.5), (2, 65, .65), (3, 62, .65), (4, 65, 1.25), (6, 69, 1.5),
     (8, 73, 1.5), (10, 69, .65), (11, 67, .65), (12, 64, 1.25), (14, 61, 1.5)],
    [(0, 74, 2.4), (3, 72, .65), (4, 69, 2.3), (7, 65, .65),
     (8, 67, 2.3), (11, 71, .65), (12, 72, 1.5), (14, 76, 1.5)],
    [(0, 74, 1.5), (2, 71, .65), (3, 67, .65), (4, 69, 2.3), (7, 67, .65),
     (8, 64, 1.5), (10, 67, .65), (11, 69, .65), (12, 73, 1.5), (14, 76, 1.5)],
    BATTLE_CALL + [(6, 64, .65), (7, 62, .65), (8, 65, 1.25), (10, 69, .65),
                   (11, 74, 1.25), (13, 77, .65), (14, 74, 1.4)],
    [(0, 74, .65), (1, 71, .4), (1.5, 69, 1.05), (3, 67, .65), (4, 64, 1.5),
     (6, 62, .65), (7, 59, .65), (8, 61, 1.25), (10, 64, .65), (11, 67, 1.25),
     (13, 69, .65), (14, 61, 1.25), (15.5, 69, .3)],
]


def ramp(value):
    return .5 - .5 * math.cos(math.pi * max(0.0, min(1.0, value)))


@lru_cache(maxsize=None)
def wavetable(voice):
    # Rounded, band-limited chip colours: no quantization hiss or square-wave
    # edges. Even the highest scored pitch keeps all partials below Nyquist.
    partials = {
        'lead': ((1, 1), (2, .23), (3, .15), (4, .035), (5, .055), (7, .02)),
        'bass': ((1, 1), (3, -1 / 9), (5, 1 / 25), (7, -1 / 49)),
        'pluck': ((1, 1), (2, .35), (3, .12), (4, .04)),
        'pad': ((1, 1), (2, .065)),
    }[voice]
    table = [sum(gain * math.sin(math.tau * harmonic * i / TABLE_SIZE)
                 for harmonic, gain in partials) for i in range(TABLE_SIZE)]
    peak = max(abs(value) for value in table)
    return [value / peak for value in table] + [table[0] / peak]


def render(name, destination):
    spec = TRACKS[name]
    beat = 60 / spec['bpm']
    count = round(RATE * BARS * 4 * beat)
    mix = array('d', [0.0]) * count
    lead = array('d', [0.0]) * count
    combat = name == 'combat'
    rng = random.Random(1516 if combat else 1515)

    def note(at, midi, held, gain, voice='lead'):
        table = wavetable(voice)
        hz = 440 * 2 ** ((midi - 69) / 12)
        attack = {'lead': .018, 'bass': .009, 'pluck': .008, 'pad': .23}[voice]
        release = {'lead': .16, 'bass': .07, 'pluck': .16, 'pad': .65}[voice]
        duration = held * beat
        length = round((duration + release) * RATE)
        offset = round(at * beat * RATE)
        target = lead if voice == 'lead' else mix
        phase_step = hz * TABLE_SIZE / RATE
        phase = 0.0
        for i in range(length):
            t = i / RATE
            position = phase % TABLE_SIZE
            index = int(position)
            tone = table[index] + (table[index + 1] - table[index]) * (position - index)
            envelope = ramp(t / attack) * ramp((duration + release - t) / release)
            if voice == 'pluck':
                envelope *= math.exp(-t / .23)
            elif voice == 'bass':
                envelope *= .38 + .62 * math.exp(-t / .15)
            elif voice == 'lead':
                envelope *= .72 + .28 * math.exp(-t / .12)
            target[(offset + i) % count] += tone * envelope * gain
            phase += phase_step

    def drum(at, voice, gain):
        duration = {'kick': .24, 'snare': .15, 'hat': .055, 'wood': .09}[voice]
        offset = round(at * beat * RATE)
        fast = slow = 0.0
        for i in range(round(duration * RATE)):
            t = i / RATE
            envelope = ramp(t / .003) * ramp((duration - t) / .025)
            noise = rng.uniform(-1, 1)
            fast += .32 * (noise - fast)
            slow += .065 * (noise - slow)
            if voice == 'kick':
                # Low tom-like chip kick, with no clipped/bright attack.
                tone = math.sin(math.tau * (47 * t + 2.1 * (1 - math.exp(-t / .035))))
                tone *= math.exp(-t / .075)
            elif voice == 'snare':
                tone = (.7 * (fast - slow) + .18 * math.sin(math.tau * 172 * t)) * math.exp(-t / .045)
            elif voice == 'wood':
                tone = (.7 * math.sin(math.tau * 440 * t) + .2 * (fast - slow)) * math.exp(-t / .018)
            else:
                tone = (noise - fast) * math.exp(-t / .017)
            mix[(offset + i) % count] += tone * envelope * gain

    # Accompaniment is deliberately arranged in four sections. The third home
    # section thins out; combat's middle break keeps the bass moving but removes
    # the backbeat before the final return.
    for bar in range(BARS):
        at = bar * 4
        chord = CHORDS[HARMONY[name][bar // 2]]
        quiet = 16 <= bar < 24
        if bar % 2 == 0:
            for part, pitch in enumerate(chord[1:]):
                note(at + part * .045, pitch, 7.35, .006 if combat else .007, 'pad')
        if combat:
            bass_pattern = ([(0, 0), (1.5, 7), (3, 12)] if quiet else
                            [(0, 0), (.75, 12), (1.5, 7), (2, 0), (2.75, 12), (3.5, 7)])
            for n, (offset, interval) in enumerate(bass_pattern):
                note(at + offset, chord[0] + interval, .75 if quiet else .38,
                     .035 if n % 3 == 0 else .023, 'bass')
            for offset, part in [(0, 1), (.75, 2), (1.5, 3), (2.5, 2), (3.25, 3)]:
                note(at + offset, chord[part] + 12, .36, .009 if quiet else .012, 'pluck')
            for offset in ([0, 2.5] if quiet else [0, 1.5, 2.5]):
                drum(at + offset, 'kick', .045)
            for offset in ([3] if quiet else [1, 3]):
                drum(at + offset, 'snare', .035 if quiet else .05)
            for eighth in range(8):
                drum(at + eighth / 2, 'hat', .004 if eighth % 2 else .006)
            if bar in (7, 15, 31):
                for offset, strength in [(3.5, .027), (3.75, .035)]:
                    drum(at + offset, 'snare', strength)
        else:
            note(at, chord[0], 1.1, .027, 'bass')
            note(at + 2.5, chord[0] + 12, .7, .012, 'bass')
            # 3+3+2 eighth-note grouping evokes the colony's small movements.
            for offset, part in [(0, 1), (1.5, 2), (3, 3)]:
                note(at + offset, chord[part] + 12, .65, .009 if quiet else .014, 'pluck')
            drum(at, 'kick', .014)
            if not quiet or bar % 2:
                drum(at + 1.5, 'wood', .012)
                drum(at + 3, 'wood', .009)
            if bar % 4 == 3:
                drum(at + 3.5, 'hat', .003)

    score = COMBAT_SCORE if combat else HOME_SCORE
    for phrase, notes in enumerate(score):
        for index, (at, pitch, held) in enumerate(notes):
            strength = .041 if combat else .034
            if phrase in (4, 5):
                strength *= .90
            strength *= (1.0, .91, .96, .92, .98)[index % 5]
            note(phrase * 16 + at, pitch, held, strength)

    # A small tempo-related echo gives rests a soft response. Circular indexing
    # includes the previous loop's release at the beginning, with no seam fade.
    taps = [(0, 1.0), (round(.75 * beat * RATE), .115), (round(1.5 * beat * RATE), .045)]
    for i in range(count):
        mix[i] += sum(lead[(i - delay) % count] * gain for delay, gain in taps)
    # A warm console-style output filter softens the highest chip partials and
    # noise transients. Warm it from the circular tail, not silence at time zero.
    filtered = 0.0
    for value in mix[-4096:]:
        filtered += .42 * (value - filtered)
    for i, value in enumerate(mix):
        filtered += .42 * (value - filtered)
        mix[i] = filtered
    mean = sum(mix) / count
    peak = max(abs(value - mean) for value in mix)
    rms = math.sqrt(sum((value - mean) ** 2 for value in mix) / count)
    gain = min(10 ** (spec['rms_dbfs'] / 20) / rms, .46 / peak)
    pcm = array('h', (round((sample - mean) * gain * 32767) for sample in mix))
    if struct.pack('=h', 1) != struct.pack('<h', 1):
        pcm.byteswap()
    destination.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(destination), 'wb') as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(RATE)
        wav.writeframes(pcm.tobytes())
    return analyze(name, destination)


def analyze(name, path):
    spec = TRACKS[name]
    with wave.open(str(path), 'rb') as wav:
        assert (wav.getnchannels(), wav.getsampwidth(), wav.getframerate()) == (1, 2, RATE), 'Wrong WAV format'
        pcm = array('h')
        pcm.frombytes(wav.readframes(wav.getnframes()))
        if struct.pack('=h', 1) != struct.pack('<h', 1):
            pcm.byteswap()
    values = [sample / 32768 for sample in pcm]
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
    section_rms = [20 * math.log10(math.sqrt(sum(v * v for v in values[i:i + count // 4]) / (count // 4)))
                   for i in range(0, count, count // 4)]
    assert count == round(RATE * BARS * 4 * 60 / spec['bpm']), 'Wrong loop duration'
    assert abs(rms_db - spec['rms_dbfs']) < .2, 'Loop missed its perceived-level target'
    assert peak <= 10 ** (-6 / 20), 'Insufficient headroom'
    assert abs(mean) < .0001, 'DC offset'
    assert abs(seam) < local_step * 1.15 + 2 / 32768, 'Loop seam jumps relative to nearby samples'
    assert seam_slope_change < .012, 'Loop seam slope has a sharp discontinuity'
    assert adjacent < .065, 'Abrupt sample discontinuity'
    assert edge_rms > rms * .35, 'Loop boundary contains a silence gap'
    # Repeating the theme and bass is intentional. Reject a near-copy of the
    # whole half, rather than treating modest musical repetition as a defect.
    assert abs(half_correlation) < .95, 'Second half nearly duplicates the first'
    assert path.stat().st_size < 4 * 1024 * 1024, 'Asset exceeds mobile budget'
    return {'file': path.name, 'seconds': count / RATE, 'bpm': spec['bpm'], 'bars': BARS,
            'sample_rate': RATE, 'channels': 1, 'bytes': path.stat().st_size,
            'sha256': hashlib.sha256(path.read_bytes()).hexdigest(),
            'peak_dbfs': round(20 * math.log10(peak), 2), 'rms_dbfs': round(rms_db, 2),
            'dc_offset': round(mean, 8), 'seam_delta': round(abs(seam), 6),
            'seam_slope_change': round(seam_slope_change, 6),
            'maximum_sample_step': round(adjacent, 6),
            'boundary_rms_dbfs': round(20 * math.log10(edge_rms), 2),
            'section_rms_dbfs': [round(value, 2) for value in section_rms],
            'half_correlation': round(half_correlation, 4)}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='Validate both existing WAVs without regeneration')
    parser.add_argument('--output-dir', type=Path,
                        default=Path(__file__).resolve().parents[1] / 'assets/audio')
    args = parser.parse_args()
    results = {name: (analyze if args.check else render)(name, args.output_dir / spec['file'])
               for name, spec in TRACKS.items()}
    assert results['combat']['rms_dbfs'] - results['woodland']['rms_dbfs'] <= 1.2, 'Combat level jump'
    assert sum(result['bytes'] for result in results.values()) < 6_200_000, 'Combined mobile budget'
    print(json.dumps(results, indent=2))
