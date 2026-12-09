#!/usr/bin/env python3
# BSD Zero Clause License
#
# Copyright (C) 2026 flyingparchment
#
# Permission to use, copy, modify, and/or distribute this software for any
# purpose with or without fee is hereby granted.
#
# THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
# WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
# MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
# ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
# WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
# ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
# OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
"""Generate the LFPlayerFrames bar textures as RGBA DDS files.

Each tile is 128 × 256. Columns hold the track and fill. Rows hold the
resource and shield curves. The mount variants and low-health outline have separate
textures. The bundled LFGroupFrames Soft Bevel bar supplies the shading for its
curved variant. Keep the geometry and taper in sync with HUD.lua.
"""

import math
from pathlib import Path
import struct

TILE_WIDTH, TILE_HEIGHT = 128, 256
CENTER_X, CENTER_Y = -33, TILE_HEIGHT / 2
HALF_ANGLE = math.radians(52)
CAP_SINE = math.sin(HALF_ANGLE)
CAP_COSINE = math.cos(HALF_ANGLE)
CAP_SLOPE = math.tan(HALF_ANGLE)
TIP_WIDTH_FRACTION = 0.35
MOUNT_GAP = 4
OUTER_MOUNT_GAP = 10
MOUNT_WIDTH_FRACTION = 0.7
SAMPLES = (0.125, 0.375, 0.625, 0.875)


def taper_at(y, radius):
    # The HUD stretches the texture vertically, which makes untapered tips look wider.
    height_fraction = min(1, abs(y) / (radius * CAP_SINE))
    return 1 - (1 - TIP_WIDTH_FRACTION) * height_fraction ** 2


def sample(x, y, radius, half_width, fill, mount, profile):
    x -= CENTER_X
    y -= CENTER_Y
    taper = taper_at(y, radius)
    if mount:
        outer_radius = radius + half_width * taper
        if abs(y) >= outer_radius * CAP_SINE:
            return 0, 0
        inner_radius = radius - half_width * taper
        left = max(math.sqrt(inner_radius ** 2 - y ** 2), abs(y) / CAP_SLOPE)
        right = math.sqrt(outer_radius ** 2 - y ** 2)
        # Follow the selected edge of the resource track at a fixed horizontal gap.
        mount_half_width = (right - left) * MOUNT_WIDTH_FRACTION / 2
        if mount == 'outside':
            center = right + OUTER_MOUNT_GAP + mount_half_width
        else:
            center = left - MOUNT_GAP - mount_half_width
        distance = x - center
        half_width = mount_half_width * (1 - 1.5 / half_width) if fill else mount_half_width
        taper *= MOUNT_WIDTH_FRACTION
    else:
        if abs(math.atan2(y, x)) > HALF_ANGLE:
            return 0, 0
        distance = math.hypot(x, y) - radius
        half_width = (half_width - (1.5 if fill else 0)) * taper
    if abs(distance) > half_width:
        return 0, 0
    light = (distance / half_width + 1) / 2
    if profile:
        # Wrap the bar's top highlight around the outside edge of the arc.
        row = (1 - light) * (len(profile) - 1)
        first = int(row)
        gray = profile[first] + (profile[min(first + 1, len(profile) - 1)] - profile[first]) * (row - first)
        if fill:
            return round(gray), 255
    elif fill:
        return round(179 + 76 * light), 255
    if half_width - abs(distance) < 1.25 * taper:
        return 208, 255
    return (round(gray * 75 / 217) if profile else 75), 210


def sample_outline(x, y, radius, half_width):
    x -= CENTER_X
    y -= CENTER_Y
    stroke_edge = abs(math.hypot(x, y) - radius) - half_width * taper_at(y, radius)
    cap_edge = abs(y) * CAP_COSINE - x * CAP_SINE
    edge = max(stroke_edge, cap_edge)
    if edge < 0 or edge >= 4:
        return 0, 0
    return (255 if 0.9 <= edge < 2.7 else 12), 255


