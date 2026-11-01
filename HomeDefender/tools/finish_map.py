"""Dokańcza szkic mapy: meble (F), zewnętrze jako ściana, start gracza (P) i punkty przeciwników (E).

Użycie (z folderu HomeDefender):
    python tools/plan_to_map.py maps/game_map_01.png --out maps/map_01.txt --roi 250,95,1650,1085 --px-per-cm 1.0
    python tools/finish_map.py maps/map_01.txt
Współrzędne to (kolumna, wiersz) z podglądu: python tools/map_preview.py maps/map_01.txt
"""
import sys
from collections import deque
from pathlib import Path

# meble są malowane ręcznie na podglądzie: python tools/apply_edits.py maps/map_01.txt maps/map_01_edit.png
FURNITURE: list[tuple[int, int, int, int]] = []
# dodatkowe ściany zamykające przeciek na zewnątrz: (kol0, wiersz0, kol1, wiersz1)
EXTRA_WALLS = [(1, 1, 6, 35)]
PLAYER = (77, 75)
ENEMIES = [(15, 40), (40, 45), (65, 30), (90, 15), (120, 45), (100, 70), (30, 8), (45, 80)]


def main() -> None:
    path = Path(sys.argv[1])
    lines = path.read_text(encoding="utf-8").splitlines()
    header = [ln for ln in lines if ln.startswith(";")]
    grid = [list(ln) for ln in lines if ln and not ln.startswith(";")]
    rows, cols = len(grid), len(grid[0])
    for r in range(rows):
        for c in range(cols):
            if grid[r][c] in "PFE":
                grid[r][c] = "."

    for c0, r0, c1, r1 in EXTRA_WALLS:
        for r in range(r0, r1 + 1):
            for c in range(c0, c1 + 1):
                grid[r][c] = "#"

    # wnętrze: zalewanie od startu gracza i punktów przeciwników; reszta podłogi to zewnętrze
    reach = set()
    queue = deque([(PLAYER[1], PLAYER[0])] + [(r, c) for c, r in ENEMIES])
    while queue:
        r, c = queue.popleft()
        if (r, c) in reach or not (0 <= r < rows and 0 <= c < cols) or grid[r][c] != ".":
            continue
        reach.add((r, c))
        queue.extend([(r + 1, c), (r - 1, c), (r, c + 1), (r, c - 1)])
    seen = {(r, c) for r in range(rows) for c in range(cols) if grid[r][c] == "." and (r, c) not in reach}
    for r, c in seen:
        grid[r][c] = "#"

    for c0, r0, c1, r1 in FURNITURE:
        for r in range(r0, r1 + 1):
            for c in range(c0, c1 + 1):
                if grid[r][c] == ".":
                    grid[r][c] = "F"
    for c, r in ENEMIES:
        grid[r][c] = "E"
    grid[PLAYER[1]][PLAYER[0]] = "P"

    path.write_text("\n".join(header + ["".join(r) for r in grid]) + "\n", encoding="utf-8")
    print(f"zewnętrze: {len(seen)} kafelków, meble: {sum(row.count('F') for row in grid)}")


if __name__ == "__main__":
    main()
