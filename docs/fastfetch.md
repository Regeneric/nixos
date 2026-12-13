# Fastfetch 2.71.0

## 1. Plik konfiguracyjny

Plik: `~/.config/fastfetch/config.jsonc`

Home Manager: `programs.fastfetch.settings`

| Pole | Typ | Znaczenie |
|---|---|---|
| `$schema` | URI (string) | Schemat dla walidatora i autouzupełniania edytora. |
| `logo` | obiekt, string lub `null` | Logo i jego układ; string jest skrótem nazwy/ścieżki, `null` wyłącza logo. |
| `general` | obiekt | Ustawienia działania i detekcji. |
| `display` | obiekt | Sposób prezentacji danych. |
| `modules` | lista stringów i obiektów | Moduły wykonywane w podanej kolejności. |

Przykład JSONC:

```jsonc
{
  "$schema": "https://raw.githubusercontent.com/fastfetch-cli/fastfetch/2.71.0/doc/json_schema.json",
  "logo": { "type": "builtin", "source": "nixos" },
  "modules": ["title", "separator", "os", "kernel", "cpu", "memory"]
}
```

`bool`: `true` / `false`; `int`: liczba całkowita; `string`: tekst; `—`: brak wartości domyślnej w schemacie.

## 2. Logo

### 2.1. `logo.type`

| Wartość | Opis |
|---|---|
| `auto` | Automatyczny wybór; przy podanym źródle próbuje rozpoznać wbudowane logo, następnie plik. |
| `builtin` | Wbudowany logotyp ASCII. |
| `small` | Mniejsza wersja logotypu ASCII, jeśli istnieje. |
| `file` | Tekst z pliku z interpretacją oznaczeń kolorów. |
| `file-raw` | Tekst z pliku bez interpretacji kolorów Fastfetch. |
| `data` | Tekst bezpośrednio w `source`, z interpretacją kolorów. |
| `data-raw` | Tekst z `source` bez interpretacji kolorów. |
| `command-raw` | Wyświetla tekst uzyskany z polecenia. |
| `sixel` | Renderowanie obrazu protokołem Sixel. |
| `kitty` | Przesyła grafikę w protokole Kitty. |
| `kitty-direct` | Terminal sam odczytuje wskazany plik graficzny. |
| `kitty-icat` | Używa zewnętrznego `kitten icat`; potrzebny program `kitten`. |
| `iterm` | Renderowanie protokołem obrazów iTerm. |
| `chafa` | Zamienia obraz na kolorowe znaki terminalowe. |
| `raw` | Wysyła surowe dane graficzne. |
| `spin` | Obracany logotyp tekstowy; animacja przy `--watch`. |
| `none` | Nie wyświetla logo. |

Domyślnie: `auto`. Dostępność protokołów zależy od kompilacji i emulatora terminala.

### 2.2. `logo` — rozmiar i układ

| Opcja (w `logo`) | Wartości | Domyślnie | Działanie |
|---|---|---|---|
| `source` | string | automatycznie | Nazwa logo, ścieżka do pliku, tekst lub polecenie, zależnie od typu. |
| `width` | int ≥ 1 lub `null` | `null` | Szerokość w kolumnach terminala. |
| `height` | int ≥ 1 lub `null` | `null` | Wysokość w wierszach terminala. |
| `position` | `auto`, `left`, `right`, `top` | `left` | Położenie logo; `auto` przenosi logo na górę, jeśli nie można pozostawić 32 kolumn na moduły. |
| `padding.top` | int ≥ 0 | — | Odstęp nad logo. |
| `padding.bottom` | int ≥ 0 | — | Odstęp pod logo; działa przy `position = "top"`. |
| `padding.left` | int ≥ 0 | — | Odstęp z lewej. |
| `padding.right` | int ≥ 0 | — | Odstęp z prawej. |
| `printRemaining` | bool | `true` | Dorysowuje resztę logo, gdy jest wyższe od listy modułów. |
| `preserveAspectRatio` | bool | `false` | Zachowanie proporcji, opcja obsługiwana wyłącznie przez protokół iTerm. |
| `cache` | `true`, `false`, `"regen"` | `true` | Używa cache, omija cache lub wymusza ponowne renderowanie. |
| `animationFrame` | int | `1` | Numer klatki od 1; liczby ujemne od końca, `0` odtwarza animację w protokole Kitty. |
| `color."1"` … `color."9"` | kolor lub `null` | — | Nadpisuje dziewięć indeksów kolorów logo tekstowego. |

### 2.3. Animacja `spin`

| Opcja | Wartości | Działanie |
|---|---|---|
| `spin.speed.perFrame` | liczba od −360 do 360 | Obrót w stopniach na klatkę; znak określa kierunek, 0 oznacza brak jawnej wartości (domyślnie 0); gdy obie prędkości są zerowe, stosowane jest 10° na klatkę. |
| `spin.speed.perRound` | liczba od −3600 do 3600 | Czas pełnego obrotu w sekundach; znak zmienia kierunek. Domyślnie 0. Ma pierwszeństwo przed `perFrame`. |
| `spin.tilt` | liczba od −80 do 80 | Pochylenie wirtualnej kamery; domyślnie 0. |
| `spin.angle` | liczba od 0 do 360 | Początkowa faza obrotu (0 = 360); domyślnie 0. Bez `--watch` widoczna jest ta klatka. |

### 2.4. `chafa`

| Opcja | Wartości | Działanie |
|---|---|---|
| `chafa.fgOnly` | bool | Używa jedynie kolorów pierwszego planu; domyślnie `false`. |
| `chafa.symbols` | string | Wybiera zestaw znaków użytych do aproksymacji obrazu. |
| `chafa.colorSpace` | `RGB`, `DIN99D` | Szybka przestrzeń RGB albo dokładniejsza percepcyjnie DIN99D. |
| `chafa.ditherMode` | `NONE`, `ORDERED`, `DIFFUSION` | Brak ditheringu, wzorzec uporządkowany lub dyfuzja błędu; istotne przy ograniczonych paletach. |
| `chafa.canvasMode` | patrz poniżej | Określa paletę renderowania. |

| `canvasMode` | Paleta |
|---|---|
| `TRUECOLOR` | 24-bit RGB. |
| `INDEXED_256` | 256 kolorów. |
| `INDEXED_240` | 240 kolorów, bez pierwszych 16 zależnych od terminala. |
| `INDEXED_16` | 16 kolorów ANSI. |
| `INDEXED_8` | 8 kolorów ANSI. |
| `INDEXED_16_8` | 16 kolorów tekstu i 8 kolorów tła. |
| `FGBG` | Domyślny kolor tekstu oraz tła. |
| `FGBG_BGFG` | Kolory domyślne oraz ich odwrócenie. |

## 3. General

| Opcja (w `general`) | Wartości | Domyślnie | Działanie |
|---|---|---|---|
| `thread` | bool | `true` | Osobne wątki dla zapytań HTTP. |
| `escapeBedrock` | bool | `true` | Wyjście z ograniczeń środowiska Bedrock Linux. |
| `playerName` | string | — | Wybiera odtwarzacz używany przez `media` i `player` (Linux). |
| `dsForceDrm` | `false`, `true`, `"sysfs-only"` | `false` | `false`: kolejno Wayland, X11 i DRM; `true`: libdrm, potem sysfs; `sysfs-only`: tylko `/sys/class/drm`. |
| `processingTimeout` | int w ms; `-1` bez limitu | `5000` | Maksymalny czas oczekiwania na procesy potomne. |
| `detectVersion` | bool | `true` | Włącza odczyt wersji programów; wyłączenie może przyspieszyć działanie. |
| `preload.lua` | string | — | Kod Lua wykonywany podczas wczytywania konfiguracji przed modułami. |

## 4. Display

### 4.1. Format globalny

| Opcja (w `display`) | Wartości | Domyślnie | Działanie |
|---|---|---|---|
| `stat` | bool lub int ≥ 1 (ms) | `false` | Pokazuje czas działania modułów; liczba filtruje krótkie pomiary. |
| `pipe` | bool | automatycznie | Wyłącza sekwencje sterujące dla wyjścia tekstowego. |
| `showErrors` | bool | `false` | Wyświetla błędy zamiast pomijać nieudane moduły. |
| `disableLinewrap` | bool | `true` | Wyłącza zawijanie wierszy na czas wykonywania. |
| `hideCursor` | bool | `true` według schematu | Chowa kursor podczas renderowania. |
| `separator` | string | `": "` | Znak/tekst między etykietą a wartością. |
| `brightColor` | bool | `true` | Wyróżnia jasnym kolorem etykiety, tytuł i ASCII. |
| `noBuffer` | bool | `false` | Wyłącza buforowanie stdout. |
| `constants` | lista stringów | — | Stałe do wykorzystania w formatach modułów. |
| `color` | kolor lub obiekt | — | Jeden kolor dla etykiet i tytułu albo indywidualne kolory. |
| `color.keys` | kolor | — | Kolor etykiet. |
| `color.title` | kolor | — | Kolor tytułu. |
| `color.output` | kolor | — | Kolor wartości. |
| `color.separator` | kolor | — | Kolor separatora. |

### 4.2. `display.key`

| Opcja | Wartości | Domyślnie | Działanie |
|---|---|---|---|
| `width` | int ≥ 0 | `0` | Po wydrukowaniu separatora ustawia kolumnę kursora względem szerokości logo. Wyrównuje wartości, nie separatory; 0 wyłącza przesuwanie. Zbyt mała wartość może nadpisać separator. |
| `paddingLeft` | int ≥ 0 | `0` | Lewy margines etykiet. |
| `type` | patrz tabela | `string` | Tekst i/lub ikona. |
| `language` | `null`, `en`, `ar`, `cs`, `de`, `es`, `fi`, `fr`, `gl`, `he`, `id`, `it`, `ja`, `ko`, `pl`, `pt`, `ru`, `tr`, `uk`, `vi`, `zh_CN`, `zh_TW` | `en` | Język wbudowanych etykiet; `null` oznacza detekcję locale. |

| `type` | Przykład |
|---|---|
| `none` | `NixOS` |
| `string` | `OS: NixOS` |
| `icon` | `❄: NixOS` |
| `both` / `both-1` | `❄ OS: NixOS` |
| `both-0` | `❄OS: NixOS` |
| `both-2` | `❄  OS: NixOS` |
| `both-3` | `❄   OS: NixOS` |
| `both-4` | `❄    OS: NixOS` |

Ikony przykładowe; rzeczywiste glify wymagają kompatybilnego Nerd Font.

### 4.3. `display.size`

| Opcja | Wartości | Domyślnie | Działanie |
|---|---|---|---|
| `binaryPrefix` | `iec`, `si`, `jedec` | `iec` | IEC: 1024 B = 1 KiB; SI: 1000 B = 1 kB; JEDEC: 1024 B = 1 KB. |
| `maxPrefix` | `B`, `kB`, `MB`, `GB`, `TB`, `PB`, `EB`, `ZB`, `YB` | `YB` | Największy dozwolony prefiks. |
| `ndigits` | int 0–9 | `2` | Miejsca po przecinku. |
| `spaceBeforeUnit` | `default`, `always`, `never` | — | Odstęp przed jednostką, np. `32 GiB` / `32GiB`. |

