--[[
================================================================================
YouTube | Edge — automatyczne przypisywanie i przywracanie okna w OBS Studio
================================================================================

CO ROBI SKRYPT:
  - Wyszukuje otwarte okno Microsoft Edge z kartą/oknem zawierającym "youtube"
    w tytule i przypisuje je do źródła obrazu oraz źródła dźwięku aplikacji.
  - Wyłącza przechwytywanie dźwięku w źródle obrazu (capture_audio = false),
    jeśli istnieje osobne źródło audio, aby uniknąć podwójnego dźwięku.
  - Monitoruje okno co 1500 ms (oraz przy zmianie sceny i starcie skryptu):
    gdy przeglądarka zostanie zamknięta i ponownie otwarta, wymusza odświeżenie
    źródła dźwięku, dzięki czemu OBS ponownie podłącza przechwytywanie audio
    do nowego procesu przeglądarki (nawet przy identycznym tytule okna).

JAK USTAWIĆ W OBS STUDIO:
  1. Utwórz scenę o dokładnej nazwie:
       YouTube | Edge
  2. Dodaj do sceny dwa źródła o dokładnych nazwach:
       - "YouTube | obraz Edge"  -> typ: Przechwytywanie okna (Window Capture)
       - "YouTube | dźwięk Edge" -> typ: Przechwytywanie dźwięku aplikacji (BETA)
                                    (Application Audio Capture / WASAPI)
     Uwaga: nazwy źródeł muszą dokładnie zgadzać się ze zmiennymi poniżej
     (wielkość liter i polskie znaki mają znaczenie).
  3. W menu OBS otwórz: Narzędzia -> Skrypty -> "+" i wskaż ten plik .lua.
  4. Opcjonalnie wycisz globalne "Urządzenie audio" na czas nagrywania YouTube,
     jeśli chcesz nagrywać wyłącznie dźwięk ze źródła "YouTube | dźwięk Edge".

CO ZMIENIĆ DLA INNEJ PRZEGLĄDARKI (lub innej strony):
  1. Nazwa pliku wykonywalnego przeglądarki w funkcji find_youtube_window():
     Znajdź linię:
       if normalized:match(":msedge%.exe$") and normalized:find("youtube", 1, true) then
     Zamień ":msedge%.exe$" na odpowiedni proces (kropkę poprzedź "%"):
       - Google Chrome : ":chrome%.exe$"
       - Mozilla Firefox: ":firefox%.exe$"
       - Brave         : ":brave%.exe$"
       - Opera / GX    : ":opera%.exe$"
       - Vivaldi       : ":vivaldi%.exe$"
  2. Nazwy sceny i źródeł (opcjonalnie, na początku skryptu):
       - scene_name   -> nazwa Twojej sceny w OBS
       - video_source -> nazwa źródła obrazu (Window Capture)
       - audio_source -> nazwa źródła dźwięku aplikacji (Application Audio Capture)
  3. Słowo kluczowe w tytule okna (opcjonalnie):
     Jeśli chcesz dopasowywać inną stronę niż YouTube, zmień "youtube"
     (pisane małymi literami) w normalized:find("youtube", 1, true).
  4. Interwał i tryb dopasowania (opcjonalnie):
       - refresh_interval_ms = 1500 (częstotliwość sprawdzania w milisekundach)
       - match_title = 1 (0 = typ okna, 1 = tytuł okna, 2 = plik wykonywalny)
  5. Po zapisaniu zmian kliknij ikonę odświeżenia skryptu w Narzędzia -> Skrypty.
================================================================================
--]]

local obs = obslua
local scene_name = "YouTube | Edge"
local video_source = "YouTube | obraz Edge"
local audio_source = "YouTube | dźwięk Edge"
local match_title = 1
local refresh_interval_ms = 1500
local audio_active_window = nil

local function find_youtube_window(source, preferred_window)
    local properties = obs.obs_source_properties(source)
    if not properties then
        return nil
    end

    local windows = obs.obs_properties_get(properties, "window")
    local selected
    if windows then
        for index = 0, obs.obs_property_list_item_count(windows) - 1 do
            local window = obs.obs_property_list_item_string(windows, index)
            if window and not obs.obs_property_list_item_disabled(windows, index) then
                local normalized = window:lower()
                if normalized:match(":msedge%.exe$") and normalized:find("youtube", 1, true) then
                    selected = selected or window
                    if window == preferred_window then
                        selected = window
                        break
                    end
                end
            end
        end
    end

    obs.obs_properties_destroy(properties)
    return selected
end

local function update_window(source, settings, window, separate_audio, force_rebind)
    local current_window = obs.obs_data_get_string(settings, "window")
    local change_window = current_window ~= window
    local change_priority = obs.obs_data_get_int(settings, "priority") ~= match_title
    local disable_audio = separate_audio and obs.obs_data_get_bool(settings, "capture_audio")

    if force_rebind and window ~= "" and not change_window then
        obs.obs_data_set_string(settings, "window", "")
        obs.obs_source_update(source, settings)
        change_window = true
    end

    if change_window or change_priority or disable_audio then
        obs.obs_data_set_string(settings, "window", window)
        obs.obs_data_set_int(settings, "priority", match_title)
        if separate_audio then
            obs.obs_data_set_bool(settings, "capture_audio", false)
        end
        obs.obs_source_update(source, settings)
    end
end

local function refresh_sources()
    local video = obs.obs_get_source_by_name(video_source)
    local audio = obs.obs_get_source_by_name(audio_source)
    if not video and not audio then
        audio_active_window = nil
        return
    end

    local probe_source = video or audio
    local probe_settings = obs.obs_source_get_settings(probe_source)
    local preferred = obs.obs_data_get_string(probe_settings, "window")
    obs.obs_data_release(probe_settings)

    local window = find_youtube_window(probe_source, preferred) or ""

    if video then
        local video_settings = obs.obs_source_get_settings(video)
        local video_window = window
        if video_window == "" then
            video_window = find_youtube_window(video, obs.obs_data_get_string(video_settings, "window")) or ""
        end
        update_window(video, video_settings, video_window, audio ~= nil, false)
        obs.obs_data_release(video_settings)
        obs.obs_source_release(video)
    end

    if audio then
        local audio_settings = obs.obs_source_get_settings(audio)
        local audio_window = find_youtube_window(audio, obs.obs_data_get_string(audio_settings, "window")) or window
        if audio_window == "" then
            audio_active_window = nil
            update_window(audio, audio_settings, "", false, false)
        else
            local needs_rebind = (audio_active_window == nil)
            update_window(audio, audio_settings, audio_window, false, needs_rebind)
            audio_active_window = audio_window
        end
        obs.obs_data_release(audio_settings)
        obs.obs_source_release(audio)
    else
        audio_active_window = nil
    end
end

function script_description()
    return "Automatycznie przypisuje i przywraca okno YouTube w Edge dla źródeł obrazu i dźwięku w OBS."
end

local function on_scene_changed(event)
    if event ~= obs.OBS_FRONTEND_EVENT_SCENE_CHANGED then
        return
    end

    local scene = obs.obs_frontend_get_current_scene()
    if scene then
        local is_youtube_scene = obs.obs_source_get_name(scene) == scene_name
        obs.obs_source_release(scene)
        if is_youtube_scene then
            refresh_sources()
        end
    end
end

function script_load()
    obs.obs_frontend_add_event_callback(on_scene_changed)
    obs.timer_add(refresh_sources, refresh_interval_ms)
    refresh_sources()
end

function script_unload()
    obs.timer_remove(refresh_sources)
    obs.obs_frontend_remove_event_callback(on_scene_changed)
end