def pixel(sampler, x, y, *args):
    light = opacity = 0
    for dy in SAMPLES:
        for dx in SAMPLES:
            gray, alpha = sampler(x + dx, y + dy, *args)
            light += gray * alpha
            opacity += alpha
    gray = round(light / opacity) if opacity else 0
    return bytes((gray, gray, gray, round(opacity / len(SAMPLES) ** 2)))


def write_dds(path, width, height, pixels):
    # Legacy 32-bit DDS with BGRA bytes, one texture level and an alpha channel.
    header = struct.pack(
        '<31I', 124, 0x100F, height, width, width * 4, 0, 0, *([0] * 11),
        32, 0x41, 0, 32, 0x00FF0000, 0x0000FF00, 0x000000FF, 0xFF000000,
        0x1000, 0, 0, 0, 0,
    )
    path.write_bytes(b'DDS ' + header + pixels)


def outline_track(tile):
    result = bytearray(tile)
    alpha = tile[3::4]
    for y in range(1, TILE_HEIGHT - 1):
        for x in range(1, TILE_WIDTH - 1):
            index = TILE_WIDTH * y + x
            coverage = alpha[index]
            edge = max(alpha[index - 1], alpha[index + 1], alpha[index - TILE_WIDTH], alpha[index + TILE_WIDTH])
            opacity = round(0.9 * edge)
            if opacity > coverage:
                # Preserve the antialiased track over its black rim.
                offset = 4 * index
                gray = round(tile[offset] * coverage / opacity)
                result[offset:offset + 4] = bytes((gray, gray, gray, opacity))
    return result


def write_atlas(path, rows, mount=False, profile=None):
    width, height = TILE_WIDTH * 2, TILE_HEIGHT * len(rows)
    stride = TILE_WIDTH * 4
    pixels = bytearray()
    for radius, half_width in rows:
        track, fill = (
            b''.join(pixel(sample, x, y, radius, half_width, filled, mount, profile)
                     for y in range(TILE_HEIGHT) for x in range(TILE_WIDTH))
            for filled in (False, True)
        )
        track = outline_track(track)
        for y in range(TILE_HEIGHT):
            start = y * stride
            pixels.extend(track[start:start + stride])
            pixels.extend(fill[start:start + stride])
    write_dds(path, width, height, pixels)


def write_straight_bar(path, rows):
    width = 16
    pixels = b''.join(bytes((gray, gray, gray, 255)) * width for gray in rows)
    write_dds(path, width, len(rows), pixels)


def write_bar_materials(art):
    # Vertical lighting keeps the finish fixed as the fill changes width.
    bevel = (240, 252, 237)
    face = tuple(round(225 - 32 * y / 26) for y in range(27))
    shadow = (172, 151)
    write_straight_bar(art / 'straight-bar.dds', bevel + face + shadow)
    write_straight_bar(art / 'matte-bar.dds', (211,) * 16)


def read_bar_profile(path):
    # Average each row of the bundled BGRA bar art to get its cross-section.
    data = path.read_bytes()
    height, width = struct.unpack_from('<2I', data, 12)
    return tuple(sum(data[offset:offset + 4 * width:4]) / width
                 for offset in range(128, 128 + 4 * width * height, 4 * width))


def main():
    art = Path(__file__).resolve().parents[1] / 'art'
    resource = (120, 7)
    write_bar_materials(art)
    for suffix, profile in (
        ('', None),
        ('-matte', read_bar_profile(art / 'matte-bar.dds')),
        ('-soft-bevel', read_bar_profile(art / 'soft-bevel-bar.dds')),
    ):
        write_atlas(art / f'arcs{suffix}.dds', [resource, (144, 4.5)], profile=profile)
        write_atlas(art / f'mount-arc{suffix}.dds', [resource], mount='inside', profile=profile)
        write_atlas(art / f'mount-arc-outside{suffix}.dds', [resource], mount='outside', profile=profile)
    pixels = b''.join(pixel(sample_outline, x, y, *resource) for y in range(TILE_HEIGHT) for x in range(TILE_WIDTH))
    write_dds(art / 'health-outline.dds', TILE_WIDTH, TILE_HEIGHT, pixels)


if __name__ == '__main__':
    main()