### 4.4. `display.temp`

| Opcja | Wartości | Domyślnie | Działanie |
|---|---|---|---|
| `unit` | `C`, `F`, `K`, `D` | `D` | Celsjusz, Fahrenheit, Kelvin, domyślnie Celsjusz. |
| `ndigits` | int 0–9 | `1` | Dokładność temperatury. |
| `spaceBeforeUnit` | `default`, `always`, `never` | — | Odstęp przed jednostką. |
| `color.green` | kolor | `green` | Stan chłodny. |
| `color.yellow` | kolor | `light_yellow` | Stan podwyższonej temperatury. |
| `color.red` | kolor | `light_red` | Stan gorący. |

Progi temperatury są konfigurowane w poszczególnych modułach poprzez `temp.green` i `temp.yellow` (w °C), nie w globalnym `display.temp`.

### 4.5. `display.percent`

| Opcja | Wartości | Domyślnie | Działanie |
|---|---|---|---|
| `type` | maska 0–255 lub lista unikalnych flag | `9` | Styl wartości procentowych. |
| `ndigits` | liczba 0–9 | `0` | Dokładność procentu. |
| `width` | int ≥ 0 | `0` | Szerokość pola liczbowego. |
| `spaceBeforeUnit` | `default`, `always`, `never` | — | Odstęp przed `%`. |
| `color.green` | kolor | `green` | Kolor stanu korzystnego. |
| `color.yellow` | kolor | `light_yellow` | Kolor stanu pośredniego. |
| `color.red` | kolor | `light_red` | Kolor stanu niekorzystnego. |

| Flaga | Bit | Działanie |
|---|---:|---|
| `num` | 1 | Pokazuje liczbę procentową. |
| `bar` | 2 | Pokazuje pasek. |
| `hide-others` | 4 | Ukrywa dodatkowe wartości, np. użyte/całkowite GiB. |
| `num-color` | 8 | Koloruje liczbę według progów. |
| `bar-monochrome` | 16 | Rysuje jednokolorowy pasek. |

Maski: `3` = liczba i pasek; `6` = sam pasek; `9` = kolorowana liczba; `18` = pasek jednokolorowy (2 + 16).

Przykład Nix: `percent.type = [ "bar" "num" "num-color" ];`.

### 4.6. `display.bar`

| Opcja | Wartości | Domyślnie | Działanie |
|---|---|---|---|
| `width` | int ≥ 1 | `10` | Liczba segmentów paska. |
| `char.elapsed` | string | `■` | Symbol wykorzystanej części. |
| `char.total` | string | `-` | Symbol pozostałej części. |
| `border` | obiekt lub `null` | — | Ramka; `null` usuwa ją. |
| `border.left` | string | `[ ` | Lewa ramka. |
| `border.right` | string | ` ]` | Prawa ramka. |
| `border.leftElapsed` | string | pusty | Lewy segment aktywny; używany z `rightElapsed`. |
| `border.rightElapsed` | string | pusty | Prawy segment aktywny. |
| `color` | obiekt lub `null` | — | Kolory paska; `null` wyłącza dedykowane kolorowanie. |
| `color.elapsed` | kolor, `auto` | `auto` | Kolor wypełnienia; `auto` wybiera go na podstawie progów. |
| `color.total` | kolor | `light_white` | Kolor pustej części. |
| `color.border` | kolor | `light_white` | Kolor ramki. |

### 4.7. Pozostałe grupy

| Opcja (w `display`) | Wartości | Działanie |
|---|---|---|
| `freq.ndigits` | 0–9 lub `null` | Dokładność częstotliwości w GHz; domyślnie 2; `null` wymusza całkowite MHz. |
| `freq.spaceBeforeUnit` | `default`, `always`, `never` | Odstęp przed MHz/GHz. |
| `duration.abbreviation` | bool | Krótkie jednostki czasu zamiast pełnych słów; domyślnie `false`. |
| `duration.spaceBeforeUnit` | `default`, `always`, `never` | Odstęp przed jednostkami czasu. |
| `fraction.ndigits` | 0–9 lub `null` | Dokładność ułamków; `null` dobiera ją automatycznie; domyślnie 2. |
| `fraction.trailingZeros` | `default`, `always`, `never`, `null` | Zachowanie zer końcowych; domyślnie `null`. |
| `common.ndigits` | int 0–9 | Wspólna dokładność dla grup formatujących. |
| `common.spaceBeforeUnit` | `default`, `always`, `never` | Wspólne ustawienie odstępu. |

`common`: ustawienia wspólne; późniejsze pola w JSONC mogą je nadpisać. Kolejność atrybutów Nix nie jest gwarantowana przy serializacji.

## 5. Kolory

| Format | Przykłady | Zastosowanie |
|---|---|---|
| ANSI nazwane | `black`, `red`, `green`, `yellow`, `blue`, `magenta`, `cyan`, `white`, `default` | Paleta terminala. |
| Jasne | `light_black`, `light_red`, `light_green`, `light_yellow`, `light_blue`, `light_magenta`, `light_cyan`, `light_white` | Jasna paleta ANSI. |
| RGB | `#89b4fa`, `#ffffff`, `#f00` | Dokładny kolor RGB. |
| Indeksowane | `@0` … `@255` | Paleta 256 kolorów. |
| Kod ANSI SGR | `35`, `38;5;220`, `38;2;255;0;0` | Bezpośrednie parametry SGR. |
| Odwołania | `keys`, `title`, `output`, `separator` | Kolory z globalnych ustawień. |
| `null` | `null` | Wyłącza domyślne kolorowanie w opcjach, które dopuszczają null. |

Modyfikatory można łączyć z kolorem, np. `bold_underline_cyan`.

| Prefiks             | Efekt                           |
| ------------------- | ------------------------------- |
| `reset_`            | Reset atrybutów.                |
| `bold_` / `bright_` | Pogrubienie/intensywność.       |
| `dim_`              | Przyciemnienie.                 |
| `italic_`           | Kursywa.                        |
| `underline_`        | Podkreślenie.                   |
| `blink_`            | Miganie (zależne od terminala). |
| `inverse_`          | Odwrócenie tekstu i tła.        |
| `hidden_`           | Ukryty tekst.                   |
| `strike_`           | Przekreślenie.                  |

## 6. Moduły

| Moduł | Dane |
|---|---|
| `battery` | Stan, pojemność i informacje o baterii. |
| `bios` | Firmware, producent, wersja, data. |
| `bluetooth` | Urządzenia Bluetooth. |
| `bluetoothradio` | Kontrolery i adaptery Bluetooth. |
| `board` | Płyta główna. |
| `bootmgr` | Bootloader, stan Secure Boot. |
| `break` | Pusty wiersz. |
| `brightness` | Jasność ekranów. |
| `btrfs` | Informacje o wolumenach Btrfs. |
| `camera` | Kamery. |
| `chassis` | Obudowa komputera. |
| `cpu` | Procesor, rdzenie, częstotliwość, temperatura. |
| `cpucache` | Pamięci podręczne procesora. |
| `cpuusage` | Bieżące wykorzystanie CPU. |
| `codec` | Wykryte sprzętowe kodeki. |
| `command` | Wynik własnego polecenia. |
| `colors` | Paleta terminala. |
| `cursor` | Motyw kursora. |
| `custom` | Własna treść. |
| `datetime` | Data i czas. |
| `display` | Rozdzielczość, skalowanie, odświeżanie ekranów. |
| `disk` | Zajętość, pojemność i typ systemów plików. |
| `diskio` | Operacje dyskowe. |
| `de` | Środowisko graficzne. |
| `dns` | Serwery DNS. |
| `editor` | Domyślny edytor. |
| `font` | Czcionki środowiska graficznego. |
| `gamepad` | Kontrolery do gier. |
| `gpu` | Układy graficzne, sterowniki, VRAM. |
| `host` | Model komputera. |
| `icons` | Motyw ikon. |
| `initsystem` | System init. |
| `keyboard` | Klawiatury. |
| `kernel` | Nazwa i wersja jądra. |
| `lm` | Menedżer logowania. |
| `loadavg` | Średnie obciążenie 1, 5 i 15 min. |
| `locale` | Locale systemu. |
| `localip` | Adresy lokalne i interfejsy. |
| `logo` | Dane wbudowanego logo do wyjścia JSON. |
| `media` | Odtwarzany utwór, artysta, postęp. |
| `memory` | Zajętość pamięci RAM. |
| `monitor` | Parametry fizyczne monitorów i EDID. |
| `mouse` | Myszy. |
| `netio` | Transfer i liczniki interfejsów sieciowych. |
| `opencl` | Wersja i platforma OpenCL. |
| `opengl` | Wersja, renderer i biblioteka OpenGL. |
| `os` | Nazwa, wersja i architektura systemu. |
| `packages` | Liczba pakietów według menedżera. |
| `physicaldisk` | Dyski fizyczne i ich parametry. |
| `physicalmemory` | Fizyczne moduły pamięci. |
| `player` | Odtwarzacz multimediów. |
| `poweradapter` | Zasilacz. |
| `processes` | Liczba procesów. |
| `publicip` | Publiczny adres IP; wymaga zapytania sieciowego. |
| `top` | Procesy o największym zużyciu zasobów. |
| `separator` | Linia oddzielająca. |
| `shell` | Powłoka i wersja. |
| `sound` | Urządzenia dźwiękowe. |
| `swap` | Zajętość swap. |
| `terminal` | Emulator terminala i wersja. |
| `terminalfont` | Czcionka terminala. |
| `terminalsize` | Rozmiar terminala. |
| `terminaltheme` | Motyw/kolory terminala. |
| `title` | Użytkownik i nazwa hosta. |
| `theme` | Motyw środowiska/aplikacji. |
| `tpm` | Informacje o TPM. |
| `uptime` | Czas od uruchomienia systemu. |
| `users` | Sesje zalogowanych użytkowników. |
| `version` | Wersja Fastfetch. |
| `vulkan` | Wersja i sterowniki Vulkan. |
| `wallpaper` | Tapeta. |
| `weather` | Pogoda; zapytanie sieciowe. |
| `wm` | Menedżer okien. |
| `wifi` | SSID, parametry i jakość połączenia Wi-Fi. |
| `wmtheme` | Motyw menedżera okien. |
| `zpool` | Pule ZFS. |

## 7. Parametry wspólne

Moduł: string (`"cpu"`) lub obiekt (`{ type = "cpu"; ... }` w Nix). Dozwolone są powtórzenia.

