# hkk-pc — plan dysków i odzyskiwania systemu

Ustalenia projektowe z 15–16 grudnia 2026 r. Konfiguracje `hkk-pc` i `hkk-rescue` czekają na implementację w [flake.nix](../flake.nix). Plan nie obejmuje zgody na formatowanie dysków.

## Podział dysków

| Dysk | Docelowa rola |
|---|---|
| Crucial CT500P5PSSD8, NVMe 500 GB | ESP i LUKS2 `cryptroot`. Jeden Btrfs dla systemu, `/nix`, `/home` i lokalnych snapshotów. Docker w całości na Crucialu. |
| Intel SSDPEKKW128G7, NVMe 128 GB | Własna ESP ok. 2 GiB, LUKS2 `cryptrescue` ok. 24 GiB i LUKS2 `cryptwork` na pozostałym miejscu, ok. 93 GiB. |
| ADATA SU900, SATA 256 GB | `cryptstorage1`, pierwszy składnik wspólnego magazynu Btrfs. |
| SanDisk SDSSDH3, SATA 1 TB | `cryptstorage2`, drugi składnik tego samego magazynu. |

`@root`, `@home` i `@nix` współdzielą pojemność Cruciala. Zachowujemy snapshoty roota i home oraz obsługę przez Snapper, `hkk-rebuild` i `hkk-restore`. Bez LVM Thin i bez dołączania Intela do tego Btrfs.

Podczas instalacji oba dyski SATA przygotujemy od zera. Każdy otrzyma własny kontener LUKS2, a oba otwarte urządzenia utworzą jeden system plików Btrfs. Obecny magazyn ma dane w profilu `single`, metadane i bloki systemowe w `RAID1`. Profile nowego magazynu i punkty montowania pozostają do ustalenia. Przed migracją sprawdzić kopię danych i integralność magazynu ze względu na historyczne błędy Btrfs.

## Do zrobienia — wybór dysków do testów SMART

W [module testów SMART](../modules/storage/smart/tests.nix) zastąpić domyślne odwołanie do `disk.main.device` listą ścieżek `device` ze wszystkich wpisów `config.disko.devices.disk`. Zachować możliwość podania własnej listy przez `services.smartd.tests.devices`. Sprawdzić host z jednym dyskiem, PC z wieloma dyskami, start bez Intela i VM z wyłączonym SMART.

## Intel podczas normalnej pracy

Jeden Btrfs na `cryptwork`. Subwolumeny współdzielą wolne miejsce.

| Subwolumen | Punkt montowania |
|---|---|
| `@cache_hkk` | `/home/hkk/.cache` |
| `@tmp` | `/tmp` na dysku |
| `@var_tmp` | `/var/tmp` |
| `@var_cache` | `/var/cache` |
| `@var_log` | `/var/log` |
| `@nix_build` | `/var/tmp/nix-build` dla lokalnych kompilacji Nix |
| `@coredump` | `/var/lib/systemd/coredump` |
| `@swap` | `/swap`, plik 4 GiB o niższym priorytecie niż ZRAM |

Przy braku Intela lub nieudanym otwarciu `cryptwork` system ma automatycznie użyć ścieżek zastępczych na Crucialu i samego ZRAM. Decyzja ma zapaść przed startem zależnych usług. Bez dodatkowych pytań o hasło i bez opcji wyboru wariantu w menu. Po zalogowaniu powiadomienie KDE. Przy awarii w trakcie pracy wystarczy odzyskanie działania po restarcie.

## Odblokowywanie

