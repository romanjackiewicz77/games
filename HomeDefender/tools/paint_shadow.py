"""Dodaje strefy cienia 'S' z pomalowanego pliku edycji (cyjan #00FFFF) do pliku mapy.

Użycie (z folderu HomeDefender):
    python tools/paint_shadow.py maps/map_01.txt maps/map_01_preview.png maps/map_01_edit.png
Cień trafia tylko na kafelki podłogi '.'; istniejące 'S' są najpierw czyszczone.
"""
import sys
from pathlib import Path

import cv2
import numpy as np

from map_preview import read_map

MIN_COVER = 0.15
TOL = 40
CYAN_BGR = np.array((255, 255, 0))


def main() -> None:
    path = Path(sys.argv[1])
    meta, rows = read_map(path)
    tile = float(meta["tile_cm"]) * float(meta["px_per_cm"])
    prev = cv2.imread(sys.argv[2]).astype(int)
    img = cv2.imread(sys.argv[3]).astype(int)
    changed = np.abs(img - prev).sum(axis=2) > 60
    mask = np.all(np.abs(img - CYAN_BGR) <= TOL, axis=2) & changed
    grid = [list(r.replace("S", ".")) for r in rows]
    count = 0
    for r, line in enumerate(grid):
        for c, old in enumerate(line):
            y0, y1 = int(r * tile), int((r + 1) * tile)
            x0, x1 = int(c * tile), int((c + 1) * tile)
            area = (y1 - y0) * (x1 - x0)
            if old == "." and mask[y0:y1, x0:x1].sum() / area >= MIN_COVER:
                grid[r][c] = "S"
                count += 1
    header = [ln for ln in path.read_text(encoding="utf-8").splitlines() if ln.startswith(";")]
    path.write_text("\n".join(header + ["".join(r) for r in grid]) + "\n", encoding="utf-8")
    exact = cv2.morphologyEx(mask.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
    out = np.zeros((*exact.shape, 4), np.uint8)
    soft = cv2.GaussianBlur(exact.astype(np.float32), (0, 0), 6)
    out[..., 3] = np.clip(soft * 255, 0, 255).astype(np.uint8)
    shadow_path = path.with_name(path.stem + "_shadow.png")
    cv2.imwrite(str(shadow_path), out)
    print("S tiles:", count, "cyan px:", int(mask.sum()), "->", shadow_path.name)


if __name__ == "__main__":
    main()
