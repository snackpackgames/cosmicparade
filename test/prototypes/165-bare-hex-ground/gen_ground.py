#!/usr/bin/env python3
"""Throwaway generator for the bare-hex top plane spike.

Sandy loam with rock outcroppings pushing through it. One tileable 256px tile spans
two world units (HexSpace.UV_SCALE = 0.5), which is a little wider than one hex.

Writes, per variant: <name>_albedo.png, <name>_normal.png, <name>_orm.png
  orm.r = ambient occlusion, orm.g = roughness, orm.b = ROCK MASK (the shader reads
  this to keep moss off the loam and to decide what the rim break eats first).

Not the shipping pipeline -- the shipping material would be a Material Maker graph.
This exists to answer one question: how much rock versus how much loam.
"""
import numpy as np
from PIL import Image

# Four world units to a tile, at the same texel density the cobble has. Two units --
# the cobble's tile -- is 1.15 hexes across, so a tile of chunks this large stamps once
# per hex and the eye reads the repeat immediately. Four is 2.3 hexes and it stops.
SIZE = 512
WORLD_PER_TILE = 4.0
PX_PER_WORLD = SIZE / WORLD_PER_TILE
SCALE = SIZE // 256           # feature counts are per 256px, so they stay the same size

ROCK_PALETTE = np.array([
    (0.26, 0.25, 0.34), (0.34, 0.32, 0.42), (0.32, 0.36, 0.48),
    (0.44, 0.42, 0.52), (0.46, 0.40, 0.42), (0.58, 0.56, 0.64),
])
# Sandy loam, dry and damp. Which half a tessera draws from follows a slow field, so
# the ground has patches rather than one flat tan.
LOAM_DRY = np.array([
    (0.56, 0.47, 0.35), (0.62, 0.53, 0.40), (0.52, 0.44, 0.33), (0.66, 0.58, 0.45),
])
LOAM_DAMP = np.array([
    (0.38, 0.31, 0.24), (0.44, 0.36, 0.27), (0.33, 0.27, 0.21), (0.48, 0.40, 0.30),
])


