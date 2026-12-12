"""Ściany i przejścia z pomalowanego pliku edycji.

Użycie (z folderu HomeDefender):
    python tools/paint_walls.py maps/map_02.txt maps/map_02_preview.png maps/map_02_edit.png

Kolory: żółty #FFFF00 -> ściana '#', zielony #00FF00 -> wolne przejście '.'.
Zielony zdejmuje ścianę/mebel/łóżko; nie rusza startu 'P', wejść 'E' ani cienia (maska _shadow.png).
"""
import sys
from pathlib import Path

import cv2
import numpy as np

from map_preview import read_map

MIN_COVER = 0.15
TOL = 40
BLACK_BGR = np.array((0, 255, 255))
GREEN_BGR = np.array((0, 255, 0))


def main() -> None:
    path = Path(sys.argv[1])
    meta, rows = read_map(path)
    tile = float(meta["tile_cm"]) * float(meta["px_per_cm"])
    prev = cv2.imread(sys.argv[2]).astype(int)
    img = cv2.imread(sys.argv[3]).astype(int)
    changed = np.abs(img - prev).sum(axis=2) > 60
    wall = np.all(np.abs(img - BLACK_BGR) <= TOL, axis=2) & changed
    free = np.all(np.abs(img - GREEN_BGR) <= TOL, axis=2) & changed
    grid = [list(r) for r in rows]
    n_wall = n_free = 0
    for r, line in enumerate(grid):
        for c, old in enumerate(line):
            if old in "PE":
                continue
            y0, y1 = int(r * tile), int((r + 1) * tile)
            x0, x1 = int(c * tile), int((c + 1) * tile)
            area = (y1 - y0) * (x1 - x0)
            w = wall[y0:y1, x0:x1].sum() / area
            f = free[y0:y1, x0:x1].sum() / area
            if f >= MIN_COVER and f >= w and old not in ".S":
                grid[r][c] = "."
                n_free += 1
            elif w >= MIN_COVER and old != "#":
                grid[r][c] = "#"
                n_wall += 1
    header = [ln for ln in path.read_text(encoding="utf-8").splitlines() if ln.startswith(";")]
    path.write_text("\n".join(header + ["".join(r) for r in grid]) + "\n", encoding="utf-8")
    print("nowe ściany:", n_wall, "nowe przejścia:", n_free)


if __name__ == "__main__":
    main()
