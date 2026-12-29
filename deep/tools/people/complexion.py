"""Measure identical patches of the 1 m survey in display-referred sRGB and linear light."""
from colorsys import rgb_to_hsv
from pathlib import Path
import sys
from PIL import Image

# Offset from the 4K frame centre in pixels, forehead and cheek. Avoid hair,
# spectacles and the lip and eyelid animation. Sample one side of the lit face.
points = dict(olwen=((-12,-176), (101,26)), kit=((10,-156), (-94,51)),
              lamb=((-77,-166), (-95,16)), dobbs=((26,-170), (-105,19)),
              anselm=((-6,-131), (103,7)), vance=((-63,-145), (125,12)))


def read(path, who, on):
    with Image.open(path / f"{who}_1_{on}.jpg") as image:
        for dx, dy in points[who]:
            x, y = 1920+dx, 1080+dy
            patch = image.crop((x-17, y-11, x+17, y+11))
            rgb = [v/255 for v in patch.resize((1,1), Image.Resampling.BOX).getpixel((0,0))]
            hue = rgb_to_hsv(*rgb)[0] * 360
            luma = sum(w * ((v + 0.055) / 1.055)**2.4 for w, v in zip((.2126,.7152,.0722), rgb))
            yield luma, hue


if __name__ == "__main__":
    before, after = map(Path, sys.argv[1:3])
    for who in sys.argv[3:] or points:
        print(who, "   off, then on    linear Y before/after/change    hue before/after/change")
        for on in (0, 1):
            for area, (a, h), (b, k) in zip(("brow", "cheek"),read(before,who,on), read(after,who,on)):
                print(f"{on} {area:5}  {a:.3f} {b:.3f} {b/a-1:+6.1%}    {h:4.1f}° {k:4.1f}° {k-h:+5.1f}°")
