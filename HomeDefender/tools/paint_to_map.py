"""Nanosi pomalowany podgląd (meble, start gracza, wejścia wrogów) na plik mapy.

Użycie (z folderu HomeDefender):
    python tools/paint_to_map.py maps/map_02.txt maps/map_02_preview.png maps/map_02_edit.png

Kolory: #FF00FF -> mebel 'F', #FF0000 -> wejście wrogów 'E', #0000FF -> start gracza 'P'.
Łóżka (BEDS) to prostokąty (kol0, wiersz0, kol1, wiersz1), w których meble zmieniają się na 'B'.
Podłoga nieosiągalna ze startu gracza i wejść zamienia się w ścianę (zewnętrze).
"""
import sys
from collections import deque
from pathlib import Path

import cv2
import numpy as np

from map_preview import read_map

BEDS = [(15, 7, 25, 15), (4, 17, 12, 24), (13, 33, 23, 42), (93, 7, 103, 15)]
MIN_COVER = 0.15
TOL = 40
# kolory w BGR
PAINTS = {"F": (255, 0, 255), "E": (0, 0, 255), "P": (255, 0, 0), "S": (255, 255, 0)}


def main() -> None:
    path = Path(sys.argv[1])
    meta, rows = read_map(path)
    tile = float(meta["tile_cm"]) * float(meta["px_per_cm"])
    prev = cv2.imread(sys.argv[2]).astype(int)
    img = cv2.imread(sys.argv[3]).astype(int)
    changed = np.abs(img - prev).sum(axis=2) > 60
    masks = {ch: np.all(np.abs(img - np.array(c)) <= TOL, axis=2) & changed for ch, c in PAINTS.items()}
    grid = [list(r) for r in rows]
    for r, line in enumerate(grid):
        for c, old in enumerate(line):
            y0, y1 = int(r * tile), int((r + 1) * tile)
            x0, x1 = int(c * tile), int((c + 1) * tile)
            area = (y1 - y0) * (x1 - x0)
            counts = {ch: int(m[y0:y1, x0:x1].sum()) for ch, m in masks.items()}
            best = max(counts, key=counts.get)
            if counts[best] / area >= MIN_COVER:
                if best == "S":
                    if old == ".":
                        grid[r][c] = "S"
                else:
                    grid[r][c] = best if best != "F" or old != "P" else old
    for c0, r0, c1, r1 in ([] if path.stem == "map_04" else BEDS):
        for r in range(r0, r1 + 1):
            for c in range(c0, c1 + 1):
                if grid[r][c] == "F":
                    grid[r][c] = "B"
    n_rows, n_cols = len(grid), len(grid[0])
    seeds = [(r, c) for r in range(n_rows) for c in range(n_cols) if grid[r][c] in "PE"]
    reach = set()
    queue = deque(seeds)
    while queue:
        r, c = queue.popleft()
        if (r, c) in reach or not (0 <= r < n_rows and 0 <= c < n_cols) or grid[r][c] not in ".PES":
            continue
        reach.add((r, c))
        queue.extend([(r + 1, c), (r - 1, c), (r, c + 1), (r, c - 1)])
    outside = 0
    for r in range(n_rows):
        for c in range(n_cols):
            if grid[r][c] in ".S" and (r, c) not in reach:
                grid[r][c] = "#"
                outside += 1
    header = [ln for ln in path.read_text(encoding="utf-8").splitlines() if ln.startswith(";")]
    path.write_text("\n".join(header + ["".join(r) for r in grid]) + "\n", encoding="utf-8")
    flat = "".join("".join(r) for r in grid)
    print({k: flat.count(k) for k in "#.FBPES"}, "zewnętrze:", outside)


if __name__ == "__main__":
    main()
