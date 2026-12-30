"""Write a painting as a BLP texture of the game: DXT1, four bits a pixel, no transparency.

With the smaller copies of itself that the client uses where a page shows it small, a painting
weighs less than a quarter of its TGA, for a loss that does not show. Icons and signs stay TGA:
their edges are see-through, and flat colors would show the loss.
"""

from __future__ import annotations

import struct

import numpy as np
from PIL import Image

RED_GREEN_BLUE = np.array([31, 63, 31])
# How much the eye minds a wrong red, green and blue.
WEIGHTS = np.sqrt(np.array([0.30, 0.55, 0.15]))
SHARES = np.array([[1, 0], [0, 1], [2 / 3, 1 / 3], [1 / 3, 2 / 3]])


def _packed(colors):
    """Colors from 0 to 1 as the sixteen bits that DXT stores, and as they come out again."""
    steps = np.rint(np.clip(colors, 0, 1) * RED_GREEN_BLUE).astype(int)
    return (steps[..., 0] << 11) | (steps[..., 1] << 5) | steps[..., 2], steps / RED_GREEN_BLUE


def _chosen(blocks, ends):
    """The best of the four colors between two ends for every pixel, and the error of the block."""
    palette = np.einsum("ij,bjc->bic", SHARES, ends)
    far = (((blocks[:, :, None] - palette[:, None]) * WEIGHTS) ** 2).sum(3)
    index = far.argmin(2)
    return index, np.take_along_axis(far, index[..., None], 2).sum((1, 2))


def _fitted(blocks, index):
    """The two ends that serve the chosen shares best (least squares)."""
    shares = SHARES[index]
    square = np.einsum("bpi,bpj->bij", shares, shares) + np.eye(2) * 1e-6
    return np.linalg.solve(square, np.einsum("bpi,bpc->bic", shares, blocks))


def dxt1(pixels):
    """The blocks of an array of height x width x 3 bytes; both sides multiples of four."""
    tall, wide, _ = pixels.shape
    blocks = pixels.reshape(tall // 4, 4, wide // 4, 4, 3).transpose(0, 2, 1, 3, 4).reshape(-1, 16, 3) / 255
    out = np.empty((len(blocks), 2), "<u4")
    for start in range(0, len(blocks), 1 << 15):
        part = blocks[start : start + (1 << 15)]
        middle = part.mean(1, keepdims=True)
        loose = (part - middle) * WEIGHTS
        axis = np.linalg.eigh(np.einsum("bpi,bpj->bij", loose, loose))[1][:, :, 2]
        along = np.einsum("bpi,bi->bp", loose, axis)
        line = axis[:, None] / WEIGHTS
        ends = middle + np.stack([along.max(1), along.min(1)], 1)[..., None] * line
        best = [np.full(len(part), np.inf), np.zeros((len(part), 2), int), np.zeros((len(part), 16), int)]
        for _ in range(4):
            bits, seen = _packed(ends)
            index, error = _chosen(part, seen)
            better = error < best[0]
            best[0][better], best[1][better], best[2][better] = error[better], bits[better], index[better]
            ends = _fitted(part, index)
        bits, index = best[1], best[2]
        # The larger color first: the other way round the block would have a transparent color.
        turned = bits[:, 0] < bits[:, 1]
        bits[turned] = bits[turned][:, ::-1]
        index[turned] ^= 1
        index[bits[:, 0] == bits[:, 1]] = 0
        out[start : start + len(part), 0] = bits[:, 0] | (bits[:, 1] << 16)
        out[start : start + len(part), 1] = (index << (2 * np.arange(16))).sum(1)
    return out.tobytes()


def _level(image, wide, tall):
    """A copy of the picture in blocks: the last ones, smaller than a block, repeat their edge."""
    pixels = np.asarray(image if image.size == (wide, tall) else image.resize((wide, tall), Image.LANCZOS))
    return dxt1(np.pad(pixels, ((0, -tall % 4), (0, -wide % 4), (0, 0)), "edge"))


def write(target, image):
    """The picture and its copies, each half as wide and as tall, down to one pixel."""
    image = image.convert("RGB")
    wide, tall = image.size
    if any(side < 4 or side & (side - 1) for side in image.size):
        raise ValueError(f"The game wants sides that are powers of two, not {wide} x {tall}")
    count = max(wide, tall).bit_length()
    levels = [_level(image, max(1, wide >> step), max(1, tall >> step)) for step in range(count)]
    # A header, sixteen places and sizes of the copies, and a palette that DXT does not use.
    offsets, place = [0] * 16, 20 + 128 + 1024
    for index, level in enumerate(levels):
        offsets[index], place = place, place + len(level)
    sizes = [len(level) for level in levels] + [0] * (16 - count)
    header = struct.pack("<4sI4BII16I16I", b"BLP2", 1, 2, 0, 0, 1, wide, tall, *offsets, *sizes)
    target.write_bytes(header + bytes(1024) + b"".join(levels))
