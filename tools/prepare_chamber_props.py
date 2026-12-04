"""Pack the owned SpriteCook sheet into nine 32x24 game sprites; no API calls."""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
source = Image.open(ROOT / 'assets/generated/spritecook_chamber_props.png').convert('RGBA')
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
    atlas.paste(piece, (col * 32 + (32 - piece.width) // 2,
                        row * 24 + (24 - piece.height) // 2))

# Ignore the hidden RGB of transparent pixels when choosing the shared palette.
alpha = atlas.getchannel('A')
rgb = Image.new('RGB', atlas.size)
rgb.paste(atlas, mask=alpha)
result = rgb.quantize(colors=24, dither=Image.Dither.NONE).convert('RGBA')
result.putalpha(alpha)
output = ROOT / 'assets/generated/chamber_props.png'
result.save(output)
print(f'Prepared {output.name}: nine transparent sprites, 24-color shared palette')
