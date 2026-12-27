# Plan: kooperacja online (2–4 graczy) – HomeDefender

Status: tylko plan, nic jeszcze nie zrobione.

## Założenia
- Wbudowany multiplayer Godot (ENet, `MultiplayerAPI`), bez zewnętrznego serwera.
- Host prowadzi całą symulację (wrogowie, drony, granaty, fale, dropy). Klienci wysyłają wejście i zdarzenia.
- 2–4 graczy. Łączenie przez IP i port (LAN lub Radmin/Hamachi/Tailscale). Steam/relay ewentualnie później.

## Etapy
1. **Lista graczy** zamiast jednego `player` (grupa `"players"`): AI wrogów, drony, kamikadze, zwiadowca, granaty, widoczność, cień, latarka, HUD. Gra nadal działa jak solo.
2. **Lobby i połączenie**: menu HOST / JOIN (pole IP), ekran oczekiwania, START, mapę wybiera host, sprawdzenie wersji gry.
3. **Synchronizacja graczy**: pozycja, kąt celowania, broń, HP, ekwipunek (ok. 20 razy/s, interpolacja).
4. **Strzelanie i obrażenia**: klient wysyła zdarzenie (RPC), host rozstrzyga trafienia.
5. **Wrogowie i fale** u klienta: host liczy, klienci rysują stan.
6. **Granaty, miny, drony, dym**: synchronizacja obiektów i zdarzeń.
7. **Śmierć, koniec gry, dopracowanie**: obserwowanie kolegów, koniec gdy zginą wszyscy, skalowanie liczby wrogów.

## Do ustalenia przed startem
- Tylko LAN/IP, czy też Steam?
- Czy gracze mają się wskrzeszać (np. po przejściu fali)?
- Dropy: każdy dla siebie, czy przekazywanie?
- Czat / pingi na mapie (opcjonalnie).

## Ryzyka
- Największe: AI napisane pod jednego gracza (etap 1).
- Opóźnienia (wygładzanie ruchu), rozłączenia, ta sama wersja u wszystkich.
- Nie da się przetestować bez dwóch instancji gry.

## Szacunek kosztu (jednostka = mała zmiana, np. granat dymny)
| Etap | Jednostki |
|---|---|
| 1 | 8–15 |
| 2 | 3–5 |
| 3 | 3–5 |
| 4 | 4–6 |
| 5 | 8–12 |
| 6 | 6–10 |
| 7 | 4–6 |
| Poprawki po testach | 10–20 |
| **Razem** | **ok. 45–80** |

Wersja okrojona (etapy 1–4, 2 graczy, bez granatów/dronów): ok. 20–30.

## Proponowany pierwszy krok
Etap 1 (lista graczy), ok. 8–15 jednostek.