| Pole | Wartości | Działanie |
|---|---|---|
| `type` | jedna z nazw w sekcji 6 | Wybiera moduł. |
| `key` | string | Własna etykieta; pojedyncza spacja ukrywa etykietę wraz z separatorem; pusty string przywraca domyślną. Obsługuje formatowanie. |
| `keyColor` | kolor lub `null` | Nadpisuje `display.color.keys`. |
| `keyIcon` | string | Własny znak ikony. |
| `keyWidth` | int ≥ 1 | Indywidualne ustawienie kolumny wartości, nadpisuje `display.key.width`. |
| `outputColor` | kolor lub `null` | Nadpisuje globalny kolor wartości. |
| `format` | string | Wybiera dane i układ wartości; zależy od modułu. |
| `condition.system` | nazwa systemu, lista nazw, `null` | Ogranicza wykonanie do podanych systemów. |
| `condition."!system"` | nazwa systemu, lista nazw, `null` | Wyklucza podane systemy. |
| `condition.arch` | nazwa architektury, lista nazw, `null` | Ogranicza wykonanie do podanych architektur. |
| `condition."!arch"` | nazwa architektury, lista nazw, `null` | Wyklucza podane architektury. |
| `condition.succeeded` | `true`, `false`, `null` | Warunek zależny od powodzenia poprzedniego wykonania modułu, użyteczny przy odświeżaniu. |

Dopuszczalne parametry wspólne dla poszczególnych modułów:

| Moduły | Parametry |
|---|---|
| `break`, `logo` | `type`, `condition` |
| `separator` | `type`, `condition`, `outputColor` |
| `colors` | `type`, `condition`, `key`, `keyColor`, `keyIcon`, `keyWidth` |
| Pozostałe 72 moduły | `type`, `condition`, `key`, `keyColor`, `keyIcon`, `keyWidth`, `outputColor`, `format` |

`type` jest wymagane w obiekcie. Pozostałe pola są opcjonalne. `condition` jako obiekt może zawierać równocześnie kilka warunków; listy systemów i architektur zawierają unikalne elementy.

**Systemy:** `Android`, `Linux`, `DragonFly`, `MidnightBSD`, `FreeBSD`, `macOS`, `Windows`, `SunOS`, `OpenBSD`, `NetBSD`, `Haiku`, `GNU`, `Unknown`.

**Architektury:** `x86_64`, `i386`, `ia64`, `aarch64`, `arm`, `mips`, `powerpc`, `riscv`, `s390x`, `loongarch`, `sparc`, `alpha`, `hppa`, `sh`, `m68k`, `Unknown`.

### 7.1. Temperatura modułu (`temp`)

W modułach obsługujących temperaturę (np. CPU, GPU, bateria) `temp` przyjmuje `true`, `false` albo obiekt:

| Pole | Wartości | Działanie |
|---|---|---|
| `temp` | bool lub obiekt | Włącza pomiar; standardowo wyłączony, o ile moduł nie ustawia inaczej. |
| `temp.green` | int 0–100 | Próg chłodnego stanu w °C. |
| `temp.yellow` | int 0–100 | Próg stanu podwyższonej temperatury w °C; powyżej używany jest czerwony. |

### 7.2. Procenty modułu (`percent`)

| Pole | Wartości | Działanie |
|---|---|---|
| `percent.green` | int 0–100 | Próg zielony. |
| `percent.yellow` | int 0–100 | Próg żółty. |
| `percent.type` | maska 0–255 lub lista unikalnych flag | Nadpisuje globalny styl procentów (sekcja 4.5). `0` dziedziczy styl. |

Dla obciążenia zwykle `green <= yellow`; dla pojemności baterii i innych wskaźników, gdzie większa wartość jest korzystna, można odwrócić kolejność progów. Kod 2.71.0 obsługuje oba kierunki.

## 8. Parametry szczegółowe

Każdy moduł korzysta z parametrów wspólnych określonych w sekcji 7. Poniżej znajdują się jego pozostałe pola. `—` oznacza brak domyślnej wartości podanej w schemacie.

### `battery`

Stan, pojemność i informacje o baterii.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `temp` | bool lub obiekt | false | Pomiar temperatury, progi w sekcji 7.1. |
| `percent` | obiekt | — | Progi i styl naładowania. |

### `bios`

Firmware, producent, wersja, data.

Brak dodatkowych pól.

### `bluetooth`

Urządzenia Bluetooth.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `showDisconnected` | bool | false | Uwzględnia urządzenia rozłączone. |
| `showType` | `classic`, `le`, `both` | `both` | Klasyczny Bluetooth BR/EDR, Bluetooth Low Energy lub oba. |
| `percent` | obiekt | — | Progi i styl wskaźników procentowych. |

### `bluetoothradio`

Kontrolery i adaptery Bluetooth.

Brak dodatkowych pól.

### `board`

Płyta główna.

Brak dodatkowych pól.

### `bootmgr`

Bootloader, stan Secure Boot.

Brak dodatkowych pól.

### `break`

Pusty wiersz.

Brak dodatkowych pól.

### `brightness`

Jasność ekranów.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `percent` | obiekt | — | Progi i styl jasności. |
| `ddcciSleep` | int 0–400 ms lub `null` | 10 | Przerwa między zapytaniami DDC/CI, null pomija detekcję DDC/CI. |
| `compact` | bool | false | Wyniki wielu ekranów w jednym wierszu. |

### `btrfs`

Informacje o wolumenach Btrfs.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `percent` | obiekt | — | Progi i styl wykorzystania przestrzeni. |

### `camera`

Kamery.

Brak dodatkowych pól.

### `chassis`

Obudowa komputera.

Brak dodatkowych pól.

### `codec`

Wykryte sprzętowe kodeki.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `splitGPU` | bool | false | Osobne wyniki GPU zamiast scalonej listy kodeków. |
| `useVulkan` | bool | false | Detekcja przez Vulkan zamiast API platformy. |
| `showType` | `both`, `decoder`, `encoder` | `both` | Dekodery i enkodery, tylko dekodery albo tylko enkodery. |

### `colors`

Paleta terminala.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `symbol` | `block`, `background`, `circle`, `diamond`, `triangle`, `square`, `star` | `background` | Kształt próbki: blok, kolorowane tło, koło, romb, trójkąt, kwadrat, gwiazda. |
| `paddingLeft` | int 0–4294967295 | 0 | Liczba spacji przed próbkami. |
| `block.width` | int 1–9 | 3 | Szerokość próbki przy block lub background. |
| `block.range` | lista dokładnie 2 int 0–15 | — | Początkowy i końcowy indeks palety. |
| `brightness` | `default`, `light`, `normal` | `default` | Dobór palety standardowej lub jasnej. |

### `command`

Wynik własnego polecenia.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `shell` | string | `/bin/sh` (Unix), `cmd` (Windows) | Powłoka uruchamiająca polecenie. |
| `param` | string | `-c` (Unix), `/c` (Windows) | Argument powłoki; pusty string pomija argument. |
| `text` | string | — | Polecenie do wykonania. |
| `useOutput` | `stdout`, `stderr`, `both` | `both` | Przechwytuje wyjście standardowe, błędy lub oba strumienie. |
| `parallel` | bool | true | Równoległe wykonywanie poleceń. |
| `splitLines` | bool | false | Dzieli wynik na osobne wiersze. |

### `cpu`

Procesor, rdzenie, częstotliwość, temperatura.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `temp` | bool lub obiekt | false | Pomiar temperatury i jego progi. |
| `tempSensor` | string | — | Czujnik: Linux `hwmon0` lub `thermal_zone0`, macOS np. `Tp01`, Windows np. `\\_TZ.CPUZ`, FreeBSD np. `dev.cpu.0.temperature`, NetBSD np. `coretemp0`. |
| `showPeCoreCount` | bool | true | Wykrywa grupy rdzeni według częstotliwości, np. P i E. |

### `cpucache`

Pamięci podręczne procesora.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `compact` | bool | false | Zwięzłe zestawienie sum rozmiarów pamięci podręcznych. |

### `cpuusage`

Bieżące wykorzystanie CPU.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `percent` | obiekt | — | Progi i styl obciążenia. |
| `separate` | bool | false | Wynik każdego rdzenia logicznego zamiast średniej. |
| `waitTime` | int ≥ 1 ms | 200 | Odstęp między pomiarami obciążenia. |

### `cursor`

Motyw kursora.

Brak dodatkowych pól.

### `custom`

Własna treść.

`format` przyjmuje dowolny tekst, stałe, zmienne środowiskowe oraz instrukcje formatowania (sekcja 9.1); brak własnych zmiennych detekcji.

### `datetime`

Data i czas.

Brak dodatkowych pól.

### `de`

Środowisko graficzne.

Brak dodatkowych pól.

### `disk`

Zajętość, pojemność i typ systemów plików.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `folders` | string lub niepusta lista unikalnych stringów | automatycznie (przykładowy domyślny string `/` w schemacie) | Wybrane ścieżki; nadrzędne wobec show*. Separator ścieżek `:` (Windows `;`). |
| `hideFolders` | string lub niepusta lista unikalnych stringów | `/efi:/boot:/boot/*` | Wyklucza ścieżki i wzorce glob. Separator `:` (Windows `;`). |
| `hideFS` | string lub niepusta lista unikalnych stringów | — | Wyklucza typy systemów plików; separator `:`. |
| `showRegular` | bool | true | Zwykłe wolumeny. |
| `showExternal` | bool | true | Zewnętrzne wolumeny. |
| `showHidden` | bool | false | Ukryte wolumeny. |
| `showSubvolumes` | bool | false | Podwolumeny, np. Btrfs. |
| `showReadOnly` | bool | false | Wolumeny tylko do odczytu. |
| `showUnknown` | bool | false | Wolumeny o niewykrytej pojemności. |
| `useAvailable` | bool | false | Oblicza zajętość z f_bavail zamiast f_bfree; na Windows respektuje quota. |
| `percent` | obiekt | — | Progi i styl wykorzystania przestrzeni. |

### `diskio`

Operacje dyskowe.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `namePrefix` | string | — | Filtr prefiksu nazw dysków. |
| `detectTotal` | bool | false | Łączne liczniki zamiast transferu na sekundę. |
| `waitTime` | int ≥ 1 ms | 250 | Odstęp pomiarów; ignorowany przy detectTotal=true. |

### `display`

Rozdzielczość, skalowanie, odświeżanie ekranów.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `compactType` | `null`, `none`, `original`, `scaled`, `original-with-refresh-rate`, `scaled-with-refresh-rate` | `null` | Osobne ekrany albo jeden wiersz z rozdzielczością rzeczywistą lub skalowaną, opcjonalnie z odświeżaniem. |
| `preciseRefreshRate` | bool | false | Zachowuje ułamkowe wartości Hz. |
| `order` | `null`, `none`, `asc`, `desc` | `null` | Kolejność wykrycia lub sortowanie nazw rosnąco/malejąco. |

### `dns`

Serwery DNS.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `showType` | `ipv4`, `ipv6`, `both` | `both` | Rodzaje adresów serwerów DNS. |

### `editor`

Domyślny edytor.

Brak dodatkowych pól.

### `font`

Czcionki środowiska graficznego.

Brak dodatkowych pól.

### `gamepad`

Kontrolery do gier.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `ignores` | niepusta lista unikalnych stringów | — | Ignorowane prefiksy nazw urządzeń, bez rozróżniania wielkości liter. |
| `percent` | obiekt | — | Progi i styl naładowania. |

### `gpu`