1. Użytkownik podaje hasło do `cryptroot` w Plymouth.
2. Na zaszyfrowanym Crucialu osobne kontenery `/nix/var/secrets/age.luks` i `/nix/var/secrets/disks.luks` korzystają z TPM2, wspólnej polityki PCR i jednego PIN-u odzyskiwania tej polityki.
3. `disks.luks` przechowuje osobne pliki kluczy do `cryptwork`, `cryptstorage1` i `cryptstorage2`. Każdy z tych wolumenów i oba kontenery z sekretami mają indywidualne hasła awaryjne LUKS ustalane ręcznie, zgodnie ze wzorcem [age.luks](../packages/hkk-sops-migrate/migrate.sh).
4. Otwarte kontenery pozostają aktywne przy blokadzie ekranu. Bez automatycznego zamykania magazynów kluczy.

## Rescue i integracja

`hkk-rescue` ma być minimalną instalacją NixOS z lokalną konsolą tekstową, bez środowiska graficznego. Ma uruchamiać się niezależnie z Intela, również bez Cruciala. Rezygnujemy z replikacji snapshotów na Intela.

- `cryptrescue` ma własne hasło LUKS2 wpisywane ręcznie przy starcie Rescue. Odblokowanie działa bez TPM, SOPS i plików kluczy z Cruciala. Podczas zwykłego startu `hkk-pc` wolumen pozostaje zamknięty.
- Po odblokowaniu Rescue automatycznie loguje użytkownika `root` na lokalnej konsoli. Serwer SSH pozostaje wyłączony. Każdy, kto zna hasło do `cryptrescue`, uzyskuje lokalny dostęp administracyjny do Rescue.

Oba systemy mają korzystać z Lanzaboote i tego samego klucza podpisującego Secure Boot (`db`). Rescue ma własną ESP i nie wymaga polityki TPM do rozruchu. Po wymianie płyty głównej przy włączonym Secure Boot nowe UEFI musi ufać obrazowi rozruchowemu Rescue jeszcze przed wyświetleniem pytania o hasło LUKS.

### Polityka TPM i podpisywanie Rescue

- Podpisywać obrazy Rescue z poziomu `hkk-pc`. Na Intel przekazywać podpisane pliki rozruchowe bez prywatnych kluczy `db`, `KEK` i `PK`. Chronić kopię kluczy poza komputerem.
- Tylko `hkk-pc` zarządza [polityką PCR](../modules/secure-boot.nix) dla `age.luks` i `disks.luks`. Docelowy zestaw to `[ 0 1 4 7 ]`. Do dozwolonych wariantów PCR 4 włączamy wyłącznie rozruch zatwierdzonych generacji `hkk-pc`. Obrazy Rescue pozostają poza tym zestawem.
- W `hkk-rescue` ustawić `boot.lanzaboote.measuredBoot.enable = false`. Rescue nie tworzy własnej polityki i nie aktualizuje polityki głównego systemu. Hasła awaryjne LUKS pozostają dostępne do ręcznego odblokowania.

### Test dostępu do sekretów po wdrożeniu

1. W zatwierdzonej generacji `hkk-pc` potwierdzić automatyczne otwarcie obu kontenerów przez TPM.
2. Uruchomić podpisane Rescue i ręcznie otworzyć `cryptroot`. Dla obu kontenerów potwierdzić odmowę TPM z powodu niezgodności polityki PCR. Wykluczyć błędy wynikające z braku urządzenia, pliku polityki lub narzędzi.
3. Wrócić do tej samej generacji `hkk-pc` i sprawdzić, czy oba kontenery ponownie otwierają się automatycznie bez procedury odzyskiwania TPM.

Do ustalenia pozostają aktualizacje i sposób uruchamiania Rescue.

Przy implementacji uwzględnić [układ Disko dla hkk-pc](../hosts/hkk-pc/disko.nix), [obsługę swapu](../modules/storage/swap.nix) oraz [hkk-restore](../packages/hkk-restore/hkk-restore.sh). Tryb `combined` wymaga pracy offline, dostępnej generacji w `@nix`, snapshotów i partycji EFI. Skrypt montuje `@var_log` z dysku systemowego. Trzeba zachować tam zapasowy subwolumen lub dostosować skrypt.
