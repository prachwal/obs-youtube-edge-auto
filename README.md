# YouTube | Edge — automatyczne przywracanie źródła obrazu i dźwięku w OBS Studio

Skrypt Lua (`youtube_edge_auto.lua`) dla **OBS Studio**, który automatycznie wyszukuje okno przeglądarki **Microsoft Edge** z otwartym YouTube i przypisuje je do źródeł obrazu oraz dźwięku aplikacji.

Rozwiązuje typowy problem w OBS, w którym po zamknięciu i ponownym otwarciu przeglądarki źródło **Przechwytywanie dźwięku aplikacji (BETA)** (`wasapi_process_output_capture`) traci powiązanie z nowym procesem przeglądarki — nawet jeśli tytuł okna jest identyczny jak wcześniej.

---

## Jak działa skrypt

1. **Wyszukiwanie okna** (`find_youtube_window`)
   Przeszukuje listę dostępnych okien i wybiera okno kończące się na `:msedge.exe`, którego tytuł zawiera `youtube` (bez rozróżniania wielkości liter). Jeśli dotychczasowe okno nadal istnieje, ma ono pierwszeństwo.
2. **Konfiguracja źródła obrazu** (`YouTube | obraz Edge`)
   Ustawia znalezione okno, tryb dopasowania `priority = 1` oraz wyłącza wbudowane przechwytywanie dźwięku (`capture_audio = false`), jeśli w OBS istnieje osobne źródło audio — zapobiega to dublowaniu dźwięku.
3. **Automatyczne przywracanie źródła dźwięku** (`YouTube | dźwięk Edge`)
   - Gdy okno YouTube w Edge zostanie zamknięte, skrypt czyści przypisane okno (`""`) i resetuje stan `audio_active_window`.
   - Po ponownym otwarciu Edge z YouTube skrypt wykrywa powrót okna i wymusza ponowne podpięcie (`force_rebind`: chwilowe wyczyszczenie ustawienia `window` + `obs_source_update`, a następnie ponowne ustawienie okna), dzięki czemu OBS zaczyna przechwytywać dźwięk z nowego procesu `msedge.exe`.
4. **Ciągłe monitorowanie**
   Odświeżanie uruchamia się:
   - przy załadowaniu skryptu (`script_load`),
   - cyklicznie co **1500 ms** (`obs.timer_add`),
   - po przełączeniu na scenę `YouTube | Edge` (`OBS_FRONTEND_EVENT_SCENE_CHANGED`).

---

## Wymagania

- **OBS Studio** (Windows, z obsługą skryptów Lua i źródła *Przechwytywanie dźwięku aplikacji (BETA)*).
- **Microsoft Edge** (domyślnie; możliwość łatwej zmiany na inną przeglądarkę).

---

## Instalacja i konfiguracja w OBS Studio

1. Pobierz plik `youtube_edge_auto.lua` (np. do folderu ze skryptami OBS).
2. W OBS Studio utwórz scenę o dokładnej nazwie:
   ```text
   YouTube | Edge
   ```
3. Dodaj do sceny dwa źródła o **dokładnych nazwach**:
   - **`YouTube | obraz Edge`** — typ: **Przechwytywanie okna** (*Window Capture*)
   - **`YouTube | dźwięk Edge`** — typ: **Przechwytywanie dźwięku aplikacji (BETA)** (*Application Audio Capture / WASAPI*)
   > Nazwy muszą dokładnie odpowiadać wartościom w skrypcie (wielkość liter i polskie znaki mają znaczenie).
4. Otwórz w OBS: **Narzędzia → Skrypty**.
5. Kliknij **`+`** i wskaż plik `youtube_edge_auto.lua`.
6. *(Opcjonalnie)* Jeśli chcesz nagrywać wyłącznie dźwięk z karty YouTube bez innych dźwięków systemu, wycisz w mikserze OBS globalne **Urządzenie audio**.

---

## Przykład użycia (scenariusz krok po kroku)

1. Uruchamiasz OBS Studio i przełączasz się na scenę **`YouTube | Edge`** (przeglądarka Edge może być jeszcze zamknięta).
2. Otwierasz Microsoft Edge i uruchamiasz dowolny film na YouTube (np. `https://www.youtube.com/watch?v=...`).
3. W ciągu maksymalnie **1,5 sekundy** skrypt wykrywa okno z `youtube` w tytule i `:msedge.exe` na końcu:
   - źródło `YouTube | obraz Edge` zaczyna pokazywać okno Edge,
   - źródło `YouTube | dźwięk Edge` zaczyna odbierać dźwięk w mikserze OBS.
4. Zamykasz okno Edge (np. kończysz oglądanie lub restartujesz przeglądarkę).
   - Skrypt wykrywa brak okna i czyści powiązanie źródeł.
5. Otwierasz Edge ponownie i włączasz ten sam lub inny film na YouTube.
   - Skrypt automatycznie wymusza odświeżenie źródła `YouTube | dźwięk Edge` i przywraca przechwytywanie dźwięku dla nowego procesu przeglądarki — bez ręcznego wchodzenia we właściwości źródła w OBS.

---

## Dostosowanie do innej przeglądarki lub strony

Wszystkie główne parametry znajdują się na początku pliku `youtube_edge_auto.lua` oraz w funkcji `find_youtube_window`:

### 1. Zmiana przeglądarki

W funkcji `find_youtube_window` znajdź linię:

```lua
if normalized:match(":msedge%.exe$") and normalized:find("youtube", 1, true) then
```

Zamień `:msedge%.exe$` na nazwę pliku wykonywalnego wybranej przeglądarki (kropkę przed `exe` poprzedź znakiem `%`):

| Przeglądarka | Wzorzec do wpisania |
| :--- | :--- |
| Microsoft Edge *(domyślnie)* | `:msedge%.exe$` |
| Google Chrome | `:chrome%.exe$` |
| Mozilla Firefox | `:firefox%.exe$` |
| Brave | `:brave%.exe$` |
| Opera / Opera GX | `:opera%.exe$` |
| Vivaldi | `:vivaldi%.exe$` |

Przykład dla Google Chrome:

```lua
if normalized:match(":chrome%.exe$") and normalized:find("youtube", 1, true) then
```

### 2. Zmiana nazw sceny i źródeł

Na początku skryptu możesz dopasować nazwy do własnej konfiguracji OBS:

```lua
local scene_name = "YouTube | Edge"
local video_source = "YouTube | obraz Edge"
local audio_source = "YouTube | dźwięk Edge"
```

### 3. Zmiana dopasowywanej strony lub aplikacji

Aby skrypt szukał innego serwisu niż YouTube, zmień tekst `"youtube"` (zapisany małymi literami) w wywołaniu:

```lua
normalized:find("youtube", 1, true)
```

np. na `"twitch"` lub `"spotify"`.

### 4. Częstotliwość sprawdzania i tryb dopasowania okna

```lua
local match_title = 1             -- 0 = typ okna, 1 = tytuł okna, 2 = plik wykonywalny
local refresh_interval_ms = 1500  -- interwał sprawdzania w milisekundach
```

Po każdej modyfikacji pliku kliknij ikonę odświeżenia skryptu w oknie **Narzędzia → Skrypty** w OBS Studio.