Układy graficzne, sterowniki, VRAM.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `temp` | bool lub obiekt | false | Pomiar temperatury i jego progi. |
| `driverSpecific` | bool | false | Rozszerzone dane ze sterowników, np. VRAM i liczba rdzeni. |
| `detectionMethod` | `auto`, `pci`, `vulkan`, `opencl`, `egl-ext`, `opengl` | zależnie od platformy | Auto korzysta z API platformy, PCI z listy urządzeń, pozostałe z odpowiednich API graficznych lub obliczeniowych. |
| `hideType` | `null`, `none`, `integrated`, `discrete`, `unknown` | `null` | Brak filtra lub ukrywa GPU zintegrowane, dedykowane albo nierozpoznane. |
| `percent` | obiekt | — | Progi i styl wykorzystania GPU i pamięci. |

### `host`

Model komputera.

Brak dodatkowych pól.

### `icons`

Motyw ikon.

Brak dodatkowych pól.

### `initsystem`

System init.

Brak dodatkowych pól.

### `kernel`

Nazwa i wersja jądra.

Brak dodatkowych pól.

### `keyboard`

Klawiatury.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `ignores` | niepusta lista unikalnych stringów | — | Ignorowane prefiksy nazw urządzeń, bez rozróżniania wielkości liter. |

### `lm`

Menedżer logowania.

Brak dodatkowych pól.

### `loadavg`

Średnie obciążenie 1, 5 i 15 min.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `ndigits` | int 0–9 | 2 | Miejsca po przecinku. |
| `compact` | bool | true | Średnie obciążenia w jednym wierszu. |
| `percent` | obiekt | — | Progi i styl wskaźników obciążenia. |

### `locale`

Locale systemu.

Brak dodatkowych pól.

### `localip`

Adresy lokalne i interfejsy.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `showIpv4` | bool | true | Adresy IPv4. |
| `showIpv6` | `true`, `false`, `gua`, `ula`, `lla`, `unknown` | false | Użyteczne IPv6, brak IPv6, globalne unicast (2000::/3), lokalne ULA (fc00::/7), link-local (fe80::/10) lub pozostałe. |
| `showSpeed` | bool | false | Prędkość łącza Ethernet. |
| `showMtu` | bool | false | MTU. |
| `showMac` | bool | false | Adres MAC. |
| `showLoop` | bool | false | Adresy loopback. |
| `showPrefixLen` | bool | true | Długość prefiksu sieci. |
| `showAllIps` | bool | false | Wszystkie adresy interfejsu zamiast pierwszego. |
| `showFlags` | bool | false | Flagi interfejsu. |
| `compact` | bool | false | Wszystkie adresy w jednym wierszu. |
| `namePrefix` | string | — | Filtr prefiksu nazw interfejsów. |
| `defaultRouteOnly` | bool | true | Tylko interfejsy domyślnej trasy; nie działa na Androidzie. |

### `logo`

Dane wbudowanego logo do wyjścia JSON.

Brak dodatkowych pól.

### `media`

Odtwarzany utwór, artysta, postęp.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `percent` | obiekt | — | Progi i styl postępu odtwarzania. |

### `memory`

Zajętość pamięci RAM.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `percent` | obiekt | — | Progi i styl użycia RAM. |

### `monitor`

Parametry fizyczne monitorów i EDID.

Brak dodatkowych pól.

### `mouse`

Myszy.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `ignores` | niepusta lista unikalnych stringów | — | Ignorowane prefiksy nazw urządzeń, bez rozróżniania wielkości liter. |

### `netio`

Transfer i liczniki interfejsów sieciowych.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `namePrefix` | string | — | Filtr prefiksu nazw interfejsów. |
| `defaultRouteOnly` | bool | true | Tylko interfejsy domyślnej trasy; nie działa na Androidzie. |
| `detectTotal` | bool | false | Łączne liczniki zamiast chwilowej szybkości. |
| `waitTime` | int ≥ 1 ms | 250 | Odstęp pomiarów; ignorowany przy detectTotal=true. |

### `opencl`

Wersja i platforma OpenCL.

Brak dodatkowych pól.

### `opengl`

Wersja, renderer i biblioteka OpenGL.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `library` | `auto`, `egl`, `glx` | `auto` | Automatyczny wybór (EGL preferowane na Unix), EGL (również TTY) albo GLX (sesja X11). |

### `os`

Nazwa, wersja i architektura systemu.

Brak dodatkowych pól.

### `packages`

Liczba pakietów według menedżera.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `disabled` | lista unikalnych nazw lub `null` | — | Wyłącza wykrywanie menedżerów z listy; null włącza wszystkie. Wartości poniżej. |
| `combined` | bool | false | Sumuje pokrewne liczniki, np. profile Nix. |

Dopuszczalne elementy `disabled`: `am`, `apk`, `appimage`, `brew`, `cards`, `choco`, `crux`, `dpkg`, `emerge`, `eopkg`, `flatpak`, `guix`, `hpkg`, `installrelease`, `kiss`, `linglong`, `lpkg`, `lpkgbuild`, `macports`, `moss`, `mport`, `nix`, `opkg`, `pacman`, `pacstall`, `paludis`, `pisi`, `pkg`, `pkgsrc`, `pkgtool`, `porg`, `rpm`, `rum`, `scoop`, `snap`, `soar`, `sorcery`, `winget`, `xbps`.

### `physicaldisk`

Dyski fizyczne i ich parametry.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `namePrefix` | string | — | Filtr prefiksu nazw dysków. |
| `hideVirtual` | bool | false | Ukrywa dyski wirtualne, loop, RAM i obrazy plikowe. |
| `hideUnused` | bool | true | Ukrywa urządzenia o pojemności 0. |
| `temp` | bool lub obiekt | false | Pomiar temperatury i jego progi. |

### `physicalmemory`

Fizyczne moduły pamięci.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `showEmptySlots` | bool | false | Uwzględnia puste gniazda RAM. |

### `player`

Odtwarzacz multimediów.

Brak dodatkowych pól.

### `poweradapter`

Zasilacz.

Brak dodatkowych pól.

### `processes`

Liczba procesów.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `countKprocs` | bool | false | Uwzględnia procesy i wątki jądra. |

### `publicip`

Publiczny adres IP; wymaga zapytania sieciowego.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `url` | string (HTTP) | pusty / automatycznie | Serwer wykrywania IP; domyślnie http://ipinfo.io/json lub http://v6.ipinfo.io/json. Własny URL wyłącza TCP Fast Open i ignoruje ipv6. |
| `timeout` | int ≥ 0 ms | 0 | Limit oczekiwania na odpowiedź; 0 wyłącza limit. |
| `ipv6` | bool | false | Wybiera domyślny serwer IPv6. |

### `separator`

Linia oddzielająca.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `string` | string o długości ≥ 1 | `-` | Ciąg powtarzany w linii. |
| `times` | int 0–4294967295 | 0 | Liczba powtórzeń; 0 dobiera automatycznie. |

### `shell`

Powłoka i wersja.

Brak dodatkowych pól.

### `sound`

Urządzenia dźwiękowe.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `soundType` | `main`, `active`, `all` | `main` | Urządzenia główne, aktywne lub wszystkie. |
| `percent` | obiekt | — | Progi i styl głośności. |

### `swap`

Zajętość swap.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `separate` | bool | false | Osobny wiersz dla każdego urządzenia swap. |
| `percent` | obiekt | — | Progi i styl użycia swap. |

### `terminal`

Emulator terminala i wersja.

Brak dodatkowych pól.

### `terminalfont`

Czcionka terminala.

Brak dodatkowych pól.

### `terminalsize`

Rozmiar terminala.

Brak dodatkowych pól.

### `terminaltheme`

Motyw/kolory terminala.

Brak dodatkowych pól.

### `theme`

Motyw środowiska/aplikacji.

Brak dodatkowych pól.

### `title`

Użytkownik i nazwa hosta.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `fqdn` | bool | false | Pełna domenowa nazwa hosta. |
| `color.user` | kolor lub `null` | — | Kolor nazwy użytkownika. |
| `color.at` | kolor lub `null` | — | Kolor znaku @. |
| `color.host` | kolor lub `null` | — | Kolor nazwy hosta. |

### `top`

Procesy o największym zużyciu zasobów.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `sort` | `cpu`, `memory`, `disk-read`, `disk-write`, `start-time`, `threads` | `cpu` | Kryterium sortowania: CPU, pamięć, odczyt, zapis, czas uruchomienia, liczba wątków. |
| `showTypes` | `cpu`, `memory`, `disk`, `threads` lub niepusta lista tych wartości | `["cpu", "memory", "disk"]` | Wykrywane zasoby. Samo memory lub threads nie wymaga drugiej próbki. |
| `processes` | int ≥ 1 | 5 | Liczba procesów. |
| `waitTime` | int ≥ 1 ms | 250 | Odstęp próbek procesów. |
| `compact` | bool | false | Wszystkie procesy w jednym wierszu. |
| `percent` | obiekt | — | Progi i styl użycia CPU. |

### `tpm`

Informacje o TPM.

Brak dodatkowych pól.

### `uptime`

Czas od uruchomienia systemu.

Brak dodatkowych pól.

### `users`

Sesje zalogowanych użytkowników.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `compact` | bool | false | Użytkownicy w jednym wierszu. |
| `myselfOnly` | bool | false | Tylko bieżący użytkownik. |

### `version`

Wersja Fastfetch.

Brak dodatkowych pól.

### `vulkan`

Wersja i sterowniki Vulkan.

Brak dodatkowych pól.

### `wallpaper`

Tapeta.

Brak dodatkowych pól.

### `weather`

Pogoda; zapytanie sieciowe.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `location` | string URI-encoded | — | Lokalizacja; spacje kodowane np. jako +. |
| `timeout` | int ≥ 0 ms | 0 | Limit oczekiwania; 0 wyłącza limit. |
| `outputFormat` | string URI-encoded | `%t+-+%C+(%l)` | Format odpowiedzi usługi pogodowej. |

