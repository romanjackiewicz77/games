# HomeDefender – zasady gry (wersja robocza)

Widok 2D z góry, Godot 4. Zasady oparte na SWAT Intruders; wartości oznaczone **(do ustalenia)** będziemy stroić pod grywalność.

## 1. Gracz: ruch i widoczność

- WSAD: ruch względem świata (góra/dół/lewo/prawo na ekranie), z delikatną bezwładnością przy ruszaniu i zmianie kierunku.
- Bieg: lewy Shift. Kucanie: lewy Ctrl.
- Prędkości chodu, biegu i kucania: **(do ustalenia)**.
- Hałas ruchu:
  - chód: ledwie słyszalny,
  - bieg: dobrze słyszalny, promień 400 px (chód 40 px, kucanie 0),
  - kucanie: cichy ruch (zasady **do ustalenia**).
- Kucanie: gracz widoczny o 50% mniej (przeciwnicy trudniej go identyfikują). Ikona gracza jest wtedy ciemniejsza.

## 2. Gracz: celowanie, zdrowie i sterowanie

- Mysz: celowanie, szybkie, bez opóźnień. Kursor w kształcie celownika.
- Zielona linia od lufy do kursora.
- LPM: strzał w kierunku kursora. PPM: granat.
- Zmiana broni: rolka myszy lub klawisze 1 (pistolet) i 2 (strzelba).
- Spacja: pauza.
- 100 HP. Trafienie odbiera graczowi 99% życia.

## 3. Broń i amunicja

- **Pistolet**
  - strzały pojedyncze (bez serii),
  - na start jest to jedyna broń,
  - na start 1 magazynek (8 naboi),
  - wersja z tłumikiem (po zdobyciu silencera).
- **Strzelba**
  - strzały pojedyncze, z rozrzutem,
  - pojemność 2 naboje.
- **Granaty** (PPM)
  - odbijają się od ścian (podstawowe zasady odbicia),
  - spadają na podłogę z odbiciem, maksymalnie 2 odbicia,
  - po zatrzymaniu od razu wybuchają.
- Trafienie pociskiem zabija przeciwnika.

## 4. Przedmioty na mapie

Ikona znika z mapy po podniesieniu. Gracz podnosi przedmiot, podchodząc do niego.

| Przedmiot | Ile / jak się pojawia | Efekt |
| --- | --- | --- |
| Magazynek | 1 losowo na mapie | +4 naboje |
| Apteczka (`apteczka.png`) | 1 losowo na mapie | pełne leczenie (możliwość przedłużenia gry) |
| Strzelba (`strzelba.png`) | 1 losowo na mapie | nowa broń, 2 naboje |
| Silencer | 1 losowo na mapie | przeciwnicy nie słyszą strzałów z pistoletu z tłumikiem |
| Magazynek po zabitym | z każdego zabitego przeciwnika | +2 naboje |

## 5. Interfejs, menu i oprawa

- Na dole ekranu: liczba naboi, rodzaj broni i HP.
- Menu startowe z ładnym obrazkiem w tle.
- Wyniki.
- Muzyka: nie generujemy, tylko przygotowujemy miejsce na dodanie jej na końcu.

## 6. Efekty dźwiękowe

- strzał z pistoletu,
- strzał z pistoletu z tłumikiem,
- strzał ze strzelby,
- wybuch granatu,
- odbicie granatu od ściany (delikatny dźwięk),
- kroki biegnącego gracza.

## 7. Mapy

- Mapa z pliku tekstowego: `#` ściana, `.` podłoga, `P` start, `F` mebel, `E` miejsce pojawienia się przeciwnika.
- Kafelek = 12 cm w rzeczywistości.
- Mapy powstają z rzutów technicznych przez narzędzia w Pythonie. Poprawki robi się przez kolorowanie podglądu.
- Meble blokują ruch. Pociski przebijają je z 35% szansą zatrzymania i tracą energię.
- Pociski znikają po trafieniu w ścianę lub po czasie.
- Pierwsza mapa: `maps/game_map_01.png`.

## 8. Przeciwnicy: typy i zachowanie

