# Woodland loop

`woodland_loop.wav` is an original, procedurally composed 88-second ambient
piece made for Under the Roots. Twelve soft harmonic plucks and ten gently
breathing flute notes form four loose pentatonic phrases, with quiet open
voicings underneath. Rounded attacks, uneven spacing and extended rests replace
the more regular mallet pattern. Very quiet synthesized bird and water-like
accents sit between phrases; occasional leaf movement has a lower noise level.
No sampled music, real-world field recordings or third-party recordings are used.

Reproduce it with `python3 tools/gen_music.py`, or validate the existing file
with `python3 tools/gen_music.py --check`. Generation uses only Python's standard
library and never runs in the game.

The source asset is mono PCM16 at 22,050 Hz (3,880,844 bytes); Godot imports it
with lightweight audio compression. Voices and rustle envelopes wrap around the
loop with overlapping releases, and the noise filters are warmed from their
circular tail. This avoids an endpoint silence gap as well as a sudden jump.
Peak level is -10.04 dBFS and RMS level is -23.00 dBFS before the in-game volume
control. The validator checks headroom, perceived level, DC offset, seam step
and slope, boundary energy, duration, memory and second-half variation. The seam
step is 0.001404 and its slope change is 0.000946 in normalized PCM units; no
endpoint fade or silence is inserted.

The game starts with music disabled and remembers its separate audio settings.
Previously enabled music waits for a new touch or click before playback.
