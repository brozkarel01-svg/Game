# Under the Roots music

Two original, explicitly scored chiptune miniatures share a five-note
D–A–C–B–F call. The colony arrangement leaves space around the melody with
rounded pulse/triangle colours, a plucked 3+3+2 accompaniment and quiet chip
percussion. Combat develops that call into a faster melody with an active bass,
shorter phrases and a stronger backbeat. Each 32-bar score has a theme,
variation, contrasting middle and return; combat is a separate arrangement,
not a sped-up copy of the colony track.

The melodies, harmony and rhythm are written in `tools/gen_music.py`. Only the
percussion noise uses a fixed random seed. All sounds are synthesized offline
with Python's standard library; the game plays prerecorded audio through
Godot. No sampled music, real-world field recordings, third-party recordings or
external generation service is used. “8-bit” describes the musical style; the
files use PCM16 to avoid unnecessary quantization hiss.

| Asset | Duration | Tempo | Source size | Peak | RMS |
| --- | ---: | ---: | ---: | ---: | ---: |
| `woodland_loop.wav` | 80 s | 96 BPM | 3,528,044 bytes | −9.42 dBFS | −23.00 dBFS |
| `combat_loop.wav` | 60 s | 128 BPM | 2,646,044 bytes | −8.61 dBFS | −22.00 dBFS |

Both files are mono PCM16 at 22,050 Hz. Their combined source size is 6,174,088
bytes. Rounded attacks, circular release tails and quiet tempo-related echoes
keep the musical loop continuous; the output filter is warmed from its tail,
without an endpoint fade or silence gap. The combat mix is only 1 dB louder
before the game's volume control.

Recreate both assets:

```sh
python3 tools/gen_music.py
```

Validate the existing assets without rewriting them:

```sh
python3 tools/gen_music.py --check
```

For an independent reproducibility comparison, generate into a separate folder
with `--output-dir /tmp/under-the-roots-music` and compare the reported SHA-256
hashes. The generator reports duration, file budget, levels, DC offset, loop
seam and slope, maximum adjacent-sample step, boundary energy, section levels
and half-to-half waveform correlation. Correlation rejects a nearly copied
half, while allowing intentional musical repetition; it is not a measure of
musical quality.

Validated loop seam delta/slope change (normalized PCM): colony
0.000641/0.000061; combat 0.003479/0.001221. Maximum adjacent-sample steps are
0.053772 and 0.060303 respectively. Both assets have ample peak headroom,
near-zero DC offset and non-silent boundaries.

The game starts with music disabled and keeps audio preferences separate from
colony saves. Previously enabled music waits for a new touch or click before
playback. Actual expedition combat selects the combat arrangement with a
1.2-second crossfade; warning, travel and guarding alone do not. Combat keeps a
2-second release tail before returning to the colony track. Planning pause
keeps music playing; app suspension immediately silences and pauses both
players. Off and zero volume fade and pause both tracks.