`outputFormat` korzysta ze składni [wttr.in](https://github.com/chubin/wttr.in#one-line-output), niezależnej od `format`. Przykładowe symbole: `%t` — temperatura, `%C` — opis pogody, `%l` — lokalizacja.

### `wifi`

SSID, parametry i jakość połączenia Wi-Fi.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `percent` | obiekt | — | Progi i styl jakości sygnału. |

### `wm`

Menedżer okien.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `detectPlugin` | bool | true | Wykrywanie wtyczki menedżera okien na obsługiwanych platformach. |

### `wmtheme`

Motyw menedżera okien.

Brak dodatkowych pól.

### `zpool`

Pule ZFS.

| Pole | Dopuszczalne wartości | Domyślnie | Działanie |
|---|---|---|---|
| `percent` | obiekt | — | Progi i styl wykorzystania przestrzeni i fragmentacji. |

## 9. Formatowanie
### 9.1. Składnia

`format`: string ze zmiennymi w nawiasach klamrowych.

| Konstrukcja | Działanie |
|---|---|
| `{name}` | Wstawia wartość o wskazanej nazwie. |
| `{1}` | Pierwszy argument (starszy zapis pozycyjny, indeksy od 1). |
| `{}` / `{0}` | Kolejny argument według automatycznego licznika. |
| `{name:10}` | Skraca wartość do zadanej długości. |
| `{name:-10}` | Skraca z wielokropkiem. |
| `{name<20}` | Wyrównanie do lewej. |
| `{name>20}` | Wyrównanie do prawej. |
| `{name\|20}` | Wyśrodkowanie. |
| `{name~0,3}` | Wycinek od pozycji 0 do 3 (bez końca). |
| `{name~2}` | Wycinek od pozycji 2 do końca. |
| `{name~-3,-1}` | Indeksy ujemne liczone od końca; koniec wyłączny. |
| `{name~2,}` | Pusty koniec oznacza indeks 0; wynik pusty. |
| `{name<-10}` | Wyrównanie do lewej, a przy skróceniu wielokropek. |
| `{name>-10}` | Wyrównanie do prawej, a przy skróceniu wielokropek. |
| `{name\|-10}` | Wyśrodkowanie, a przy skróceniu wielokropek. |
| `{?name}tekst{?}` | Pokazuje blok, gdy wartość jest dostępna / prawdziwa. |
| `{/name}tekst{/}` | Pokazuje blok, gdy wartość jest niedostępna / fałszywa. |
| `{$1}` / `{$-1}` | Pierwsza / ostatnia wartość z `display.constants`. |
| `{$USER}` | Zmienna środowiskowa. |
| `{#red}` / `{#}` | Ustawia kolor / resetuje formatowanie. |
| `{##89b4fa}` | Ustawia RGB. Dwa znaki `#` są celowe. |
| `{#@208}` | Kolor indeksowany. |
| `{#4;35}` | Kody ANSI SGR. |
| `{#keys}`, `{#title}`, `{#output}`, `{#separator}` | Kolory z konfiguracji globalnej. |
| `{-}` | Kończy formatowanie i pomija pozostały tekst. |
| `{{` | Dosłowny otwierający nawias klamrowy. |

Długości i wycinki są liczone w bajtach. Wyrównanie skraca też wartości przekraczające szerokość. Warunki mogą być zagnieżdżone. Liczba jest prawdziwa tylko powyżej zera, string i lista gdy niepuste, bool gdy `true`. Nazwy zmiennych nie rozróżniają wielkości liter; nierozpoznane wyrażenia pozostają jako tekst. Indeksy stałych zaczynają się od 1, ujemne liczą od końca, 0 jest nieprawidłowe. Pusty `format` włącza format domyślny. Wynik pustego wyrażenia nie usuwa automatycznie całego wiersza.

#### Formatowanie `key`

W standardowym kluczu dostępne są `{index}` (numer wyniku), `{icon}` (ikona), `{module-name}` (nazwa modułu). Moduły z własnymi kluczami mogą udostępniać dodatkowe argumenty, oznaczone gwiazdką w sekcji 9.2. Zmienne wartości i zmienne klucza nie są tożsame.

```nix
display.key.width = 0;
display.separator = " │ ";
modules = [
  { type = "cpu"; key = "{module-name<12}"; }
  { type = "memory"; key = "{module-name<12}"; }
];
```

#### Lua

`format = "lua:..."` wykonuje skrypt Lua; dostępność zależy od kompilacji Fastfetch. Obsługiwane wersje Lua: 5.3–5.5. Skrypt zwraca tekst przez `return`; `nil` pomija wynik. Argumenty modułu są przekazywane w tabeli `...`, z nazwami camelCase (np. `userName`). Stan Lua jest wspólny dla modułów. `json_encode(..., true)` wypisuje tabelę, `dofile` i `loadfile` pozwalają ładować własne pliki, `general.preload.lua` wykonuje kod przed modułami. Biblioteki `package` (`require`), `os`, `io`, `debug` nie są dostępne. QuickJS (`qjs:`) nie jest obsługiwany w 2.71.0.

```nix
modules = [
  { type = "title"; format = "lua:local a = ...; return a.userName .. '@' .. a.hostName"; }
];
```

### 9.2. Zmienne `format`

71 modułów, 558 argumentów nazwanych. Numer jest indeksem pozycyjnym (np. `{1}`). Gwiazdka oznacza argument oznaczony w schemacie jako dostępny również przy formatowaniu klucza danego modułu.

#### `battery`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{manufacturer}` | Producent |
| 2 | `{model-name}` * | Model |
| 3 | `{technology}` | Technologia ogniw |
| 4 | `{capacity}` | Naładowanie w procentach |
| 5 | `{status}` | Stan |
| 6 | `{temperature}` | Temperatura sformatowana |
| 7 | `{cycle-count}` | Liczba cykli |
| 8 | `{serial}` | Numer seryjny |
| 9 | `{manufacture-date}` | Data produkcji |
| 10 | `{capacity-bar}` | Pasek naładowania |
| 11 | `{time-days}` | Pozostałe dni |
| 12 | `{time-hours}` | Pozostałe godziny |
| 13 | `{time-minutes}` | Pozostałe minuty |
| 14 | `{time-seconds}` | Pozostałe sekundy |
| 15 | `{time-formatted}` | Pozostały czas sformatowany |

#### `bios`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{date}` | Data |
| 2 | `{release}` | Wydanie |
| 3 | `{vendor}` | Producent |
| 4 | `{version}` | Wersja |
| 5 | `{type}` * | Typ firmware |

#### `bluetooth`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{name}` | Nazwa |
| 2 | `{address}` | Adres |
| 3 | `{type}` | Typ |
| 4 | `{device-type}` | Obsługiwane stosy Bluetooth |
| 5 | `{battery-percentage}` | Naładowanie w procentach |
| 6 | `{battery-percentage-bar}` | Pasek naładowania |
| 7 | `{signal-quality}` | Jakość sygnału w procentach |
| 8 | `{signal-quality-bar}` | Pasek jakości sygnału |
| 9 | `{connected}` | Czy połączone |

#### `bluetoothradio`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{name}` * | Nazwa adaptera |
| 2 | `{address}` | Adres |
| 3 | `{lmp-version}` | Wersja LMP |
| 4 | `{lmp-subversion}` | Podwersja LMP |
| 5 | `{version}` | Wersja Bluetooth |
| 6 | `{vendor}` | Producent |
| 7 | `{discoverable}` | Czy wykrywalny |
| 8 | `{connectable}` | Czy można połączyć lub sparować |

#### `board`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{name}` | Nazwa płyty |
| 2 | `{vendor}` | Producent |
| 3 | `{version}` | Wersja |
| 4 | `{serial}` | Numer seryjny |

#### `bootmgr`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{name}` | Nazwa lub opis |
| 2 | `{firmware-path}` | Ścieżka pliku firmware |
| 3 | `{firmware-name}` | Nazwa pliku firmware |
| 4 | `{secure-boot}` | Czy Secure Boot jest włączony |
| 5 | `{order}` | Kolejność rozruchu |

#### `break`

Nie obsługuje pola `format`.

#### `brightness`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{percentage}` | Jasność w procentach |
| 2 | `{name}` * | Nazwa ekranu |
| 3 | `{max}` | Maksymalna jasność |
| 4 | `{min}` | Minimalna jasność |
| 5 | `{current}` | Bieżąca jasność |
| 6 | `{percentage-bar}` | Pasek jasności |
| 7 | `{is-builtin}` | Czy ekran wbudowany |

#### `btrfs`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{name}` * | Etykieta |
| 2 | `{uuid}` | UUID |
| 3 | `{devices}` | Urządzenia |
| 4 | `{features}` | Aktywne funkcje |
| 5 | `{used}` | Użyta przestrzeń |
| 6 | `{allocated}` | Przydzielona przestrzeń |
| 7 | `{total}` | Całkowita przestrzeń |
| 8 | `{used-percentage}` | Użycie w procentach |
| 9 | `{allocated-percentage}` | Przydział w procentach |
| 10 | `{used-percentage-bar}` | Pasek użycia |
| 11 | `{allocated-percentage-bar}` | Pasek przydziału |
| 12 | `{node-size}` | Rozmiar węzła |
| 13 | `{sector-size}` | Rozmiar sektora |

#### `camera`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{name}` | Nazwa |
| 2 | `{vendor}` | Producent |
| 3 | `{colorspace}` | Przestrzeń barw |
| 4 | `{id}` | Identyfikator |
| 5 | `{width}` | Szerokość w px |
| 6 | `{height}` | Wysokość w px |

#### `chassis`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{type}` | Typ obudowy |
| 2 | `{vendor}` | Producent |
| 3 | `{version}` | Wersja |
| 4 | `{serial}` | Numer seryjny |

#### `codec`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{gpu}` * | Nazwa GPU |
| 2 | `{direction}` * | Dekodowanie lub kodowanie |
| 3 | `{types}` | Lista typów kodeków (alias zgodności) |
| 4 | `{platform-api}` | API detekcji |

#### `colors`

Nie obsługuje pola `format`.

#### `command`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{result}` | Wynik polecenia |

#### `cpu`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{name}` | Nazwa |
| 2 | `{vendor}` | Producent |
| 3 | `{cores-physical}` | Liczba rdzeni fizycznych |
| 4 | `{cores-logical}` | Liczba rdzeni logicznych |
| 5 | `{cores-online}` | Liczba aktywnych rdzeni |
| 6 | `{freq-base}` | Częstotliwość bazowa sformatowana |
| 7 | `{freq-max}` | Częstotliwość maksymalna sformatowana |
| 8 | `{temperature}` | Temperatura sformatowana |
| 9 | `{core-types}` | Rdzenie logiczne pogrupowane według częstotliwości |
| 10 | `{packages}` | Liczba fizycznych procesorów |
| 11 | `{march}` | Mikroarchitektura |
| 12 | `{numa-nodes}` | Liczba węzłów NUMA |

#### `cpucache`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{result}` | Rozmiary osobno |
| 2 | `{sum}` | Suma rozmiarów |
| 3 | `{level}` * | Poziom cache |

#### `cpuusage`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{avg}` | Średnie użycie w procentach |
| 2 | `{max}` | Maksymalne użycie w procentach |
| 3 | `{max-index}` | Indeks najbardziej obciążonego rdzenia |
| 4 | `{min}` | Minimalne użycie w procentach |
| 5 | `{min-index}` | Indeks najmniej obciążonego rdzenia |
| 6 | `{avg-bar}` | Pasek średniego użycia |
| 7 | `{max-bar}` | Pasek maksymalnego użycia |
| 8 | `{min-bar}` | Pasek minimalnego użycia |

#### `cursor`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{theme}` | Motyw kursora |
| 2 | `{size}` | Rozmiar kursora |

#### `custom`

Własny tekst, bez zmiennych detekcji.

#### `datetime`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{year}` | Rok |
| 2 | `{year-short}` | Ostatnie dwie cyfry roku |
| 3 | `{month}` | Miesiąc |
| 4 | `{month-pretty}` | Miesiąc z zerem wiodącym |
| 5 | `{month-name}` | Nazwa miesiąca |
| 6 | `{month-name-short}` | Skrót nazwy miesiąca |
| 7 | `{week}` | Numer tygodnia roku |
| 8 | `{weekday}` | Nazwa dnia tygodnia |
| 9 | `{weekday-short}` | Skrót nazwy dnia tygodnia |
| 10 | `{day-in-year}` | Dzień roku |
| 11 | `{day-in-month}` | Dzień miesiąca |
| 12 | `{day-in-week}` | Numer dnia tygodnia |
| 13 | `{hour}` | Godzina |
| 14 | `{hour-pretty}` | Godzina z zerem wiodącym |
| 15 | `{hour-12}` | Godzina w formacie 12h |
| 16 | `{hour-12-pretty}` | Godzina 12h z zerem wiodącym |
| 17 | `{minute}` | Minuta |
| 18 | `{minute-pretty}` | Minuta z zerem wiodącym |
| 19 | `{second}` | Sekunda |
| 20 | `{second-pretty}` | Sekunda z zerem wiodącym |
| 21 | `{offset-from-utc}` | Przesunięcie UTC w ISO 8601 |
| 22 | `{timezone-name}` | Nazwa lub skrót strefy czasowej |
| 23 | `{day-pretty}` | Dzień miesiąca z zerem wiodącym |
| 24 | `{am-pm}` | AM lub PM |

#### `de`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{process-name}` | Nazwa procesu |
| 2 | `{pretty-name}` | Nazwa czytelna |
| 3 | `{version}` | Wersja |

#### `disk`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{size-used}` | Użyte miejsce sformatowane |
| 2 | `{size-total}` | Całkowite miejsce sformatowane |
| 3 | `{size-percentage}` | Użycie w procentach |
| 4 | `{files-used}` | Liczba użytych i-węzłów |
| 5 | `{files-total}` | Liczba wszystkich i-węzłów |
| 6 | `{files-percentage}` | Użycie i-węzłów w procentach |
| 7 | `{is-external}` | Czy zewnętrzny |
| 8 | `{is-hidden}` | Czy ukryty |
| 9 | `{filesystem}` * | System plików |
| 10 | `{name}` * | Etykieta |
| 11 | `{is-readonly}` | Czy tylko do odczytu |
| 12 | `{create-time}` | Czas utworzenia lokalny |
| 13 | `{size-percentage-bar}` | Pasek użycia miejsca |
| 14 | `{files-percentage-bar}` | Pasek użycia i-węzłów |
| 15 | `{days}` | Dni od utworzenia |
| 16 | `{hours}` | Godziny od utworzenia |
| 17 | `{minutes}` | Minuty od utworzenia |
| 18 | `{seconds}` | Sekundy od utworzenia |
| 19 | `{milliseconds}` | Milisekundy od utworzenia |
| 20 | `{mountpoint}` * | Punkt montowania lub litera dysku |
| 21 | `{mount-from}` * | Ścieżka urządzenia |
| 22 | `{years}` | Pełne lata od utworzenia |
| 23 | `{days-of-year}` | Dni ponad pełne lata |
| 24 | `{years-fraction}` | Lata jako ułamek |
| 25 | `{size-free}` | Wolne miejsce sformatowane |
| 26 | `{bytes-used}` | Użyte bajty |
| 27 | `{bytes-total}` | Wszystkie bajty |

#### `diskio`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{size-read}` | Odczyt sformatowany (lub na sekundę) |
| 2 | `{size-written}` | Zapis sformatowany (lub na sekundę) |
| 3 | `{name}` * | Nazwa urządzenia |
| 4 | `{dev-path}` * | Ścieżka urządzenia |
| 5 | `{bytes-read}` | Bajty odczytane (lub na sekundę) |
| 6 | `{bytes-written}` | Bajty zapisane (lub na sekundę) |
| 7 | `{read-count}` | Liczba odczytów |
| 8 | `{write-count}` | Liczba zapisów |

#### `display`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{width}` | Ustawiona szerokość w px |
| 2 | `{height}` | Ustawiona wysokość w px |
| 3 | `{refresh-rate}` | Ustawione odświeżanie w Hz |
| 4 | `{scaled-width}` | Szerokość po skalowaniu w px |
| 5 | `{scaled-height}` | Wysokość po skalowaniu w px |
| 6 | `{name}` * | Nazwa ekranu |
| 7 | `{type}` * | Wbudowany lub zewnętrzny |
| 8 | `{rotation}` | Obrót w stopniach |
| 9 | `{is-primary}` | Czy główny |
| 10 | `{physical-width}` | Szerokość fizyczna w mm |
| 11 | `{physical-height}` | Wysokość fizyczna w mm |
| 12 | `{inch}` | Przekątna w calach |
| 13 | `{ppi}` | Piksele na cal |
| 14 | `{bit-depth}` | Bity na kanał |
| 15 | `{hdr-enabled}` | Czy HDR aktywny |
| 16 | `{manufacture-year}` | Rok produkcji |
| 17 | `{manufacture-week}` | Tydzień produkcji |
| 18 | `{serial}` | Numer seryjny |
| 19 | `{platform-api}` | API detekcji |
| 20 | `{hdr-compatible}` | Czy obsługuje HDR |
| 21 | `{scale-factor}` | Współczynnik skalowania |
| 22 | `{preferred-width}` | Preferowana szerokość w px |
| 23 | `{preferred-height}` | Preferowana wysokość w px |
| 24 | `{preferred-refresh-rate}` | Preferowane odświeżanie w Hz |
| 25 | `{dpi}` | Punkty na cal |

#### `dns`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{result}` | Adresy serwerów DNS |

#### `editor`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{type}` | Źródło VISUAL lub EDITOR |
| 2 | `{name}` | Nazwa |
| 3 | `{exe-name}` | Nazwa rzeczywistego pliku wykonywalnego |
| 4 | `{path}` | Pełna ścieżka rzeczywista |
| 5 | `{version}` | Wersja |

#### `font`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{font1}` | Czcionka 1 |
| 2 | `{font2}` | Czcionka 2 |
| 3 | `{font3}` | Czcionka 3 |
| 4 | `{font4}` | Czcionka 4 |
| 5 | `{combined}` | Połączone nazwy czcionek |

#### `gamepad`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{name}` | Nazwa |
| 2 | `{serial}` | Numer seryjny |
| 3 | `{battery-percentage}` | Naładowanie w procentach |
| 4 | `{battery-percentage-bar}` | Pasek naładowania |

#### `gpu`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{vendor}` | Producent |
| 2 | `{name}` | Nazwa |
| 3 | `{driver}` | Sterownik |
| 4 | `{temperature}` | Temperatura |
| 5 | `{core-count}` | Liczba rdzeni |
| 6 | `{type}` | Typ GPU |
| 7 | `{dedicated-total}` | Całkowita pamięć dedykowana |
| 8 | `{dedicated-used}` | Użyta pamięć dedykowana |
| 9 | `{shared-total}` | Całkowita pamięć współdzielona |
| 10 | `{shared-used}` | Użyta pamięć współdzielona |
| 11 | `{platform-api}` | API detekcji |
| 12 | `{frequency}` | Bieżąca częstotliwość w GHz |
| 13 | `{index}` | Indeks według producenta |
| 14 | `{dedicated-percentage-num}` | Użycie pamięci dedykowanej w procentach |
| 15 | `{dedicated-percentage-bar}` | Pasek użycia pamięci dedykowanej |
| 16 | `{shared-percentage-num}` | Użycie pamięci współdzielonej w procentach |
| 17 | `{shared-percentage-bar}` | Pasek użycia pamięci współdzielonej |
| 18 | `{core-usage-num}` | Użycie rdzeni w procentach |
| 19 | `{core-usage-bar}` | Pasek użycia rdzeni |
| 20 | `{memory-type}` | Typ pamięci (Windows) |
| 21 | `{pcie-max-speed}` | Maksymalna generacja i liczba linii PCIe |
| 22 | `{pcie-curr-speed}` | Bieżąca generacja i liczba linii PCIe |

#### `host`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{family}` | Rodzina produktu |
| 2 | `{name}` | Nazwa produktu |
| 3 | `{version}` | Wersja |
| 4 | `{sku}` | SKU |
| 5 | `{vendor}` | Producent |
| 6 | `{serial}` | Numer seryjny |
| 7 | `{uuid}` | UUID produktu |

#### `icons`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{icons1}` | Motyw ikon 1 |
| 2 | `{icons2}` | Motyw ikon 2 |

#### `initsystem`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{name}` | Nazwa systemu init |
| 2 | `{exe}` | Ścieżka pliku wykonywalnego |
| 3 | `{version}` | Wersja |
| 4 | `{pid}` | PID |

#### `kernel`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{sysname}` | Nazwa jądra |
| 2 | `{release}` | Wydanie |
| 3 | `{version}` | Wersja |
| 4 | `{arch}` | Architektura |
| 5 | `{page-size}` | Rozmiar strony pamięci |

#### `keyboard`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{name}` | Nazwa |
| 2 | `{serial}` | Numer seryjny |

#### `lm`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{service}` | Nazwa usługi lub procesu |
| 2 | `{pretty-name}` | Nazwa czytelna |
| 3 | `{version}` | Wersja |

#### `loadavg`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{loadavg1}` | Średnie obciążenie 1 min |
| 2 | `{loadavg2}` | Średnie obciążenie 5 min |
| 3 | `{loadavg3}` | Średnie obciążenie 15 min |

#### `locale`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{result}` | Kod locale |

#### `localip`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{ipv4}` | Adres IPv4 |
| 2 | `{ipv6}` | Adres IPv6 |
| 3 | `{mac}` * | Adres MAC |
| 4 | `{ifname}` * | Nazwa interfejsu |
| 5 | `{is-default-route}` | Czy domyślna trasa |
| 6 | `{mtu}` | MTU w bajtach |
| 7 | `{speed}` | Prędkość łącza sformatowana |
| 8 | `{flags}` | Flagi interfejsu |

#### `logo`

Nie obsługuje pola `format`.

#### `media`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{combined}` | Złożona nazwa utworu |
| 2 | `{title}` | Tytuł |
| 3 | `{artist}` | Wykonawca |
| 4 | `{album}` | Album |
| 5 | `{status}` | Stan odtwarzania |
| 6 | `{progress}` | Postęp tekstowy |
| 7 | `{progress-num}` | Postęp w procentach |
| 8 | `{progress-bar}` | Pasek postępu |
| 9 | `{player-name}` | Nazwa odtwarzacza |
| 10 | `{player-id}` | Identyfikator odtwarzacza |
| 11 | `{url}` | URL |

#### `memory`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{used}` | Użyta pamięć |
| 2 | `{total}` | Całkowita pamięć |
| 3 | `{percentage}` | Użycie w procentach |
| 4 | `{percentage-bar}` | Pasek użycia |

#### `monitor`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{name}` * | Nazwa ekranu |
| 2 | `{width}` | Natywna szerokość w px |
| 3 | `{height}` | Natywna wysokość w px |
| 4 | `{physical-width}` | Szerokość fizyczna w mm |
| 5 | `{physical-height}` | Wysokość fizyczna w mm |
| 6 | `{inch}` | Przekątna w calach |
| 7 | `{ppi}` | Piksele na cal |
| 8 | `{manufacture-year}` | Rok produkcji |
| 9 | `{manufacture-week}` | Tydzień produkcji |
| 10 | `{serial}` | Numer seryjny |
| 11 | `{refresh-rate}` | Maksymalne odświeżanie w Hz |
| 12 | `{hdr-compatible}` | Czy obsługuje HDR |

#### `mouse`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{name}` | Nazwa myszy |
| 2 | `{serial}` | Numer seryjny |

#### `netio`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{rx-size}` | Odebrane dane sformatowane (lub na sekundę) |
| 2 | `{tx-size}` | Wysłane dane sformatowane (lub na sekundę) |
| 3 | `{ifname}` * | Nazwa interfejsu |
| 4 | `{is-default-route}` | Czy domyślna trasa |
| 5 | `{rx-bytes}` | Odebrane bajty (lub na sekundę) |
| 6 | `{tx-bytes}` | Wysłane bajty (lub na sekundę) |
| 7 | `{rx-packets}` | Odebrane pakiety (lub na sekundę) |
| 8 | `{tx-packets}` | Wysłane pakiety (lub na sekundę) |
| 9 | `{rx-errors}` | Błędy odbioru (lub na sekundę) |
| 10 | `{tx-errors}` | Błędy wysyłania (lub na sekundę) |
| 11 | `{rx-drops}` | Odrzucone pakiety przy odbiorze (lub na sekundę) |
| 12 | `{tx-drops}` | Odrzucone pakiety przy wysyłaniu (lub na sekundę) |

#### `opencl`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{version}` | Wersja platformy |
| 2 | `{name}` | Nazwa platformy |
| 3 | `{vendor}` | Producent platformy |

#### `opengl`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{version}` | Wersja OpenGL |
| 2 | `{renderer}` | Renderer |
| 3 | `{vendor}` | Producent |
| 4 | `{slv}` | Wersja języka cieniowania GLSL |
| 5 | `{library}` | Biblioteka OpenGL |

#### `os`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{sysname}` * | Nazwa jądra |
| 2 | `{name}` * | Nazwa systemu |
| 3 | `{pretty-name}` | Pełna czytelna nazwa |
| 4 | `{id}` | Identyfikator systemu |
| 5 | `{id-like}` | Identyfikatory systemów pokrewnych |
| 6 | `{variant}` | Odmiana |
| 7 | `{variant-id}` | Identyfikator odmiany |
| 8 | `{version}` | Wersja |
| 9 | `{version-id}` | Identyfikator wersji |
| 10 | `{codename}` | Nazwa kodowa |
| 11 | `{build-id}` | Identyfikator kompilacji |
| 12 | `{arch}` | Architektura |
| 13 | `{kernel-release}` | Wydanie jądra |

#### `packages`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{am-system}` | Pakiety AM systemowe |
| 2 | `{am-user}` | Pakiety AM użytkownika (appman) |
| 3 | `{appimage}` | Pakiety AppImage |
| 4 | `{apk}` | Pakiety APK |
| 5 | `{brew}` | Pakiety Homebrew |
| 6 | `{brew-cask}` | Pakiety Homebrew Cask |
| 7 | `{cards}` | Pakiety cards |
| 8 | `{choco}` | Pakiety Chocolatey |
| 9 | `{crux}` | Pakiety CRUX |
| 10 | `{dpkg}` | Pakiety dpkg |
| 11 | `{emerge}` | Pakiety emerge |
| 12 | `{eopkg}` | Pakiety eopkg |
| 13 | `{flatpak-system}` | Aplikacje Flatpak systemowe |
| 14 | `{flatpak-user}` | Aplikacje Flatpak użytkownika |
| 15 | `{guix-home}` | Pakiety Guix Home |
| 16 | `{guix-system}` | Pakiety Guix System |
| 17 | `{guix-user}` | Pakiety Guix użytkownika |
| 18 | `{hpkg-system}` | Pakiety HPKG systemowe |
| 19 | `{hpkg-user}` | Pakiety HPKG użytkownika |
| 20 | `{install-release}` | Pakiety install-release |
| 21 | `{kiss}` | Pakiety KISS |
| 22 | `{linglong}` | Pakiety Linglong |
| 23 | `{lpkg}` | Pakiety lpkg |
| 24 | `{lpkgbuild}` | Pakiety lpkgbuild |
| 25 | `{macports}` | Pakiety MacPorts |
| 26 | `{mport}` | Pakiety mport |
| 27 | `{moss}` | Pakiety moss |
| 28 | `{nix-default}` | Pakiety domyślnego profilu Nix |
| 29 | `{nix-system}` | Pakiety Nix systemowe |
| 30 | `{nix-user}` | Pakiety Nix użytkownika |
| 31 | `{opkg}` | Pakiety opkg |
| 32 | `{pacman}` | Pakiety pacman |
| 33 | `{pacman-branch}` | Gałąź pacman w Manjaro |
| 34 | `{pacstall}` | Pakiety Pacstall |
| 35 | `{paludis}` | Pakiety Paludis |
| 36 | `{pisi}` | Pakiety PiSi |
| 37 | `{pkg}` | Pakiety pkg |
| 38 | `{pkgsrc}` | Pakiety pkgsrc |
| 39 | `{pkgtool}` | Pakiety pkgtool |
| 40 | `{porg}` | Pakiety porg |
| 41 | `{rpm}` | Pakiety RPM |
| 42 | `{rum}` | Pakiety overlay rum |
| 43 | `{scoop-global}` | Pakiety Scoop globalne |
| 44 | `{scoop-user}` | Pakiety Scoop użytkownika |
| 45 | `{snap}` | Pakiety Snap |
| 46 | `{soar}` | Pakiety Soar |
| 47 | `{sorcery}` | Pakiety Sorcery |
| 48 | `{winget}` | Pakiety WinGet |
| 49 | `{xbps}` | Pakiety XBPS |
| 50 | `{brew-all}` | Suma Homebrew |
| 51 | `{flatpak-all}` | Suma Flatpak |
| 52 | `{guix-all}` | Suma Guix |
| 53 | `{hpkg-all}` | Suma HPKG |
| 54 | `{nix-all}` | Suma Nix |
| 55 | `{all}` | Suma wszystkich pakietów |

#### `physicaldisk`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{size}` | Rozmiar sformatowany |
| 2 | `{name}` * | Nazwa urządzenia |
| 3 | `{interconnect}` | Typ połączenia |
| 4 | `{dev-path}` * | Ścieżka urządzenia |
| 5 | `{serial}` | Numer seryjny |
| 6 | `{physical-type}` | SSD lub HDD |
| 7 | `{removable-type}` | Wymienny lub stały |
| 8 | `{readonly-type}` | Tylko do odczytu lub zapisywalny |
| 9 | `{revision}` | Rewizja produktu |
| 10 | `{temperature}` | Temperatura sformatowana |

#### `physicalmemory`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{bytes}` | Rozmiar w bajtach |
| 2 | `{size}` | Rozmiar sformatowany |
| 3 | `{max-speed}` | Maksymalna prędkość w MT/s |
| 4 | `{running-speed}` | Bieżąca prędkość w MT/s |
| 5 | `{type}` | Typ pamięci (DDR4 itd.) |
| 6 | `{form-factor}` | Format (DIMM, SODIMM itd.) |
| 7 | `{locator}` | Położenie banku lub gniazda |
| 8 | `{vendor}` | Producent |
| 9 | `{serial}` | Numer seryjny |
| 10 | `{part-number}` | Numer części |
| 11 | `{is-ecc-enabled}` | Czy ECC aktywne |
| 12 | `{is-installed}` | Czy moduł zainstalowany |

#### `player`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{player}` | Czytelna nazwa odtwarzacza |
| 2 | `{name}` | Nazwa odtwarzacza |
| 3 | `{id}` | Identyfikator |
| 4 | `{url}` | Nazwa URL |

#### `poweradapter`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{watts}` | Moc w watach |
| 2 | `{name}` | Nazwa |
| 3 | `{manufacturer}` | Producent |
| 4 | `{model-name}` | Model |
| 5 | `{description}` | Opis |
| 6 | `{serial}` | Numer seryjny |

#### `processes`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{result}` | Liczba procesów |
| 2 | `{threads}` | Liczba wątków |

#### `publicip`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{ip}` | Publiczny adres IP |
| 2 | `{location}` | Lokalizacja |

#### `separator`

Nie obsługuje pola `format`.

#### `shell`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{process-name}` | Nazwa procesu |
| 2 | `{exe}` | Pierwszy argument linii poleceń |
| 3 | `{exe-name}` | Nazwa pliku z argv[0] |
| 4 | `{version}` | Wersja |
| 5 | `{pid}` | PID |
| 6 | `{pretty-name}` | Nazwa czytelna |
| 7 | `{exe-path}` | Pełna ścieżka pliku wykonywalnego |
| 8 | `{tty}` | Urządzenie TTY |

#### `sound`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{is-main}` | Czy główne urządzenie |
| 2 | `{is-active}` | Czy aktywne |
| 3 | `{name}` | Nazwa urządzenia |
| 4 | `{volume-percentage}` | Głośność w procentach |
| 5 | `{identifier}` | Identyfikator |
| 6 | `{volume-percentage-bar}` | Pasek głośności |
| 7 | `{platform-api}` | API detekcji |

#### `swap`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{used}` | Użyta przestrzeń |
| 2 | `{total}` | Całkowita przestrzeń |
| 3 | `{percentage}` | Użycie w procentach |
| 4 | `{percentage-bar}` | Pasek użycia |
| 5 | `{name}` * | Nazwa |

#### `terminal`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{process-name}` | Nazwa procesu |
| 2 | `{exe}` | Pierwszy argument linii poleceń |
| 3 | `{exe-name}` | Nazwa pliku z argv[0] |
| 4 | `{pid}` | PID |
| 5 | `{pretty-name}` | Nazwa czytelna |
| 6 | `{version}` | Wersja |
| 7 | `{exe-path}` | Pełna ścieżka pliku wykonywalnego |
| 8 | `{tty}` | Urządzenie TTY lub PTS |

#### `terminalfont`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{combined}` | Pełny opis czcionki |
| 2 | `{name}` | Nazwa |
| 3 | `{size}` | Rozmiar |
| 4 | `{styles}` | Style |

#### `terminalsize`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{rows}` | Wiersze |
| 2 | `{columns}` | Kolumny |
| 3 | `{width}` | Szerokość w px |
| 4 | `{height}` | Wysokość w px |

#### `terminaltheme`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{fg-color}` | Kolor tekstu |
| 2 | `{fg-type}` | Jasny lub ciemny tekst |
| 3 | `{bg-color}` | Kolor tła |
| 4 | `{bg-type}` | Jasne lub ciemne tło |

#### `theme`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{theme1}` | Motyw 1 |
| 2 | `{theme2}` | Motyw 2 |

#### `title`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{user-name}` | Nazwa użytkownika |
| 2 | `{host-name}` | Nazwa hosta |
| 3 | `{home-dir}` | Katalog domowy |
| 4 | `{exe-path}` | Ścieżka bieżącego procesu |
| 5 | `{user-shell}` | Domyślna powłoka |
| 6 | `{user-name-colored}` | Kolorowana nazwa użytkownika |
| 7 | `{at-symbol-colored}` | Kolorowany znak @ |
| 8 | `{host-name-colored}` | Kolorowana nazwa hosta |
| 9 | `{full-user-name}` | Pełna nazwa użytkownika |
| 10 | `{user-id}` | UID na Unix lub SID na Windows |
| 11 | `{pid}` | PID bieżącego procesu |
| 12 | `{cwd}` | Bieżący katalog z ~ zamiast katalogu domowego |

#### `top`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{name}` | Nazwa procesu |
| 2 | `{pid}` | PID |
| 3 | `{cpu}` | Użycie CPU |
| 4 | `{mem}` | RSS w bajtach |
| 5 | `{disk-read}` | Odczyt w B/s (0 przy braku obsługi) |
| 6 | `{disk-write}` | Zapis w B/s (0 przy braku obsługi) |
| 7 | `{threads}` | Liczba wątków |
| 8 | `{cpu-percentage}` | Użycie CPU w procentach |
| 9 | `{mem-formatted}` | RSS sformatowany |
| 10 | `{disk-read-formatted}` | Odczyt sformatowany |
| 11 | `{disk-write-formatted}` | Zapis sformatowany |

#### `tpm`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{version}` | Wersja TPM |
| 2 | `{description}` | Opis TPM |

#### `uptime`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{days}` | Dni od rozruchu |
| 2 | `{hours}` | Godziny od rozruchu |
| 3 | `{minutes}` | Minuty od rozruchu |
| 4 | `{seconds}` | Sekundy od rozruchu |
| 5 | `{milliseconds}` | Milisekundy od rozruchu |
| 6 | `{boot-time}` | Czas rozruchu lokalny |
| 7 | `{years}` | Pełne lata od rozruchu |
| 8 | `{days-of-year}` | Dni ponad pełne lata |
| 9 | `{years-fraction}` | Lata jako ułamek |
| 10 | `{formatted}` | Czas działania sformatowany |

#### `users`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{name}` | Nazwa użytkownika |
| 2 | `{host-name}` | Nazwa hosta |
| 3 | `{session-name}` | Nazwa sesji |
| 4 | `{client-ip}` | IP klienta |
| 5 | `{login-time}` | Czas logowania lokalny |
| 6 | `{days}` | Dni od logowania |
| 7 | `{hours}` | Godziny od logowania |
| 8 | `{minutes}` | Minuty od logowania |
| 9 | `{seconds}` | Sekundy od logowania |
| 10 | `{milliseconds}` | Milisekundy od logowania |
| 11 | `{years}` | Pełne lata od logowania |
| 12 | `{days-of-year}` | Dni ponad pełne lata |
| 13 | `{years-fraction}` | Lata jako ułamek |

#### `version`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{project-name}` | Nazwa projektu |
| 2 | `{version}` | Wersja |
| 3 | `{version-tweak}` | Numer korekty wersji |
| 4 | `{build-type}` | Typ kompilacji debug lub release |
| 5 | `{sysname}` | Nazwa systemu |
| 6 | `{arch}` | Architektura |
| 7 | `{cmake-built-type}` | Typ kompilacji CMake (Debug, Release, RelWithDebInfo, MinSizeRel) |
| 8 | `{compile-time}` | Data i czas kompilacji |
| 9 | `{compiler}` | Kompilator |
| 10 | `{libc}` | Biblioteka libc |

#### `vulkan`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{driver}` | Nazwa sterownika |
| 2 | `{api-version}` | Wersja API |
| 3 | `{conformance-version}` | Wersja zgodności |
| 4 | `{instance-version}` | Wersja instancji |

#### `wallpaper`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{file-name}` | Nazwa pliku |
| 2 | `{full-path}` | Pełna ścieżka |

#### `weather`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{result}` | Odpowiedź pogodowa |

#### `wifi`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{inf-desc}` | Opis interfejsu |
| 2 | `{inf-status}` | Stan interfejsu |
| 3 | `{status}` | Stan połączenia |
| 4 | `{ssid}` | SSID |
| 5 | `{bssid}` | BSSID |
| 6 | `{protocol}` | Protokół |
| 7 | `{signal-quality}` | Jakość sygnału w procentach |
| 8 | `{rx-rate}` | Prędkość odbioru |
| 9 | `{tx-rate}` | Prędkość wysyłania |
| 10 | `{security}` | Algorytm zabezpieczeń |
| 11 | `{signal-quality-bar}` | Pasek jakości sygnału |
| 12 | `{channel}` | Numer kanału |
| 13 | `{channel-width}` | Szerokość kanału w MHz |
| 14 | `{band}` | Pasmo w GHz |

#### `wm`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{process-name}` | Nazwa procesu |
| 2 | `{pretty-name}` | Nazwa czytelna |
| 3 | `{protocol-name}` | Protokół |
| 4 | `{plugin-name}` | Nazwa wtyczki |
| 5 | `{version}` | Wersja |

#### `wmtheme`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{result}` | Motyw menedżera okien |

#### `zpool`

| Nr | Zmienna | Znaczenie |
|---:|---|---|
| 1 | `{name}` * | Nazwa puli |
| 2 | `{guid}` * | GUID puli |
| 3 | `{state}` | Stan puli |
| 4 | `{size-used}` | Użyta przestrzeń |
| 5 | `{size-allocated}` | Przydzielona przestrzeń |
| 6 | `{size-total}` | Całkowita przestrzeń |
| 7 | `{used-percentage}` | Użycie w procentach |
| 8 | `{allocated-percentage}` | Przydział w procentach |
| 9 | `{frag-percentage}` | Fragmentacja w procentach |
| 10 | `{used-percentage-bar}` | Pasek użycia |
| 11 | `{allocated-percentage-bar}` | Pasek przydziału |
| 12 | `{frag-percentage-bar}` | Pasek fragmentacji |
| 13 | `{is-readonly}` | Czy tylko do odczytu |

## 10. Przykłady

### 10.1. Home Manager — obraz i dane sprzętowe

```nix
{ lib, ... }:

{
  programs.fastfetch = {
    enable = lib.mkDefault true;

    settings = {
      "$schema" = "https://raw.githubusercontent.com/fastfetch-cli/fastfetch/2.71.0/doc/json_schema.json";

      logo = {
        type = "kitty";
        source = "${./logo.png}";
        width = 32;
        height = 16;
        position = "left";
        padding = {
          top = 1;
          left = 2;
          right = 4;
        };
      };

      display = {
        separator = "  │  ";
        key = {
          type = "both-1";
          width = 0;
        };
        color = {
          keys = "#89b4fa";
          title = "#b4befe";
          output = "#cdd6f4";
          separator = "#585b70";
        };
        size = {
          binaryPrefix = "iec";
          ndigits = 1;
        };
        temp = {
          unit = "C";
          ndigits = 0;
        };
      };

      modules = [
        "title"
        "separator"
        { type = "os"; format = "{name} {version}"; }
        { type = "kernel"; format = "{release}"; }
        "host"
        "uptime"
        "break"
        {
          type = "cpu";
          temp = true;
          format = "{name} ({cores-physical}C/{cores-logical}T){?temperature} - {temperature}{?}";
        }
        { type = "gpu"; temp = true; hideType = "integrated"; }
        "memory"
        "swap"
        { type = "disk"; folders = [ "/" ]; }
        "break"
        "de"
        "wm"
        "shell"
        "terminal"
        "terminalfont"
        "break"
        { type = "colors"; symbol = "circle"; }
      ];
    };
  };
}
```

### 10.2. Paski zajętości RAM i dysku

Fragment `programs.fastfetch.settings`:

```nix
{
  logo.type = "none";

  display = {
    percent.type = [ "bar" "num" "num-color" ];
    bar = {
      width = 12;
      char = {
        elapsed = "■";
        total = "·";
      };
      border = {
        left = "[";
        right = "]";
      };
    };
  };

  modules = [
    {
      type = "memory";
      key = "RAM";
      percent = { green = 50; yellow = 80; };
      format = "{used} / {total} {percentage-bar} {percentage}";
    }
    {
      type = "disk";
      folders = [ "/" ];
      percent = { green = 70; yellow = 90; };
      format = "{size-used} / {size-total} {size-percentage-bar} {size-percentage}";
    }
  ];
}
```

### 10.3. Etykiety własne i podział na sekcje

```nix
modules = [
  { type = "custom"; key = " "; format = "{##89b4fa}SYSTEM{#}"; }
  { type = "os"; key = "Distribution"; }
  { type = "kernel"; key = "Linux"; }
  "break"
  { type = "custom"; key = " "; format = "{##a6e3a1}HARDWARE{#}"; }
  "cpu"
  "gpu"
  "memory"
  "break"
  { type = "colors"; symbol = "block"; block.width = 3; }
];
```

### 10.4. NixOS: informacje o generacji i Secure Boot

```nix
modules = [
  "os"
  {
    type = "command";
    key = "Generation";
    text = "basename $(readlink /nix/var/nix/profiles/system) | cut -d- -f2";
    useOutput = "stdout";
  }
  "bootmgr"
  "tpm"
  {
    type = "packages";
    key = "Packages";
    format = "System: {nix-system}, User: {nix-user}";
  }
];
```

`Generation`: numer generacji profilu systemowego NixOS.

### 10.5. Laptop i desktop — osobne moduły

```nix
modules = [
  "title"
  "os"
  "cpu"
  "gpu"
  "memory"
  {
    type = "battery";
    condition.system = "Linux";
    percent = { green = 70; yellow = 30; };
    format = "{capacity-bar} {capacity}{?status} ({status}){?}";
  }
  {
    type = "display";
    compactType = "original-with-refresh-rate";
  }
];
```

### 10.6. Konfiguracja bez grafiki (JSONC)

```jsonc
{
  "$schema": "https://raw.githubusercontent.com/fastfetch-cli/fastfetch/2.71.0/doc/json_schema.json",
  "logo": null,
  "general": { "detectVersion": false },
  "display": { "key": { "width": 12 }, "showErrors": false },
  "modules": ["title", "os", "kernel", "cpu", "memory", "uptime"]
}
```

## Źródła

- [Schemat JSON — Fastfetch 2.71.0](https://raw.githubusercontent.com/fastfetch-cli/fastfetch/2.71.0/doc/json_schema.json)
- [Format String Guide](https://github.com/fastfetch-cli/fastfetch/wiki/Format-String-Guide)
- [Kod formatowania 2.71.0](https://github.com/fastfetch-cli/fastfetch/blob/2.71.0/src/common/impl/format.c)
- [Kod drukowania etykiet i wartości 2.71.0](https://github.com/fastfetch-cli/fastfetch/blob/2.71.0/src/common/impl/printing.c)
- [Color Format Specification](https://github.com/fastfetch-cli/fastfetch/wiki/Color-Format-Specification)
- [Logo options](https://github.com/fastfetch-cli/fastfetch/wiki/Logo-options)

