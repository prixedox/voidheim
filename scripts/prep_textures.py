"""Turn Poly Haven 1k JPGs into game textures.

Albedos become greyscale centred near white, so in-game colours tint them; normal maps are re-encoded smaller.
Usage: python3 scripts/prep_textures.py DOWNLOAD_DIR public/textures
Downloads: https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/<slug>/<slug>_{diff,nor_gl}_1k.jpg
"""
import sys
from pathlib import Path
from PIL import Image, ImageStat

TARGET_MEAN = 225
# Contrast per slug: terrain is seen from afar, so its detail is boosted to stay visible.
SLUGS = {
    'ground_grey': 2.2, 'cracked_red_ground': 2.0, 'forest_ground_04': 2.0, 'brown_mud': 2.2, 'snow_02': 1.0,
    'rock_boulder_dry': 1.2, 'metal_plate': 1.2, 'factory_wall': 1.2, 'rusty_metal_02': 1.2,
    'hessian_230': 0.8, 'bark_platanus': 1.2, 'fabric_leather_02': 1.4,
}

src, out = Path(sys.argv[1]), Path(sys.argv[2])
out.mkdir(parents=True, exist_ok=True)
for slug, contrast in SLUGS.items():
    img = Image.open(src / f'{slug}_diff_1k.jpg').convert('L')
    mean = ImageStat.Stat(img).mean[0]
    img = img.point(lambda v: max(0, min(255, round(TARGET_MEAN + (v - mean) * contrast))))
    img.convert('RGB').save(out / f'{slug}_albedo.jpg', quality=85)
    Image.open(src / f'{slug}_nor_gl_1k.jpg').save(out / f'{slug}_normal.jpg', quality=80)
    print(slug, 'mean', round(mean), '->', round(ImageStat.Stat(img).mean[0]))