| | **Amator** | **Średniak** | **Zawodowiec** |
| --- | --- | --- | --- |
| Kolor | żółty | pomarańczowy | fioletowy |
| Unik pocisków | 0% | 10% | 20% |
| Dobra kryjówka | 15% | 85% | 100% |
| „Zapomina" strzelić | 30% | 15% | 0% |
| Strzał w zwolnionym tempie | 10% | 0% | 0% |
| Nagroda za zabicie | 10 pd | 20 pd | 40 pd |

- Szukają gracza, po znalezieniu strzelają z rozrzutem.
- Unikają pocisków gracza.
- Trafiony przeciwnik jest lekko odrzucany do tyłu, po czym znika z mapy. Zostaje plama krwi, która znika po 5 s.

## 9. Przeciwnicy: wykrywanie gracza

- **Wzrok**
  - gracz kucający jest widoczny o 50% mniej,
  - wizualizacja szukania, patrz sekcja 10.
- **Słuch**
  - przeciwnik może usłyszeć gracza: bieg, strzał, brak tłumika,
  - głośność maleje liniowo z odległością: 100% przy graczu → 0% na granicy promienia (bieg 400 px, chód 40 px); szansa usłyszenia przez przeciwnika zależy od głośności (dalej = mniej czujny),
  - po usłyszeniu pojawia się nad nim ikona **!** na 7 s,
  - jeśli przeciwnik usłyszał gracza i jednocześnie go widzi, ikona się nie pojawia.

## 10. Przeciwnicy: wizualizacja pola widzenia

- Pokazany jest kąt widzenia przeciwnika: blady czerwony wycinek, granice jako mocniejsze czerwone linie.
- Szukanie: kąt zależny od typu — Amator 35°, Średniak 55°, Zawodowiec 75°.
- Strzelanie: kąt zawężony — Amator 5°, Średniak 25°, Zawodowiec 75°.
- Wizualizacja nie przechodzi przez meble ani ściany.

## 11. Taktyka przeciwników (director)

- Ostrożne przeszukiwanie mieszkania, pomieszczenie po pomieszczeniu.
- Wchodzący grupą stosują techniki grup antyterrorystycznych.
- Reakcja na huk strzału: zdecydowane przejście w stronę strzału, z zachowaniem ostrożności.
- Reakcja na dźwięk ruchu gracza (zasady wykrywania **do ustalenia**).
- Zajmują różne pozycje wokół gracza (okrążanie, przyczajenie za rogiem).
- Strzelają naprzemiennie albo wszyscy naraz w salwach. Tryb zmienia się co 5-9 s.

## 12. Fale i rozwój

- Punkty doświadczenia (pd) są sumowane w całej grze (przydadzą się przy rozbudowie gry, np. ulepszeniach).
- Po pokonaniu wszystkich przeciwników:
  - +1 wygrana walka,
  - pełne leczenie,
  - +5% maks. HP,
  - premia 30 pd.
- 5 s odliczania do następnej fali, w której jest o 2 przeciwników więcej.

## Do rozstrzygnięcia

- Czy granaty mają limit i skąd się je bierze?
- Po zdobyciu strzelby: czy jej amunicja jest osobna od pistoletu (magazynki 2 i 4 naboje)?
- Czy silencer działa na stałe, czy ma ograniczoną liczbę strzałów?

## Taktyka ataku (kryjówki)
Po zauważeniu gracza przeciwnik z szansą zależną od typu (Amator 15%, Średniak 85%, Zawodowiec 100%) idzie za osłonę (bez linii widzenia do gracza), czeka 1–2,5 s, wychyla się na ok. 1,6 s, oddaje jeden strzał (czas zauważenia 0,08 s) i wraca do osłony. Bez osłony/miejsca do wychylenia walczy otwarcie.


## Grupa i lider
Przeciwnicy wchodzą grupą od dołu mapy. Najwyższy rangą (typ, potem najstarszy) jest liderem (czerwony). Poruszają się ostrożnie (70 px/s, rozglądają się, postoje 1 s), reszta trzyma szyk przy liderze. Po 20 s zabezpieczania lider oddelegowuje jednego do samotnego przeszukania obszaru 400–1000 px dalej: biała strzałka od lidera do celu znika po 4 s. Kolejne oddelegowanie co 20–30 s; nie w trakcie walki.


