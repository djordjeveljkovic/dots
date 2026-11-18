#!/usr/bin/env python3
"""Fit the user's Downloads ASCII image into Fastfetch's side-by-side logo area."""

from pathlib import Path

source = Path.home() / "Downloads" / "ascii-art.txt"
lines = source.read_text().splitlines()
rows = [index for index, line in enumerate(lines) if line.strip()]
if not rows:
    raise SystemExit(0)

lines = lines[rows[0] : rows[-1] + 1]
columns = [index for line in lines for index, char in enumerate(line) if not char.isspace()]
left, right = min(columns), max(columns) + 1
lines = [line[left:right].ljust(right - left) for line in lines]

# Average the source art's character density into a compact terminal logo.
width, height = 44, 28
density = {" ": 0, ".": 1, ":": 2, "-": 3, "+": 4, "#": 6, "@": 7}
gradient = " .:-=+*#%@"
source_height, source_width = len(lines), max(map(len, lines))

for y in range(height):
    y0 = y * source_height // height
    y1 = max(y0 + 1, (y + 1) * source_height // height)
    output = []
    for x in range(width):
        x0 = x * source_width // width
        x1 = max(x0 + 1, (x + 1) * source_width // width)
        block = [density.get(char, 2) for line in lines[y0:y1] for char in line[x0:x1]]
        output.append(gradient[round(sum(block) / len(block))])
    print("".join(output).rstrip())