def voronoi(cells, rng, jitter=0.42):
    """Tileable Voronoi, by 3x3 neighbourhood so fine cell counts stay cheap.

    Returns (owner index, F1, F2, offset x, offset y); distances and offsets in px.
    """
    cells *= SCALE
    jitter_xy = rng.uniform(-jitter, jitter, (cells, cells, 2))
    step = SIZE / cells
    index = np.arange(SIZE)
    cell_x = (index * cells // SIZE)[None, :] * np.ones((SIZE, 1), dtype=int)
    cell_y = (index * cells // SIZE)[:, None] * np.ones((1, SIZE), dtype=int)
    px = (index + 0.5)[None, :] * np.ones((SIZE, 1))
    py = (index + 0.5)[:, None] * np.ones((1, SIZE))

    best = np.full((SIZE, SIZE), 1e9)
    second = np.full((SIZE, SIZE), 1e9)
    owner = np.zeros((SIZE, SIZE), dtype=np.int32)
    off_x = np.zeros((SIZE, SIZE))
    off_y = np.zeros((SIZE, SIZE))
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            nx = (cell_x + dx) % cells
            ny = (cell_y + dy) % cells
            sx = (nx + 0.5 + jitter_xy[ny, nx, 0]) * step
            sy = (ny + 0.5 + jitter_xy[ny, nx, 1]) * step
            ox = (px - sx + SIZE / 2) % SIZE - SIZE / 2     # wrap, so the tile seams
            oy = (py - sy + SIZE / 2) % SIZE - SIZE / 2
            dist = np.hypot(ox, oy)
            closer = dist < best
            second = np.where(closer, best, np.minimum(second, dist))
            owner = np.where(closer, ny * cells + nx, owner)
            off_x = np.where(closer, ox, off_x)
            off_y = np.where(closer, oy, off_y)
            best = np.where(closer, dist, best)
    return owner, best, second, off_x, off_y


def value_noise(freq, rng):
    """Tileable smooth value noise in [0,1)."""
    freq *= SCALE
    grid = rng.random((freq, freq))
    # bilinear upsample with wraparound
    t = (np.arange(SIZE) + 0.5) * freq / SIZE - 0.5
    i0 = np.floor(t).astype(int)
    frac = t - i0
    frac = frac * frac * (3 - 2 * frac)         # smoothstep
    i0 %= freq
    i1 = (i0 + 1) % freq
    rows = grid[i0][:, i0] * (1 - frac)[None, :] + grid[i0][:, i1] * frac[None, :]
    rows1 = grid[i1][:, i0] * (1 - frac)[None, :] + grid[i1][:, i1] * frac[None, :]
    return rows * (1 - frac)[:, None] + rows1 * frac[:, None]


def fbm(rng, octaves=(3, 6, 12, 24), weights=(0.5, 0.25, 0.15, 0.1)):
    out = np.zeros((SIZE, SIZE))
    for freq, weight in zip(octaves, weights):
        out += value_noise(freq, rng) * weight
    return out / sum(weights)


def blur(field, radii):
    """Separable box blur with wraparound, so a blurred tile still seams."""
    out = field.copy()
    for radius in radii:
        kernel = np.ones(2 * radius + 1) / (2 * radius + 1)
        for axis in (1, 0):
            out = np.apply_along_axis(
                lambda line: np.convolve(
                    np.r_[line[-radius:], line, line[:radius]], kernel, mode="valid"),
                axis, out)
    return out


def smoothstep(edge0, edge1, x):
    t = np.clip((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def build(name, rock_target, seed=7):
    rng = np.random.default_rng(seed)

    # --- which cells are rock -------------------------------------------------
    # One outcrop per Voronoi cell, ~0.33 world units across: a large stone chunk,
    # not a cobble. A whole cell is rock or is not, so a chunk never ends mid-stone.
    chunk_cells = 6
    chunk_count = (chunk_cells * SCALE) ** 2
    owner, f1, f2, chunk_dx, chunk_dy = voronoi(chunk_cells, rng)
    outcrop_field = fbm(rng, octaves=(2, 4, 8), weights=(0.6, 0.3, 0.1))
    site_field = np.array([
        outcrop_field[owner == index].mean() if np.any(owner == index) else 0.0
        for index in range(chunk_count)
    ])
    cut = np.quantile(site_field, 1.0 - rock_target)
    is_rock_cell = site_field >= cut
    rock_cell = is_rock_cell[owner]

    # --- tesserae -------------------------------------------------------------
    # Rock reads as a few big tiles per chunk; loam reads as fine grain. Both are
    # flat per tessera, which is what `adr/0001` asks of this art.
    rock_tess_owner, f1_tess, f2_tess_raw, tess_dx, tess_dy = voronoi(20, rng, jitter=0.45)
    f2_tess = f2_tess_raw - f1_tess
    loam_tess_owner, _, _, _, _ = voronoi(64, rng, jitter=0.48)

    # --- height ---------------------------------------------------------------
    edge = f2 - f1                                    # px to the chunk boundary
    lift = rng.uniform(0.55, 1.0, chunk_count)[owner]
    # A bevel and a dome together, so a chunk reads as rock pushing up through the
    # loam rather than as a plate lying on it.
    shoulder = 0.5 * smoothstep(0.0, 8.0 * SCALE, edge) + 0.5 * smoothstep(0.0, 30.0 * SCALE, edge)
    chunk_height = 0.145 * lift * shoulder

    # Each chunk leans its own way, measured from its own centre, so the chunks that
    # lean sunward are the ones that take moss. This lean is the whole mechanism.
    tilt_x = rng.uniform(-1.0, 1.0, chunk_count)[owner]
    tilt_y = rng.uniform(-1.0, 1.0, chunk_count)[owner]
    lean = (tilt_x * chunk_dx + tilt_y * chunk_dy) / PX_PER_WORLD * 0.34 * shoulder

    # Per-tessera facet steps: each tile on a chunk is its own small plane, so moss
    # lands tile by tile the way a mosaic would lay it.
    facet = rng.uniform(-1.0, 1.0, ((20 * SCALE) ** 2, 3))
    facet_step = facet[rock_tess_owner, 0] * 0.010
    facet_lean = (facet[rock_tess_owner, 1] * tess_dx
                  + facet[rock_tess_owner, 2] * tess_dy) / PX_PER_WORLD * 0.16

    # Loose stone, thickest near an outcropping: it reads as shed from the rock rather
    # than sprinkled over the whole hex, which ties the two materials into one story.
    apron = blur(rock_cell.astype(float), (6 * SCALE, 14 * SCALE))
    apron = smoothstep(0.02, 0.45, apron)
    chance = 0.025 + 0.22 * apron
    draw = rng.random((20 * SCALE) ** 2)[rock_tess_owner]
    pebble = (draw < chance) & ~rock_cell
    pebble_dome = 0.028 * smoothstep(0.0, 5.0 * SCALE, f2_tess) * pebble

    grit = fbm(rng, octaves=(16, 32, 64), weights=(0.5, 0.3, 0.2))
    loam_height = (grit - 0.5) * 0.035
    loam_height += (rng.uniform(-1.0, 1.0, (64 * SCALE) ** 2)[loam_tess_owner]) * 0.006

    height = np.where(
        rock_cell,
        chunk_height + lean + facet_step + facet_lean + (grit - 0.5) * 0.012,
        loam_height + pebble_dome,
    )

    # --- albedo ---------------------------------------------------------------
    rock_choice = rng.integers(0, len(ROCK_PALETTE), (20 * SCALE) ** 2)[rock_tess_owner]
    damp_field = 0.6 * value_noise(5, rng) + 0.4 * value_noise(11, rng)
    damp_at_tessera = damp_field + rng.uniform(-0.12, 0.12, (64 * SCALE) ** 2)[loam_tess_owner]
    loam_choice = rng.integers(0, len(LOAM_DRY), (64 * SCALE) ** 2)[loam_tess_owner]
    loam = np.where(
        (damp_at_tessera > 0.52)[..., None],
        LOAM_DAMP[loam_choice],
        LOAM_DRY[loam_choice],
    )
    albedo = np.where(rock_cell[..., None], ROCK_PALETTE[rock_choice], loam)
    albedo = np.where(pebble[..., None], ROCK_PALETTE[rock_choice % 4], albedo)

    # --- normal, from the height field ---------------------------------------
    # The shader's basis is tangent = +dP/du, binormal = -dP/dv (Godot's own
    # convention, measured in test_surface_basis.gd), so the map's green channel is
    # +dh/drow and its red is -dh/dcol, both in world units.
    gx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * PX_PER_WORLD
    gy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * PX_PER_WORLD
    normal = np.stack([-gx, gy, np.ones_like(gx)], axis=-1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)

    # --- orm ------------------------------------------------------------------
    # r = ambient occlusion, which is the contact shadow where loam meets a chunk.
    # g = crest, how far proud of the loam this is: moss wants the tops, not the
    #     flanks. b = the rock mask.
    # Roughness is not baked: the shader derives it from the mask, which frees a
    # channel for the crest.
    blurred = blur(height, (3 * SCALE, 9 * SCALE, 22 * SCALE))
    occlusion = smoothstep(0.055, -0.005, blurred - height)
    occlusion = 0.45 + 0.55 * occlusion
    crest = smoothstep(0.015, 0.095, chunk_height) * rock_cell
    rock_mask = (rock_cell | pebble).astype(float)

    def write(suffix, data, srgb=True):
        array = np.clip(data, 0.0, 1.0)
        Image.fromarray((array * 255.0 + 0.5).astype(np.uint8), "RGB").save(
            f"zz_spike/{name}_{suffix}.png"
        )

    write("albedo", albedo)
    write("normal", normal * 0.5 + 0.5)
    write("orm", np.stack([occlusion, crest, rock_mask], axis=-1))

    coverage = rock_cell.mean()
    print(f"{name}: rock target {rock_target:.2f} -> actual pixel coverage "
          f"{coverage:.3f}, pebbles {pebble.mean():.3f}, chunks {int(is_rock_cell.sum())}/{chunk_count}, "
          f"height {height.min():+.3f}..{height.max():+.3f} world units")


if __name__ == "__main__":
    build("stony", 0.72)
    build("mixed", 0.46)
    build("loamy", 0.22)