## Wejścia przeciwników
Mapa może mieć kilka wejść (znak E). Fala 1 pojawia się tylko w jednym wejściu (losowym), każda kolejna fala we wszystkich wejściach naraz (grupa dzielona równo).


Na mapie: niebieskie pola (P) = możliwe miejsca startu gracza (losowane), czerwone pola (E) = wejścia przeciwników. Lewe wejście jest otwarte przez ścianę do wnętrza.

Patrol: co 8–16 s szukający gwałtownie obraca się tyłem do kierunku marszu i patrzy tam przez 4 s (w ataku/alercie nie). HUD pokazuje liczbę przeciwników pozostałych do zabicia.

## Pamięć pomieszczeń i wysoka czujność
Mapa jest dzielona automatycznie na pomieszczenia (ok. 10). Grupa pamięta, kiedy w którym ktoś był; lider i oddelegowany idą do najdawniej nieodwiedzonych. Pierwsze oddelegowanie po 10 s. Strzałka oddelegowania: ciemna zieleń, przezroczystość 50%. Po wejściu do nowego pomieszczenia (nikt tam nie był 90 s) jeden Średniak/Zawodowiec (nie zwiadowca) wchodzi na 20 s w tryb dużej czujności: pole widzenia ×2, staje w punkcie z najlepszą widocznością i rozgląda się dookoła. Jednocześnie tylko jeden; alert/atak przerywa.

Łóżka (pola B na mapie): blokują ruch i pociski jak meble, ale przez nie widać na 20% zasięgu wzroku (140 px od patrzącego); dalej łóżko zasłania.

Reakcja na strzał/hałas: przeciwnik idzie w tamtą stronę, ale zatrzymuje się w bezpiecznej odległości 250–350 px od źródła, patrzy na nie 3 s i wraca do patrolu.

Średniak i Zawodowiec oddają strzał natychmiast po zauważeniu gracza (obrót w stronę gracza + strzał, bez czekania na turę dyrektora); dopiero potem idą do osłony. Amator tego nie robi.

## Sprytniejsze AI (v2.0)
- **Flankowanie**: gdy gracz stoi w miejscu >8 s (ruch <60 px), 1–2 przeciwników (nie lider) okrąża go bocznym punktem ~280 px od gracza (8 s, co 10 s).
- **Limit ognia**: w trybie salw strzela maks. 3 przeciwników naraz (rotacja co turę).
- **Pamięć ostatniej pozycji**: po zgubieniu gracza przeciwnik sprawdza ostatnie miejsce, potem do 220 px dalej w kierunku, w którym gracz uciekał.
- **Ciała**: zabity przeciwnik zostawia „ślad" na 60 s; kto go zobaczy (≤350 px, w polu widzenia) krzyczy „Man down!", a grupa w zasięgu 600 px idzie na miejsce.
- **Adaptacja**: dyrektor liczy czas gracza w pomieszczeniach; zwiadowcy/lider częściej wybierają pokoje, w których gracz spędza dużo czasu (bonus do 60 s).
- **Fair play**: Amator ma min. 0,6 s do pierwszego strzału; rozrzut rośnie z dystansem (od 500 px do ×2 przy 1000 px).

- **Strzał z dystansu**: przeciwnik, który widzi gracza, stoi w miejscu i strzela z maksymalnej odległości (nie podchodzi).

- **Wzmocnienie po strzale**: po pierwszym wykrytym strzale gracza przeciwnicy dostają jednorazowo +40% do: zasięgu wezwania grupy (600 px), czasu utraty celu (4,5 s), dokładności (mniejszy rozrzut) i limitu strzelców w salwie (3). Trwa do zabicia wszystkich przeciwników fali; nowa fala zaczyna bez wzmocnienia.

## Etap 5 – zaimplementowane (założenia do potwierdzenia)
- Pistolet 8 naboi na start; strzelba: pojemność 2, **osobna amunicja (łuski)**, 6 śrucin ±9°, zasięg ok. 600 px, przeładowanie 0,6 s; rolka myszy / klawisze 1, 2.
- Granat (PPM): **2 na start, bez dodatkowych**; rzut w kierunku kursora (siła ~ odległość), toczy się z tarciem, 2 odbicia od ścian (3. = wybuch), wybucha po zatrzymaniu; promień zabicia 140 px (z linią widzenia, **zabija też gracza**), przeciwnicy w 900 px słyszą wybuch (aktywuje wzmocnienie +40%).
- Przedmioty (po 1 losowo na mapie): magazynek +4, apteczka (pełne HP), strzelba (+2 łuski i przełączenie), silencer (**na stałe**: strzały pistoletem są niesłyszalne). Zabity przeciwnik zostawia magazynek +2.
- Ikony rysowane kodem (brak plików apteczka.png / strzelba.png w repo).

