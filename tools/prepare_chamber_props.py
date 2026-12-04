"""Pack a local SpriteCook sheet into nine 32x24 game sprites."""
from argparse import ArgumentParser
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
parser = ArgumentParser(description=__doc__)
parser.add_argument('atlas', nargs='?', choices=['chamber_props', 'forest_floor'], default='chamber_props')
name = parser.parse_args().atlas
source = Image.open(ROOT / f'assets/generated/spritecook_{name}.png').convert('RGBA')
atlas = Image.new('RGBA', (96, 72))
for index in range(9):
    col, row = index % 3, index // 3
    cell = source.crop((col * source.width // 3, row * source.height // 3,
                        (col + 1) * source.width // 3, (row + 1) * source.height // 3))
    bounds = cell.getbbox()
    assert bounds, f'Empty decoration {index}'
    piece = cell.crop(bounds)
    # One source pixel pair becomes one game pixel, with no blended edges.
    piece = piece.resize(((piece.width + 1) // 2, (piece.height + 1) // 2), Image.Resampling.NEAREST)
    assert piece.width <= 32 and piece.height <= 24
    # Forest props share a baseline so shorter pebbles sit on the ground.
    top = 22 - piece.height if name == 'forest_floor' else (24 - piece.height) // 2
    atlas.paste(piece, (col * 32 + (32 - piece.width) // 2, row * 24 + top))

# Ignore the hidden RGB of transparent pixels when choosing the shared palette.
alpha = atlas.getchannel('A')
rgb = Image.new('RGB', atlas.size)
rgb.paste(atlas, mask=alpha)
result = rgb.quantize(colors=24, dither=Image.Dither.NONE).convert('RGBA')
result.putalpha(alpha)
output = ROOT / f'assets/generated/{name}.png'
result.save(output)
print(f'Prepared {output.name}: nine transparent sprites, 24-color shared palette')
