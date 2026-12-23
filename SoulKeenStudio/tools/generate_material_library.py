#!/usr/bin/env python3
"""Generate tileable, deterministic PBR surface textures for SoulKeen Studio."""
from pathlib import Path
import math, sys
import numpy as np
from PIL import Image

OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("assets/materials")
SIZE = 2048
SURFACES = {
    "grass": ((63, 91, 48), (22, 38, 18), 1.0, 0.8),
    "forest_floor": ((78, 64, 42), (35, 29, 19), 1.3, 0.9),
    "dry_soil": ((130, 91, 55), (48, 34, 20), 1.6, 0.95),
    "wet_mud": ((78, 61, 48), (24, 19, 16), 1.8, 0.35),
    "granite": ((112, 115, 117), (52, 54, 57), 2.2, 0.78),
    "limestone": ((169, 158, 133), (39, 36, 31), 1.4, 0.9),
    "asphalt": ((48, 52, 55), (18, 19, 20), 2.8, 0.72),
    "concrete": ((126, 128, 124), (35, 36, 34), 1.7, 0.88),
    "sand": ((190, 158, 105), (42, 34, 23), 2.4, 0.96),
    "red_brick": ((139, 66, 48), (42, 22, 16), 1.1, 0.86),
}
def tile_noise(rng, n, scale):
    small = rng.random((scale, scale), dtype=np.float32)
    y = (np.arange(n, dtype=np.float32) * scale / n).astype(np.int32) % scale
    x = (np.arange(n, dtype=np.float32) * scale / n).astype(np.int32) % scale
    return small[y[:, None], x[None, :]]
def make_surface(name, base, spread, rough, seed):
    rng = np.random.default_rng(seed)
    n = SIZE
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    broad = tile_noise(rng, n, 48) - .5
    mid = tile_noise(rng, n, 256) - .5
    fine = rng.random((n, n), dtype=np.float32) - .5
    wave = np.sin(xx * (0.008 + seed*.0001) + np.sin(yy*.004)) * .12
    field = broad*.8 + mid*.55 + fine*.5 + wave
    if name == "asphalt":
        field += (rng.random((n,n)) > .997).astype(np.float32) * .8
    if name == "red_brick":
        mortar = ((yy % 256 < 13) | ((xx + ((yy//256)%2)*128) % 256 < 13))
        field = field - mortar.astype(np.float32)*.65
    if name == "grass":
        blades = np.sin(xx*.11 + np.sin(yy*.025)*2.0) * .12
        field += blades
    rgb = np.empty((n,n,3), dtype=np.uint8)
    for k in range(3):
        channel = base[k] + field * spread[k] * 2.0
        channel += (mid - .5) * (8 + k*2)
        rgb[:,:,k] = np.clip(channel, 0, 255).astype(np.uint8)
    # Tileable tangent-space normal map derived from periodic height gradients.
    h = field
    dx = (np.roll(h,-1,axis=1)-np.roll(h,1,axis=1))*5.0
    dy = (np.roll(h,-1,axis=0)-np.roll(h,1,axis=0))*5.0
    nx, ny, nz = -dx, -dy, np.ones_like(h)
    length = np.sqrt(nx*nx + ny*ny + nz*nz)
    normal = np.stack(((nx/length*.5+.5)*255, (ny/length*.5+.5)*255, (nz/length*.5+.5)*255), axis=2).astype(np.uint8)
    folder = OUT / name
    folder.mkdir(parents=True, exist_ok=True)
    Image.fromarray(rgb, "RGB").save(folder/"albedo.png", optimize=True, compress_level=9)
    Image.fromarray(normal, "RGB").save(folder/"normal.png", optimize=True, compress_level=9)
    (folder/"material.json").write_text(
        '{"name":"%s","tileable":true,"resolution":2048,"maps":["albedo.png","normal.png"],"roughness":%.2f}\n' % (name, rough),
        encoding="utf-8")
def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for i, (name, (base, spread, _, rough)) in enumerate(SURFACES.items()):
        make_surface(name, base, spread, rough, 100+i)
        print("Generated", name)
    print("Generated", len(SURFACES), "tileable 2K PBR surface sets in", OUT)
if __name__ == "__main__":
    main()