- Strzelba: **20 śrucin**, każda wielkości odprysku ściany (2,5–5 px). Apteczkę można podnieść tylko przy HP < 100%.

- Ikona apteczki: `items/apteczka.png` (podmieniasz plik = zmieniasz ikonę).

- Granat: krótsze odbicia (tarcie 700 px/s², po odbiciu zostaje 40% prędkości, max zasięg rzutu ok. 300 px).

## Tarcza po pojawieniu si�
Przez pierwsze 5 s od pojawienia si� przeciwnika nie mo�na zabi� (pociski i granat nie dzia�aj�). Miga na niebiesko/bia�o.

## Dropy z przeciwnik�w
Zabity przeciwnik zostawia losowo (po 1/3): magazynek (+2), granat (+1, bez limitu) lub naboje do strzelby (+2, max 2).

## Dropy (zmiana) i granaty przeciwnik�w
Drop: magazynek 50%, naboje do strzelby 35%, granat 15%.
Ka�dy przeciwnik ma 1 granat. Rzuca go, gdy widzi gracza z 170�330 px (po 5 s tarczy). Tylko jeden rzut na 12�20 s (nie wszyscy naraz). Granat przeciwnika rani tylko gracza, nie przeciwnik�w i nie wywo�uje boostu.

## Strzelba i �mier� gracza
�ruciny lec� z po�ow� pr�dko�ci (1850 px/s), ale �yj� 0,5 s, czyli zasi�g ok. 925 px (wcze�niej 740). Po �mierci gracza zostaje na sta�e plama krwi.

Wybuch granatu (tak�e przeciwnika) zabija gracza w promieniu 140 px z lini� widzenia, niezale�nie od HP.

Zasi�g rzutu granatem +50%: gracz ok. 450 px (by�o 300), przeciwnik rzuca z 170�495 px.

Granat gracza spada dok�adnie w miejscu kursora (do 450 px); dalej leci na maksymalny zasi�g w stron� kursora.

Drop z przeciwnika wylatuje po �uku 25�75 px od miejsca �mierci (0,35 s), nie mo�na go podnie�� w locie; l�duje tylko na wolnym polu.

## Fale (etap 6, cz�� 1)
Po zabiciu wszystkich przeciwnik�w: +1 wygrana, +30 pd, +5% maks. HP, pe�ne leczenie, 5 s odliczania, potem nast�pna fala z o 2 przeciwnik�w wi�cej (start 2). Fala 1: jedno wej�cie, kolejne: wszystkie. HUD pokazuje numer fali i wygrane. Uwaga: obra�enia od trafienia to procent maks. HP, wi�c +5% maks. HP nie zwi�ksza realnie wytrzyma�o�ci (do decyzji).

Od 8. fali wszyscy przeciwnicy s� Zawodowcami.

Zasi�g rzutu granatem +25%: gracz do 560 px, przeciwnik 170�620 px.

## v2.0 – etap 6 (fale, nowe typy, dźwięk, menu)
- Nowi przeciwnicy: Pancerny (2 trafienia, od fali 2), Szturmowiec (strzelba, zbliża się, od fali 3), Snajper (laser 1,2 s, duży zasięg, od fali 4). Od fali 8 pula: Zawodowiec, Pancerny, Szturmowiec, Snajper.
- Wynik i combo (4 s, do x5); cicha eliminacja nożem (F) = x2.
- Zdarzenia od fali 3 (~40%): ciemność (przeciwnicy widzą krócej) lub alarm (posiłki ze wszystkich wejść).
- Dźwięki generowane w kodzie (sfx.gd), wstrząs kamery, hit-stop, czerwony łuk kierunku trafienia.
- Menu startowe, wynik końcowy i rekord (user://best.cfg). R = restart bez menu.
