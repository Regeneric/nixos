# NixOS configuration reference

This reference covers the configuration interfaces supplied by the [NixOS modules](../modules/default.nix), the [Home Manager modules](../home/hkk/base.nix), the [development environments](../development/rpi-pico/default.nix) and the maintenance tools. The [flake](../flake.nix) selects the modules and [flake.lock](../flake.lock) pins their dependencies.

## Contents

| Section | Reference entries |
| --- | --- |
| [Configuration model](#configuration-model) | [Scope and precedence](#module-scope-and-precedence) · [Inspection and activation](#inspection-and-activation) |
| [System services](#system-services) | [Base system](#base-system) · [Nix store and logs](#nix-store-and-logs) · [Battery charging](#battery-charging-and-power-management) |
| [Accounts and authentication](#accounts-and-authentication) | [Accounts and SOPS](#local-accounts-and-secrets) · [SSH](#ssh) · [PAM](#pam-policies) · [Administrative passwords](#administrative-passwords) |
| [Networking](#networking) | [DNS and firewall](#dns-and-firewall) · [Pi-hole](#pi-hole-container) · [HTTPS and ACME](#https-and-acme) · [Captive portals](#captive-portals) · [IPsec](#ipsec) |
| [Boot and storage](#boot-and-storage) | [Secure Boot](#secure-boot-and-measured-boot) · [Key migration](#key-migration-and-recovery) · [Disk layout](#disk-layout) · [LUKS containers](#luks-containers) · [Unlocking](#automatic-and-interactive-unlocking) · [Disk keys](#disk-key-management) · [Mounts](#mount-groups) · [UDisks](#udisks-visibility) · [Swap](#swap-and-zram) · [SMART and scrub](#smart-and-btrfs-maintenance) |
| [Snapshots and recovery](#snapshots-and-recovery) | [Snapper](#snapper-policies) · [Rebuilds](#rebuild-transactions) · [Restore](#restoring-data-and-boot-files) · [Rescue](#rescue-management) · [Installation](#initial-installation) |
| [Applications](#applications) | [Packages and exclusions](#package-selection) · [Brave](#brave-and-file-associations) · [Vesktop](#vesktop) · [Obsidian](#obsidian) · [VSCodium and Fastfetch](#vscodium-and-fastfetch) |
| [Plasma desktop](#plasma-desktop) | [Session](#session-and-workspace) · [Displays and input](#displays-and-input-devices) · [PowerDevil](#powerdevil-profiles) · [Panels](#panel-layout) · [Widgets](#widget-settings) · [Dolphin](#dolphin-and-xdg-directories) · [Desktop services](#desktop-applications-and-services) |
| [Shell and development](#shell-and-development) | [Shells](#interactive-shells) · [Git](#git) · [Editor profiles](#editor-profiles) · [direnv](#direnv-integration) · [Pico SDK](#raspberry-pi-pico-sdk) · [USB access](#usb-access) |
| [Option index](#option-index) | [NixOS options](#nixos-options) · [Home Manager options](#home-manager-options) |

## Configuration model

### Reading an option entry

Each option belongs to a module scope. A prefix in a table heading applies to all relative field names in that table. For example, the field `size` under `swapFile` denotes `swapFile.size` in a NixOS module.

**Default** denotes the value supplied by the declaration or the shared module before local overrides. A conditional default lists its dependencies. **Required** indicates that an enabled feature or a declared record needs an explicit value. An empty attribute set normally declares no instances. The effective value is available through [configuration inspection](#inspection-and-activation).

### Module scope and precedence

| Scope | Definition site | Example option |
| --- | --- | --- |
| Shared system settings | A module imported by [modules/default.nix](../modules/default.nix) | `services.pipewire.enable` |
| Local system settings | An entry in `hosts/<host>/default.nix` or one of its imports | `swapFile.size` |
| Shared user settings | [Shared home profile](../home/hkk/base.nix) or [application module](../home/programs/default.nix) | `programs.brave.enable` inside Home Manager |
| Local user settings | `home/hkk/<host>/default.nix` or its imports | `programs.plasma.display.outputs` |
| User `root` | [Root profile](../home/root/default.nix) | `programs.htop.enable` inside Home Manager |
| Pi-hole container | `containers.pihole.config` in a system module or the [container imports](../modules/networking/pihole/default.nix) | `services.pihole-ftl.settings` inside the container |

A file takes effect through an import or a direct reference. A new module referenced from the import list must be present in the Git index for a Git-backed flake. The containing directory alone does not activate the module.

A regular definition overrides `lib.mkDefault`. Two conflicting regular scalar definitions require a change at the original definition or an explicit priority. Lists at equal priority normally concatenate. An ordinary list replaces a list supplied only through `lib.mkDefault`. Import order does not resolve conflicting scalar definitions. `lib.mkForce` overrides regular definitions and can suppress contributions from other modules.

Unless specified otherwise, examples are complete NixOS module expressions. Each example is independent. Where a host already assigns the option directly, the example replaces the corresponding assignment. Home Manager examples are labelled separately. Angle brackets in option names identify variable components. Paths in shell examples are relative to the repository root.

**Example — system and user settings**

The following module disables Bluetooth and the user’s Vesktop installation in a configuration that inherits both defaults.

```nix
{
  hardware.bluetooth.enable = false;
  home-manager.users.hkk.programs.vesktop.enable = false;
}
```

### Inspection and activation

The `config` attribute provides the merged value. The `options` attribute provides the declaration and definition locations. Some options have no declared default and obtain their value from an imported module.

The examples use the shell variable `target` for a configuration name. The following commands list the available names and select the local host when its name matches a flake output.

```sh
nix eval --json .#nixosConfigurations --apply builtins.attrNames
target="$(cat /etc/hostname)"
nix eval --json .#nixosConfigurations."$target".config.hardware.battery.chargeThresholds
nix eval --json .#nixosConfigurations."$target".config.home-manager.users.hkk.programs.vesktop.enable
nix eval --json .#nixosConfigurations."$target".options.swapFile.size.default
nix eval --json .#nixosConfigurations."$target".options.swapFile.size.files
```

For a collection of named records, `type.getSubOptions` exposes the schema of a single record. The example lists the fields supported by a [mount group](#mount-groups). The internal `_module` entry is part of the Nix module system.

```sh
nix eval --json .#nixosConfigurations."$target".options.hkk.storage.mounts.type \
  --apply 'type: builtins.attrNames (type.getSubOptions [])'
```

The first command below evaluates one system. The second builds that system without activation or a result symlink. The third evaluates flake outputs, including packages and development shells, without building the checks.

```sh
nix eval --raw .#nixosConfigurations."$target".config.system.build.toplevel.drvPath
nix build --no-link --no-write-lock-file .#nixosConfigurations."$target".config.system.build.toplevel
nix flake check --no-build --no-write-lock-file --keep-going
```

The [installer preconditions](#initial-installation) can cause the flake-wide check to fail independently of host evaluation. A successful evaluation does not exercise hardware, unlock volumes or start services.

The [activation guard](../modules/hkk-rebuild.nix) is enabled by default. The `switch`, `boot` and `test` actions of `hkk-rebuild` require root access, a local Git checkout, a configuration name and a lock file that requires no update. The selected host must match the target machine.

| Command on the selected system | Effect |
| --- | --- |
| `sudo hkk-rebuild test --flake .#"$target"` | Activates the target for the running session without selecting it for the next boot. |
| `sudo hkk-rebuild boot --flake .#"$target"` | Selects the target for the next boot. Transaction completion depends on the subsequent boot. |
| `sudo hkk-rebuild switch --flake .#"$target"` | Activates the target and selects it for subsequent boots. |
| `sudo hkk-rebuild status` | Reports transaction state. See [Rebuild transactions](#rebuild-transactions). |

The system and home profiles specify `stateVersion = "26.11"`. Input revisions are recorded in `flake.lock`. Changes to compatibility settings require a separate assessment of the affected persistent data.

## System services

### Base system

The following defaults apply when the corresponding modules are imported.

| Module | Options and defaults | Effect |
| --- | --- | --- |
| [Boot](../modules/boot.nix) | `boot.kernelPackages = pkgs.linuxPackages_latest`, `boot.loader.efi.canTouchEfiVariables = true` | Selects the kernel package set and permits EFI variable updates. A different package set, such as `pkgs.linuxPackages_zen`, can replace the default. |
| [Temporary files](../modules/boot.nix) | `boot.tmp.useTmpfs = false`, `boot.tmp.cleanOnBoot = true` | Uses the disk-backed `/tmp` supplied by the [storage layout](#disk-layout). |
| [Plymouth](../modules/plymouth.nix) | `boot.plymouth.enable = true`, `boot.plymouth.theme = "breeze"` | Adds `quiet` to the kernel command line while enabled. |
| [Firmware](../modules/firmware.nix) | `hardware.enableRedistributableFirmware`, `hardware.enableAllFirmware`, `hardware.wirelessRegulatoryDatabase` and `services.fwupd.enable` default to `true` | The firmware package set and the update service are independent. |
| [Audio](../modules/audio.nix) | `services.pipewire.enable`, `alsa.enable`, `alsa.support32Bit` and `pulse.enable` under `services.pipewire` are enabled | WirePlumber and `security.rtkit.enable` follow PipeWire. The separate `services.pulseaudio.enable` defaults to `false`. |
| [Bluetooth](../modules/bluetooth.nix) | `hardware.bluetooth.enable = true`, `powerOnBoot = true`, `settings.General.ControllerMode = "dual"` | `powerOnBoot = false` leaves the controller off at startup while retaining Bluetooth support. |
| [Fonts](../modules/fonts.nix) | `fonts.fontconfig.enable = true`, `fonts.packages` | Installs Noto, Noto Color Emoji and JetBrains Mono Nerd Font. |
| [Time synchronization](../modules/ntp.nix) | `services.timesyncd.enable = true`, `networking.timeServers` | Uses the four numbered NixOS pool servers, from `0.nixos.pool.ntp.org` through `3.nixos.pool.ntp.org`. |
| [Locale](../modules/locale.nix) | `time.timeZone = "Europe/Warsaw"`, `i18n.defaultLocale = "en_US.UTF-8"` | `i18n.extraLocaleSettings.LC_TIME` uses `en_GB.UTF-8`. Address, identification, measurement, monetary, name, numeric, paper and telephone categories use `pl_PL.UTF-8`. |
| [Keyboard](../modules/locale.nix) | `services.xserver.xkb.layout = "pl"`, `services.xserver.xkb.variant = ""`, `console.keyMap = "pl2"` | Configures XKB and the virtual console separately. |

**Example — English date formatting and a US keyboard**

```nix
{
  i18n.extraLocaleSettings.LC_TIME = "en_US.UTF-8";
  services.xserver.xkb.layout = "us";
  console.keyMap = "us";
}
```

### Nix store and logs

[Nix settings](../modules/nix.nix) enable `nix-command` and `flakes`. The [package policy](../modules/packages.nix) sets `nixpkgs.config.allowUnfree = true`. Disabling this policy requires a review of the selected applications and firmware. Home Manager uses the host package set through `home-manager.useGlobalPkgs`.

| Option | Default | Description |
| --- | --- | --- |
| `nix.settings.auto-optimise-store` | `false` | Controls optimization as paths enter the store. |
| `nix.optimise.automatic` | `true` | Enables scheduled optimization. |
| `nix.optimise.dates`, `nix.optimise.persistent` | `[ "weekly" ]`, `true` | Set the schedule and catch-up behavior. |
| `nix.gc.automatic` | `false` | Leaves routine garbage collection to the [transaction tools](#rebuild-transactions). |

The [host journal](../modules/journald.nix) uses `services.journald.settings.Journal`. Storage is persistent and compressed. `SystemMaxUse` is `"1G"`, `SystemMaxFileSize` is `"64M"` and `RuntimeMaxUse` is `"128M"`. `MaxRetentionSec` is `"30day"` and `MaxFileSec` is `"1day"`. The Pi-hole container has [separate limits](#pi-hole-container).

[Core dumps](../modules/coredump.nix) are enabled by `systemd.coredump.enable`. Under `systemd.coredump.settings.Coredump`, `Storage = "external"` and `Compress = true` select compressed files. `ProcessSizeMax` and `ExternalSizeMax` are `"256M"` each. `MaxUse` is `"1G"`.

**Example — shorter journal retention and disabled core dumps**

```nix
{
  services.journald.settings.Journal = {
    SystemMaxUse = "512M";
    MaxRetentionSec = "14day";
  };
  systemd.coredump.enable = false;
}
```

### Battery charging and power management

[System power module](../modules/power/default.nix) · [Threshold implementation](../modules/power/power.py) · [PowerDevil profiles](#powerdevil-profiles)

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `hardware.battery.chargeThresholds.enable` | Boolean | `true` | Defines `hkk-charge-thresholds.service`. Application requires the battery threshold files in sysfs. |
| `hardware.battery.chargeThresholds.start` | Integer, 0–99 | `75` | Charge percentage below which charging may start. |
| `hardware.battery.chargeThresholds.stop` | Integer, 1–100 | `80` | Charge percentage at which charging stops. Must exceed `start` when enabled. |
| `powerManagement.enable` | Boolean | `true` | Enables system power management. |
| `services.power-profiles-daemon.enable` | Boolean | `true` | Enables platform power profiles. |
| `services.upower.enable`, `services.upower.usePercentageForPolicy` | Boolean | `true` | Enable UPower and percentage-based thresholds. |
| `services.upower.percentageLow`, `percentageCritical`, `percentageAction` | Percent | `20`, `10`, `5` | Set the low, critical and action levels. |
| `services.upower.criticalPowerAction` | String | `"Hibernate"` with disk swap, otherwise `"PowerOff"` | Selects the requested action. The expression tests `swapFile.enable` only. |

The full-charge service requires enabled thresholds, `stop < 100`, UPower and Plasma 6. The module applies the [PowerDevil patch](../patches/powerdevil.patch) and installs a [polkit rule](../modules/power/power.js) for active local members of `wheel`. On external power, `hkk-charge-full.service` temporarily selects 99% and 100%. Disconnecting external power or stopping the service restores the configured limits.

**Example — charge between 60% and 85%**

```nix
{
  hardware.battery.chargeThresholds = {
    enable = true;
    start = 60;
    stop = 85;
  };
}
```

Setting `hardware.battery.chargeThresholds.enable = false` removes the threshold service and the conditional full-charge integration. The UPower policy and platform profiles remain independent.

## Accounts and authentication

### Local accounts and secrets

[Users](../modules/users.nix) · [SOPS](../modules/sops.nix) · [Recipient rules](../.sops.yaml)

The account module sets `users.mutableUsers = false`. The `hkk` account belongs to `networkmanager` and `wheel` by default. Its shell is `pkgs.zsh`. Root inherits that shell. Bash, Zsh and Nushell are enabled at system level. A replacement for the default `users.users.hkk.extraGroups` list must include every group that should remain in that definition.

Each `hosts/<host>/sops.nix` sets `sops.defaultSopsFile`. The default format is YAML. The `hkk-password` and `root-password` entries supply `hashedPasswordFile` before user creation. Shared secrets and SSH host keys use explicitly selected files. The recipient rules in `.sops.yaml` determine which identities can decrypt each file.

| Option | Default | Effect |
| --- | --- | --- |
| `hkk.sops.tpm.enable` | `false` | When enabled, declares the `sops-age` container and changes the default identity path. |
| `sops.age.keyFile` | `"/nix/var/secrets/age.key"` | With TPM protection, the path becomes `/nix/var/secrets/age/age.key`. |
| `sops.age.generateKey` | `false` | Requires a provisioned identity. Both SSH key lookup lists are empty. |
| `sops.secrets.<name>.sopsFile` | Host file unless overridden | Selects the encrypted source for a secret. |
| `sops.secrets.<name>.key` | Secret name unless overridden | Selects the entry in a structured source file. |

**Example — an additional service credential**

The encrypted host file must contain the selected key. The consuming service can reference `config.sops.secrets."example/token".path` at runtime. Secret values must remain outside Nix expressions.

```nix
{
  sops.secrets."example/token" = {
    owner = "root";
    group = "root";
    mode = "0400";
  };
}
```

Changing the TPM option changes the expected location of a boot dependency. The corresponding identity must exist at the destination before activation. See [Key migration and recovery](#key-migration-and-recovery).

### SSH

[Server defaults](../modules/ssh/default.nix) · [Client and authorized keys](../modules/ssh/keys.nix)

`services.openssh.enable` defaults to `false`. An explicit assignment in `hosts/<host>/ssh.nix` takes precedence. The value `true` enables the server. The module sets `services.openssh.settings.AuthenticationMethods = "publickey"`, enables `PubkeyAuthentication` and disables both `PasswordAuthentication` and `KbdInteractiveAuthentication`.

The supplied SSH profiles set `services.openssh.generateHostKeys = false`. `services.openssh.hostKeys` references the matching encrypted host file for `rsa`, `ed25519` and `mldsa44-ed25519`. The server requires the corresponding SOPS entries. `users.users.hkk.openssh.authorizedKeys.keys` supplies the public keys accepted for `hkk`.

The client configuration is provisioned for both `hkk` and `root` independently of the server switch. The `keys` list in `modules/ssh/keys.nix` selects private and public file pairs from the shared file. Each pair requires `ssh-<name>` and `ssh-<name>.pub`. The binary SOPS source supplies `~/.ssh/config`.

### PAM policies

[Policy generator](../modules/pam/default.nix) · [Fingerprint integration](../modules/pam/fingerprint.nix) · [U2F](../modules/pam/u2f.nix) · [sudo](../modules/pam/sudo.nix)

The prefix `hkk.pam.<service>` accepts `sudo`, `su`, `polkit`, `login` and `kde`. The `polkit` entry maps to the PAM service `polkit-1`. SDDM autologin and `kde-fingerprint` have separate rules.

| Option | Accepted values | Default and behavior |
| --- | --- | --- |
| `hkk.pam.defaults.primary` | `"u2f"`, `"fingerprint"` | `"u2f"`. Supplies the default primary method. |
| `hkk.pam.defaults.fallback` | `null` or a method | `null`. A fallback must differ from the primary method. |
| `hkk.pam.<service>.primary` | A method | Inherits `defaults.primary`. |
| `hkk.pam.<service>.fallback` | `null` or a method | Inherits `defaults.fallback` when the primary matches the default primary. Otherwise `null`. |
| `hkk.pam.<service>.password` | Boolean | Defaults to `true` except for fingerprint-primary `login` and `kde`. Only those two services permit `false`. U2F retains the password requirement. |
| `hkk.pam.sudo.timeout` | `null` or nonnegative integer, seconds | `null` leaves the sudo default unchanged. U2F supplies `30` as a module default. `0` disables caching. |

Fingerprint authentication requires `services.fprintd.enable = true`. Password-free fingerprint authentication requires fingerprint as the primary method. KDE requires `password = false` when fingerprint is selected. Its fingerprint path uses `kde-fingerprint`. U2F reads `/etc/u2f-mappings` and uses `pam://nixos-hkk` for both origin and application ID.

The generated per-service U2F switch is a default. An explicit `security.pam.services.<pam-name>.u2f.enable` takes precedence. The merged PAM service determines whether the rule is active.

**Example — fingerprint authentication with a U2F fallback for sudo**

```nix
{
  services.fprintd.enable = true;
  hkk.pam.sudo = {
    primary = "fingerprint";
    fallback = "u2f";
    password = true;
  };
}
```

**Example — disable sudo credential caching**

```nix
{
  hkk.pam.sudo.timeout = 0;
}
```

### Administrative passwords

The [administrative password module](../modules/pam/admin-password.nix) adds a separate password check using [pam-pwdfile](../packages/pam-pwdfile/default.nix). The selected users authenticate against the generated password file. Configured hardware factors remain in the stack.

| `security.pam.adminPassword` field | Type | Default | Constraint |
| --- | --- | --- | --- |
| `enable` | Boolean | `false` | Enables separate administrative credentials. |
| `users` | List of strings | `[ "hkk" ]` | At least one existing account. Each requires a `<user>-admin-password` hash in the host secrets. |
| `services` | List of strings | `[ "sudo" "polkit-1" ]` | Only these two PAM service names are accepted. |

The module verifies the order and control flags of the generated rules during evaluation. Authentication changes require an independent recovery path and a successful login test before the existing administrative session ends.

## Networking

### DNS and firewall

[Network imports](../modules/networking/default.nix) · [Resolver](../modules/networking/dns.nix) · [Firewall](../modules/networking/firewall/default.nix)

`networking.networkmanager.enable` and `services.resolved.enable` default to `true`. The resolver enables caching, the stub listener and `/etc/hosts` lookup. Under `services.resolved.settings.Resolve`, `CacheFromLocalhost`, `DNSSEC`, `DNSOverTLS` and `LLMNR` default to `false`. `MulticastDNS` defaults to `"resolve"`.

| Condition | Resolver behavior | Firewall behavior |
| --- | --- | --- |
| Pi-hole enabled | NetworkManager DNS is forced to `"none"`. The container address becomes the resolver’s DNS server for `"~."`. `FallbackDNS` is empty. | [Pi-hole rules](../modules/networking/firewall/pihole.nft) allow local and container DNS, plus temporary portal exceptions. Remaining TCP and UDP traffic to destination ports 53 and 853 is rejected. |
| Pi-hole disabled | The module stops supplying the container route and defaults `FallbackDNS` to `"1.1.1.1"`. | Pi-hole and portal rules are omitted. IPsec rules remain conditional on the VPN configuration. |
| strongSwan and resolved enabled | The `conpeek` DNS delegate uses SOPS-provided servers and routing domains. `DefaultRoute = false` and `FirewallMark = 53001`. | [IPsec rules](../modules/networking/firewall/ipsec-dns.nft) accept marked DNS traffic on port 53 with an IPsec route and reject it otherwise. |

`networking.firewall.enable` and `networking.nftables.enable` default to `true`. Either Pi-hole or the IPsec DNS delegate requires nftables. The generated table is `inet hkk_dns`. `networking.nftables.checkRuleset` defaults to `false`. Runtime inspection is available through `resolvectl status` and `sudo nft list table inet hkk_dns` when the table exists.

### Pi-hole container

[Container module](../modules/networking/pihole/default.nix) · [FTL and web server](../modules/networking/pihole/pihole.nix) · [Unbound](../modules/networking/pihole/unbound.nix)

| Host option | Type | Module default | Effect |
| --- | --- | --- | --- |
| `networking.pihole.enable` | Boolean | `false` | Defines the container, NAT, resolver integration, firewall rules and administrative access. |
| `networking.pihole.https` | Boolean | `false` | Enables certificate provisioning and HTTPS when Pi-hole is enabled. |
| `containers.pihole.autoStart` | Boolean | `true` | Starts the configured container at boot. |
| `containers.pihole.privateNetwork` | Boolean | `true` | Provides the separate network attached to `ve-pihole`. |
| `containers.pihole.hostAddress` | IPv4 address | `"172.20.53.1"` | Host endpoint and authorized administration address. |
| `containers.pihole.localAddress` | IPv4 address | `"172.20.53.2"` | Container endpoint, DNS target and HTTPS host mapping. |

Within an enabled container, FTL listens on `eth0` and forwards to `127.0.0.1#5335`. Unbound forwards the root zone to Cloudflare over TLS on port 853. A port change requires matching values in the FTL upstream and Unbound server definitions.

**Example — disable the local DNS container**

```nix
{
  networking.pihole = {
    enable = false;
    https = false;
  };
}
```

**Example — keep filtering and change the container database retention**

```nix
{
  containers.pihole.config.services.pihole-ftl.settings.database.maxDBdays = 14;
}
```

| Container configuration | Location and default |
| --- | --- |
| Block lists | [lists.nix](../modules/networking/pihole/lists.nix) defines `services.pihole-ftl.lists` entries with `url`, `type`, `enabled` and `description`. The Gravity timer runs every six hours with up to 15 minutes of randomized delay. |
| Allowed domains | The `domains` list in [whitelist.nix](../modules/networking/pihole/whitelist.nix) generates `/etc/pihole-whitelist.txt`. Its initial value is empty. Replacing the complete FTL list at normal priority also replaces the default local allow-list entry. |
| Logging | [logs.nix](../modules/networking/pihole/logs.nix) disables FTL query logging and Unbound query and reply logs. `database.DBimport` is enabled and `maxDBdays` is 7. Persistent and volatile journals each have a 50 MB limit and seven-day retention. |
| Administration | [admin.nix](../modules/networking/pihole/admin.nix) supplies `pihole/password` from the shared SOPS file. The web ACL permits loopback and the host endpoint. FTL defaults to `settings.misc.readOnly = true`. |

### HTTPS and ACME

[HTTPS integration](../modules/networking/pihole/https.nix) · [Certificate definition](../modules/networking/acme/itcrowd.net.pl.nix) · [ACME defaults](../modules/networking/acme/default.nix)

`networking.acme."itcrowd.net.pl".enable` is a Boolean with a declared default of `false`. Pi-hole HTTPS supplies `true` as a module default and asserts that the zone remains enabled. Any enabled zone supplies `security.acme.acceptTerms = true` by default.

The certificate covers only `*.itcrowd.net.pl`. Additional names fail evaluation. The Cloudflare provider reads `cloudflare/itc-token` from the host secret file. The HTTP configuration uses port 80. The HTTPS configuration maps `dns.itcrowd.net.pl` to the container address, selects `"443s"`, mounts the certificate directory read-only and restarts FTL after renewal.

Setting `networking.pihole.https = false` in the host profile retains DNS filtering and selects HTTP for the panel. An independently enabled ACME zone remains active. A different zone requires changes in both the certificate module and the HTTPS integration.

### Captive portals

The [portal module](../modules/networking/pihole/captive-portal.nix) requires Pi-hole and NetworkManager. The connectivity probe uses `networking.networkmanager.settings.connectivity`. The default URI is `http://ping.archlinux.org/nm-check.txt`, the expected response is `NetworkManager is online`, the interval is 60 seconds and the timeout is 10 seconds.

`hkk-portal-notify.service` handles desktop notifications. An approved Wi-Fi connection can start `hkk-portal@.service` for up to five minutes. The [temporary DNS set](../modules/networking/firewall/captive-portal.nft) pairs an interface index with an IPv4 address. The [Plasma notification module](../home/modules/plasma/notifications.nix) suppresses the corresponding built-in alerts while the custom notification unit is defined.

### IPsec

[strongSwan module](../modules/networking/vpn-ipsec/default.nix) · [Production connection](../modules/networking/vpn-ipsec/connections/conpeek-prod.nix) · [Development connection](../modules/networking/vpn-ipsec/connections/conpeek-dev.nix)

`services.strongswan.enable` defaults to `true`. Both connections use `auto = "add"`. The production profile uses an EAP identity and the development profile uses an XAuth identity. The `connectionFiles` attribute set determines the available tunnel names, SOPS keys and helper allow-list. A new name must match `[a-zA-Z0-9][a-zA-Z0-9_-]*`.

Each connection requires entries under `vpn/<name>/` for `right`, `rightid`, `rightsubnet`, `psk`, `password`, `ike`, `esp`, `keyexchange`, `ikelifetime`, `lifetime` and the selected `eap_identity` or `xauth_identity`. Split DNS additionally reads `vpn/dns/servers` and `vpn/dns/domains`. Changes to the generated IPsec templates restart strongSwan.

| Command | Operation |
| --- | --- |
| `sudo hkk-ipsec-status` | Reports the configured tunnels. Accepts no tunnel argument. |
| `sudo hkk-ipsec-connect conpeek-dev` | Establishes the selected tunnel. |
| `sudo hkk-ipsec-disconnect conpeek-dev` | Disconnects the selected tunnel. |

The tunnel argument is optional only when exactly one connection exists. The [desktop policy](../modules/networking/vpn-ipsec/vpn-ipsec.rules) permits the active local `hkk` session to query and disconnect tunnels and requires authentication to connect. The [Plasma applet](../home/modules/plasma/widgets/plasma-ipsec.nix) requires Plasma and strongSwan. Setting `services.strongswan.enable = false` removes the conditional VPN integration. The network import list currently includes no WireGuard or SSL VPN module.

## Boot and storage

### Secure Boot and measured boot

[Secure Boot module](../modules/secure-boot.nix) · [PCR policy storage](../packages/hkk-tpm/pcrlock.nix) · [Lanzaboote patch](../patches/lanzaboote.patch)

The shared boot module enables systemd-boot by default. When Lanzaboote is enabled, the Secure Boot module forces `boot.loader.systemd-boot.enable = false`. The flake imports the patched Lanzaboote module. The following field names are relative to `boot.lanzaboote`.

| Field | Default or assignment | Description |
| --- | --- | --- |
| `enable` | `true` | Selects the signed boot configuration. |
| `pkiBundle` | `"/nix/var/secrets/secureboot"` | Directory containing signing material and sbctl state. |
| `configurationLimit` | `4` with measured boot, otherwise `10` | Limits boot menu generations independently of snapshot retention. |
| `allowUnsigned` | Fixed to `false` | Rejects unsigned output in the configured signing workflow. |
| `autoGenerateKeys.enable`, `autoEnrollKeys.enable` | Fixed to `false` | Key creation and firmware enrollment are separate provisioning steps. |
| `measuredBoot.enable` | `true` | Enables PCR policy integration and the TPM maintenance tools when Lanzaboote is active. |
| `measuredBoot.pcrs` | `[ 0 1 4 7 ]` | Supplies the PCR list to the policy tools. Recovery also checks specific firmware and bootloader PCRs. |
| `measuredBoot.autoCryptenroll.enable` | `false` | Leaves enrollment to the provisioning tools. |
| `measuredBoot.pcrlockDirectory` | `"/nix/var/secrets/pcrlock/pcrlock.d"` | Stores measurement components. |
| `measuredBoot.pcrlockPolicy` | `"/nix/var/secrets/pcrlock/pcrlock.json"` | Policy consumed by the initrd, migration and recovery tools. |

At the default policy paths a pre-switch check performs [policy migration](../packages/hkk-tpm/migrate-pcrlock.sh) for `switch` and `boot`. Changing either path affects that check. Disabling measured boot requires removal of dependent TPM containers, TPM-backed disk unlocking and Rescue management from the resulting configuration.

### Key migration and recovery

The [secret container module](../modules/storage/luks/secrets.nix) declares `hkk.secureBoot.tpm.enable` as a Boolean with default `false`. Enabling it mounts `/nix/var/secrets/secureboot.luks` over `<pkiBundle>/keys`. The writable sbctl database and GUID remain outside that mount. The [SOPS switch](#local-accounts-and-secrets) is independent.

**Provisioning sequence**

1. The source identity or signing keys must be available, with independent recovery copies. The migration tool requires an interactive root terminal, Secure Boot and the measurement components.
2. `hkk-secrets-migrate age` selects the age identity. `hkk-secrets-migrate secureboot` selects the signing keys. `hkk-secrets-migrate --all` selects both. The [migration script](../packages/hkk-secrets-migrate/migrate.sh) verifies TPM unlocking and preserves the source files.
3. After successful verification, the matching `hkk.sops.tpm.enable` or `hkk.secureBoot.tpm.enable` setting selects the migrated material for the next boot. The mount can hide existing files at the destination.
4. Verification after reboot covers the actual mount points, secret availability and signing material. The original copies remain relevant until the new mounts and offline recovery copies have been checked.

> **Warning.** The optional `--reset-policy` argument invalidates enrollments that depend on the previous policy. A change to a Nix option alone neither migrates keys nor reverses an earlier migration.

| Root command | Operation |
| --- | --- |
| [`hkk-tpm-prepare`](../packages/hkk-tpm/hkk-tpm-prepare.sh) | Prepares for a planned UEFI configuration change by omitting PCR 1 from the temporary policy. Full protection is expected on the next boot. |
| [`hkk-tpm-recover --check`](../packages/hkk-tpm/hkk-tpm-recover.sh) | Checks the policy, enrolled material, boot generation and predicted measurements. Reports whether a fresh boot is required. |
| `hkk-tpm-recover` | Recovers the policy for the selected generation. A fresh boot may be requested. The recovery PIN may be required. |
| `hkk-tpm-recover --firmware` | Replaces the firmware measurement baseline after explicit confirmation of the current firmware and Secure Boot variables. |
| `hkk-tpm-recover --bootstrap` | Uses the temporary recovery service bundle when a fresh boot is required. |
| `hkk-tpm-recover --resume` | Continues a pending operation. Normally invoked by `hkk-tpm-resume.service`. |
| `hkk-tpm-recover --cancel` | Removes pending recovery state and temporary service overrides. |

### Disk layout

The storage modules resolve devices through `disko.devices.disk.<disk>.content.partitions.<partition>`. A **device selection** is an attribute set whose keys are Disko disk names and whose values are lists of partition names. The [resolver](../modules/storage/lib.nix) converts LUKS partitions to `/dev/mapper/<name>` and extracts the inner filesystem and subvolume names.

The [restore plan](../packages/hkk-restore/plan.nix) and [runtime checks](#restoring-data-and-boot-files) impose additional layout constraints. The plan requires explicit, unique GPT partition UUIDs for the system and EFI partitions. The EFI partition must use the EFI System Partition type and a VFAT filesystem. The Btrfs mount points `/`, `/home`, `/nix`, `/.snapshots` and `/home/.snapshots` must each occur exactly once and use the same system partition. The generated plan refers to their declared subvolume names.

Disko describes the on-disk layout. Changes to a declaration do not move existing data. The [installer](#initial-installation) and [disk management tools](#disk-key-management) have separate operations that can format devices.

### LUKS containers

[Container definitions](../modules/storage/luks/containers.nix) · [Automatic unlocking](../modules/storage/luks/auto-unlock.nix)

`hkk.storage.luks.containers` defaults to `{}`. Each attribute defines a named LUKS2 image. All image paths must be unique and all mount points must be unique. Declaring any image requires Lanzaboote and measured boot.

| Field under `hkk.storage.luks.containers.<name>` | Type | Default | Description |
| --- | --- | --- | --- |
| `image` | Absolute path string | Required | Path to an existing image on the target system. |
| `mountpoint` | Absolute path string | Required | Directory for the decrypted ext4 filesystem. |
| `optional` | Boolean | `false` | Permits boot to continue when the image is unavailable and requests headless unlocking. |
| `onDemand` | Boolean | `false` | Excludes the image from the generated initrd and boot mounts. A separate consumer opens it. |

Boot containers are mounted read-only with `nodev`, `nosuid` and `noexec`. Their definitions describe access to already provisioned images. The module does not populate them.

### Automatic and interactive unlocking

The prefix `hkk.storage.luks` applies to both tables. An entry such as `devices.data = [ "archive" ]` selects the partition named `archive` on the Disko disk named `data`.

| Field | Type | Default | Effect |
| --- | --- | --- | --- |
| `autoUnlock.enable` | Boolean | `false` | Generates crypttab entries for additional LUKS volumes. Requires at least one device. |
| `autoUnlock.tpm` | Boolean | `false` | Declares the optional `disks` image at `/nix/var/secrets/disks.luks`, mounted at `/nix/var/secrets/disks`. Requires measured boot. |
| `autoUnlock.devices` | Device selection | `{}` | Selects target partitions. Each disk entry requires a nonempty list. |
| `autoUnlock.manualOnly` | Device selection | `{}` | Excludes the selected partitions from automatic unlocking and initrd prompt groups. |
| `onDemandKeys.<store>` | Device selection | No stores | Associates manual-only partitions with a named on-demand container. The targets require explicit partition UUIDs. |
| `prompt.enable` | Boolean | `false` | Generates ordered initrd unlock units from the [prompt groups](../modules/storage/luks/prompt.nix). |
| `prompt.groups` | Attribute set | `{}` | Defines one record per group. |

Automatic targets require `initrdUnlock = false`. They must be distinct LUKS partitions with unique mapper names. A target cannot supply a filesystem required for boot or for reading its own key store. The key path is `/nix/var/secrets/disks/<mapper>.key`. Crypttab entries use headless unlocking, disable password caching and allow a five-second device wait.

| Field under `prompt.groups.<group>` | Type | Default | Effect |
| --- | --- | --- | --- |
| `enable` | Boolean | `true` | Includes the group in prompt generation. |
| `devices` | Device selection | `{}` | An enabled group requires at least one target. Partitions and mapper names must be distinct across groups. |
| `priority` | Integer | `100` | Lower values run first. |
| `tries` | Positive integer | `3` | Maximum passphrase attempts. |
| `timeout` | Nonnegative integer | `0` | Passphrase timeout in seconds. Zero leaves the prompt without a time limit. |
| `deviceTimeout` | Positive integer | `5` | Device discovery timeout in seconds. |
| `passwordCache` | Boolean | `false` | Controls the cryptsetup password cache. |
| `required` | Boolean | `false` | Makes the prompt unit a required dependency of `initrd.target`. A missing device then fails the prerequisite check. |
| `unlessExists` | Absolute path string or `null` | `null` | Skips the prompt when the marker exists under the initrd’s `/sysroot`. |

A shared automatic and interactive target requires the same partition in both declarations. The marker must equal the `disks` image path with TPM protection, or the individual key file path otherwise. The presence of the marker suppresses the prompt even if subsequent key-based unlocking fails.

**Example — optional prompt for an existing data partition**

The example assumes an existing `data.archive` LUKS partition with `initrdUnlock = false` and no automatic or manual-only assignment.

```nix
{
  hkk.storage.luks.prompt = {
    enable = true;
    groups.archive = {
      devices.data = [ "archive" ];
      priority = 20;
      deviceTimeout = 10;
      tries = 2;
    };
  };
}
```

### Disk key management

[Command wrapper](../packages/hkk-disk-init/init.sh) · [Device plan](../packages/hkk-disk-init/plan.nix) · [Maintenance operations](../packages/hkk-disk-init/manage.py)

`hkk-disk-init` is installed when both `hkk.storage.luks.autoUnlock.enable` and `hkk.storage.luks.autoUnlock.tpm` are enabled. The installed command contains the device plan from the generation that built it. `DISK` denotes a Disko disk key. Except for `--list`, operations require root access, Secure Boot and an existing PCR policy. Changes require an interactive terminal.

| Invocation | Effect |
| --- | --- |
| `hkk-disk-init --list` | Prints disk names, mapper names, device paths and key file paths from the compiled plan. |
| `hkk-disk-init --verify` | Verifies the configured key stores and managed keys. |
| `hkk-disk-init --init` | Verifies existing stores and provisions missing stores for the declared encrypted volumes. Enrolls and verifies managed keys. |
| `hkk-disk-init --add DISK` | Adds a selected disk using the current plan. The operation can create a partition table and format the disk. |
| `hkk-disk-init --remove DISK` | Retires the disk and revokes its managed keys. Recovery passwords remain. The corresponding configuration must then be removed before rebuilding. |

> **Warning.** Disk operations can destroy data. Device identity, the compiled plan and recovery copies require verification before confirmation. An interrupted operation records its progress in `operation.json`. Resumption requires the original operation, matching device identity and matching plan.

### Mount groups

[Mount module](../modules/storage/mounts.nix) · [Preparation and permissions](../modules/storage/mounts.sh)

`hkk.storage.mounts` defaults to `{}`. A group associates one filesystem with one or more mount targets. A group name starts with an ASCII letter or digit and may also contain dots, underscores and hyphens.

| Field under `hkk.storage.mounts.<group>` | Type | Default | Description |
| --- | --- | --- | --- |
| `devices` | Device selection | Required | Exactly one selected partition must declare the filesystem. Additional members require Btrfs. |
| `mountpoint` | Absolute path string or `null` | `null` | Single whole-filesystem target. Mutually exclusive with a nonempty `subvolumes` map. |
| `subvolumes` | Attribute set of strings | `{}` | Maps each absolute target to a declared Btrfs subvolume name without the initial slash. |
| `options` | Nonempty list of nonempty strings | `[ "defaults" ]` | Supplies mount options. The module adds member device and subvolume options. |
| `fallback` | Absolute path string or `null` | `null` | Selects group-wide fallback storage. The path must be disjoint from all managed targets. |
| `permissions.<target>.owner` | Account name or `null` | `null` | Changes ownership of the mount root only. |
| `permissions.<target>.group` | Group name or `null` | `null` | Changes the group of the mount root only. |
| `permissions.<target>.mode` | Four octal digits as a string or `null` | `null` | Sets the mount root mode, for example `"0750"`. |

Each group requires exactly one target form. Targets must be unique across groups, absolute and free of empty, `.` or `..` components. Each LUKS member requires a permitted unlock method. A permission entry requires a writable mount, a declared target and at least one non-null field.

**Example — static Btrfs mount**

This declaration assumes that `data.archive` supplies Btrfs, contains `/@archive` and has an available unlock method if encrypted.

```nix
{
  hkk.storage.mounts.archive = {
    devices.data = [ "archive" ];
    subvolumes."/srv/archive" = "@archive";
    options = [ "noatime" "nodev" "nosuid" "nofail" ];
    permissions."/srv/archive" = {
      owner = "root";
      group = "users";
      mode = "0750";
    };
  };
}
```

With `fallback = null`, the module emits ordinary `fileSystems` entries. A static `nofail` mount receives a five-second device timeout unless one is specified. The corresponding permission service follows the mount unit.

With `fallback = "/fallback"`, `hkk-mounts-<group>.service` prepares all members under `/run/hkk-mounts-<group>`. Failure of any primary mount switches the entire group to directories under `/fallback/<group>`. Bind mounts expose the selected directories. The marker `/run/hkk-mounts-<group>.fallback` triggers a desktop notification. Files written to the fallback directories remain there after the primary device returns. The script performs no automatic reconciliation.

```sh
findmnt --mountpoint /srv/archive
systemctl status hkk-mounts-archive.service
journalctl -b -u hkk-mounts-archive.service
```

The last two commands apply only to a group with fallback enabled. A target named `/var/tmp/nix-build` also supplies a default for `nix.settings.build-dir`.

### UDisks visibility

The [UDisks module](../modules/storage/udisks.nix) generates udev rules. Visibility settings affect desktop discovery independently of the mount and unlock policy.

| Field under `hkk.storage.udisks` | Accepted values | Default |
| --- | --- | --- |
| `hide.luksPartitions` | Disk-to-partition lists or `"all"` for encrypted partitions | `{}` |
| `hide.mappers` | Disk-to-partition lists or `"all"` for decrypted mappings | `{}` |
| `hide.containers` | List of configured container names or `"all"` | `[]` |
| `useMapperNames` | Boolean. Provides a display name for unlabelled LUKS mappings. | `false` |

**Example — hide encrypted devices and retain their unlocked mappings**

```nix
{
  hkk.storage.udisks = {
    hide.luksPartitions = "all";
    hide.containers = "all";
    useMapperNames = true;
  };
}
```

### Swap and zram

The [swap module](../modules/storage/swap.nix) configures disk-backed swap and zram independently.

| Option | Type | Default | Effect |
| --- | --- | --- | --- |
| `swapFile.enable` | Boolean | `false` | Enables `/swap/swapfile` at priority 10. Requires `fileSystems."/swap"`. |
| `swapFile.size` | Positive integer, MiB | `32768` | Disk swap file size. |
| `zramSwap.enable` | Boolean | `true` | Enables compressed swap in memory. |
| `zramSwap.algorithm` | String | `"zstd"` | Compression algorithm. |
| `zramSwap.memoryPercent` | Integer | `50` | Proportion of RAM used to size zram. |
| `zramSwap.priority` | Integer | `100` | Makes zram the preferred swap device over the disk file. |
| `boot.kernel.sysctl."vm.swappiness"` | Integer | `60` | Kernel swap preference. |

The file inherits `nofail` from the mount. When disk swap is disabled and the mount remains configured, `hkk-swap-cleanup.service` removes a recognized swap file after checking the mount, path and file type. The setting also affects the [UPower critical action](#battery-charging-and-power-management).

**Example — 8 GiB of disk swap and zram sized at 25% of RAM**

```nix
{
  swapFile = {
    enable = true;
    size = 8 * 1024;
  };
  zramSwap.memoryPercent = 25;
}
```

### SMART and Btrfs maintenance

[smartd](../modules/storage/smart/default.nix) · [Test scheduling](../modules/storage/smart/tests.nix) · [Test runner](../modules/storage/smart/tests.sh) · [Btrfs scrub](../modules/storage/btrfs.nix)

`services.smartd.enable` and `services.smartd.autodetect` default to `true`. The module enables wall and system bus notifications and disables mail notifications. Separately, `services.btrfs.autoScrub.enable = true` schedules a scrub with `interval = "monthly"`.

| Field under `services.smartd.tests` | Type | Default | Description |
| --- | --- | --- | --- |
| `enable` | Boolean | `services.smartd.enable` | Generates timers for enabled test types. |
| `confirmation` | Boolean | `true` | Requires an affirmative desktop notification response. |
| `timeout` | Positive integer | `120` | Confirmation timeout in seconds. A timeout skips the test. |
| `acPowerOnly` | Boolean | `false` | Restricts the request and execution services to AC power. |
| `devices` | Nonempty list of device paths | Unique Disko disk paths | Paths must match `/dev/[a-zA-Z0-9_./:+-]+`. Unavailable devices are skipped. |
| `users` | Nonempty list of strings | `[ "hkk" ]` | Selects notification recipients and users authorized to start the test units. |
| `short.enable`, `extended.enable` | Boolean | `true` | Select the short and long self-tests independently. |
| `short.schedule` | systemd calendar string | `"Sat *-*-* 12:00:00"` | Weekly short test. |
| `extended.schedule` | systemd calendar string | `"*-*-01 14:00:00"` | Monthly extended test. |

The persistent user timers belong to the graphical session. Disabling confirmation still requires the user timer to run. The matching system services start the hardware tests. A successful start does not report the final drive test result.

**Example — unattended weekly short test during an AC-powered graphical session**

```nix
{
  services.smartd.tests = {
    confirmation = false;
    acPowerOnly = true;
    short.schedule = "Sun *-*-* 11:00:00";
    extended.enable = false;
  };
}
```

## Snapshots and recovery

### Snapper policies

[Snapper module](../modules/storage/snapshots.nix) · [Rebuild module](../modules/hkk-rebuild.nix) · [Restore module](../modules/hkk-restore.nix)

`services.snapper.configs.root` covers `/` and `services.snapper.configs.home` covers `/home`. Both use Btrfs. The shared policy enables timeline creation and cleanup, sets `snapshotInterval = "hourly"`, `cleanupInterval = "1d"` and `persistentTimer = true`, and disables `snapshotRootOnBoot`. Separate subvolumes require their own coverage.

| Field under `services.snapper.configs.<name>` | `root` | `home` |
| --- | --- | --- |
| `TIMELINE_LIMIT_HOURLY` | `"2-5"` | `"5-10"` |
| `TIMELINE_LIMIT_DAILY` | `"3-7"` | `"3-7"` |
| `TIMELINE_LIMIT_WEEKLY` | `0` | `"2-4"` |
| `TIMELINE_LIMIT_MONTHLY` | `0` | `"1-3"` |
| `TIMELINE_LIMIT_QUARTERLY`, `TIMELINE_LIMIT_YEARLY` | `0` | `0` |
| `TIMELINE_MIN_AGE` | `1800` seconds | `1800` seconds |
| `NUMBER_CLEANUP`, `NUMBER_MIN_AGE` | `true`, `3600` seconds | `true`, `3600` seconds |
| `NUMBER_LIMIT`, `NUMBER_LIMIT_IMPORTANT` | `"5-20"`, `10` | `"5-20"`, `10` |
| `QGROUP`, `FREE_LIMIT` | `""`, `"0.2"` | `""`, `"0.2"` |

**Example — disable periodic root snapshots and extend home retention**

```nix
{
  services.snapper.configs = {
    root.TIMELINE_CREATE = false;
    home.TIMELINE_LIMIT_DAILY = "7-14";
  };
}
```

The transaction tools use both Snapper configurations explicitly. Disabling timeline creation preserves that interface. Removing or renaming either configuration affects rebuild and restore operations. All five required subvolumes share one filesystem. Recovery after the loss of that filesystem requires an independent copy.

### Rebuild transactions

[Transaction implementation](../packages/hkk-rebuild/hkk-rebuild.sh) · [Activation commands](#inspection-and-activation)

The [command wrapper](../packages/hkk-rebuild/default.nix) forwards `build`, `dry-build`, `dry-run`, `dry-activate`, `edit`, `repl`, `list-generations`, `build-image`, `build-vm` and `build-vm-with-bootloader` to the installed `nixos-rebuild`. These actions create no transaction snapshots.

A transactional rebuild creates a record under `/nix/var/hkk-snapshots` with a UUID, Git revision, working tree status, system paths and root and home snapshot numbers. GC roots under `/nix/var/nix/gcroots/hkk-snapshots` retain the referenced closures. An unchanged target can finish as `no-change` without snapshots. The `boot` action enters `awaiting-boot` until the selected generation boots and verification succeeds.

| Field under `hkk.snapshotGenerations` | Type | Default | Description |
| --- | --- | --- | --- |
| `keep` | Positive integer | `10` | Upper retention target for eligible unprotected transactions. Also used for generation maintenance. |
| `minimum` | Positive integer | `3` | Lower retention bound during low-space cleanup. Must not exceed `keep`. |
| `freePercent` | Integer, 0–99 | `20` | Free-space threshold on `/`. Below this value the oldest eligible entries can be pruned down to `minimum`. |
| `guard` | Boolean | `true` | Requires a matching journaled activation for normal live-system `test`, `boot` and `switch` operations. |

`hkk-snapshot-boot.timer` first runs two minutes after boot and retries one minute after inactivity. The persistent `hkk-snapshot-cleanup.timer` runs daily. Automatic cleanup skips pending restore and GC operations. Protected transactions remain outside the automatic retention count.

| `hkk-rebuild` arguments | Operation |
| --- | --- |
| `list`, `status [UUID]` | List transactions or inspect state and snapshot consistency. |
| `recover UUID finish` | Complete an interrupted transaction after verifying that activation was attempted and the target is active. |
| `recover UUID abandon` | Mark an unresolved transaction as abandoned and protected. This leaves the running system in place. |
| `rollback UUID pre` or `rollback UUID post` | Activate the recorded system closure in a new transaction. The optional final action is `switch` by default or `boot`. Files in the data subvolumes remain unchanged. |
| `protect UUID`, `unprotect UUID` | Set or clear the transaction’s protection flag. |
| `cleanup` | Apply transaction retention. `cleanup --drop UUID` targets one eligible unprotected transaction for deletion. |
| `gc` | Run transaction-aware profile and store maintenance or resume interrupted maintenance. Requires the active system to match the system profile. |

### Restoring data and boot files

[Command syntax](../packages/hkk-restore/output.sh) · [Session handling](../packages/hkk-restore/session.sh) · [Layout validation](../packages/hkk-restore/validation.sh)

`hkk-restore` accepts three target forms. The target follows the subcommand. Operations require root privileges. `TRANSACTION` comes from `list`, `RESTORE-ID` from `history`, and a single snapshot `NUMBER` from `snapshots` for the selected volume.

| Target | Use |
| --- | --- |
| `--online` | Access the running system’s Btrfs filesystem in a private mount namespace. Data replacements take effect on reboot. |
| Managed offline session | `hkk-restore open HOST [--plan FILE]` selects a plan, opens the target and mounts it under `/mnt/hkk-restore/HOST`. Subsequent commands omit the target argument. `hkk-restore close` releases the session. |
| `TOP` | Absolute path under `/mnt` to the sole mount of the offline filesystem, using `subvolid=5`, without nested mounts. Manual boot operations also require an EFI device path by PARTUUID. |

The default session plan is `/etc/hkk-restore/hosts/HOST.json`. The system build exports `system.build.hkkRestorePlan` and embeds `hkk-restore/host.json` in the generation. The [runtime validator](../packages/hkk-restore/validation.sh) accepts schema version 1 and requires the subvolume names `@root`, `@home`, `@nix`, `@snapshots` and `@home_snapshots`. Renaming a subvolume requires corresponding changes to the restore implementation.

| Subcommand | Behavior |
| --- | --- |
| `check [TARGET] [--verify-store]` | Checks layout and state. Optional store verification checks closure contents. |
| `list [TARGET]`, `history [TARGET]`, `snapshots [TARGET] [VOLUME]` | Display newest entries first. `--page N` or `-p N` starts at 1. `--max-entries N` defaults to 5. |
| `restore [TARGET] TRANSACTION PHASE MODE` | Selects `pre` or `post` and one of the modes below. A manual boot operation appends the EFI path. |
| `single [TARGET] VOLUME NUMBER` | Restores an independent Snapper single snapshot. `VOLUME` is `root` or `home`. |
| `repair-boot [--generation N]` | Rewrites boot files offline, preserving the profile and data. A manual target uses `repair-boot TOP EFI [--generation N]`. |
| `undo [TARGET] RESTORE-ID` | Exchanges archived originals with the restored subvolumes. Subsequent writes are retained under a new ID. Boot-related undo requires offline access. |
| `resume [TARGET]` | Continues an interrupted operation using its journal. |
| `verify-boot` | Retries the running system’s `hkk-restore-verify.service` checks after a reboot. |
| `purge [TARGET] RESTORE-ID --dry-run` | Previews permanent deletion of archived originals and release of their GC root. Replacing `--dry-run` with `--yes` performs or resumes deletion. History and Snapper snapshots remain. |

| Restore mode | Restored state | Availability |
| --- | --- | --- |
| `root`, `home`, `both` | Selected data subvolumes | Online and offline |
| `system` | Root, system profile and boot files | Offline, restore protocol 1 |
| `combined` | System and home | Offline, restore protocol 1 |

**Example — inspect online recovery points**

```sh
sudo hkk-restore check --online
sudo hkk-restore list --online --max-entries 10
sudo hkk-restore snapshots --online home
sudo hkk-restore history --online
```

`hkk-restore restore --online TRANSACTION pre home --dry-run` validates a proposed home restore. The same preview flag applies to `single`, `undo` and `repair-boot`. Boot operations can require the signing container’s recovery passphrase even during a preview. After a restore, the originals remain archived pending boot verification. Online purge requires successful verification.

### Rescue management

[Management module](../modules/hkk-rescue.nix) · [Reminders](../packages/hkk-rescue/notifications.nix) · [Deployment](../packages/hkk-rescue/deploy.sh) · [Boot verification](../packages/hkk-rescue/verify.nix)

The module requires a target configuration supplied as `specialArgs.hkkRescueConfig`, Lanzaboote with measured boot, exactly one LUKS partition in `hkk.storage.luks.onDemandKeys.rescue` and an on-demand `hkk.storage.luks.containers.rescue` key store. Disk key management also requires the selected partition in `autoUnlock.manualOnly`.

| Field under `hkk.rescue` | Type | Default | Effect |
| --- | --- | --- | --- |
| `enable` | Boolean | `false` | Enables deployment and management of a separate recovery environment. |
| `autoInstall` | Boolean | `false` | Schedules initial installation one minute after boot, subject to readiness checks. |
| `cleanup.enable` | Boolean | `true` | Removes eligible old generations during updates. |
| `cleanup.keep` | Positive integer | `3` | Retention target. Current and verified generations receive additional protection. |
| `notifications.enable` | Boolean | `false` at declaration | Defaults to the Plasma 6 enablement state when Rescue management is active. |
| `notifications.intervalDays` | Positive integer | `28` | Interval between periodic update reminders. |

Automatic installation requires Secure Boot, the target disk, key image, PCR policy, signing material and absence of the `.installed` marker. A TPM-protected signing directory must be mounted. The user timer checks the installation summary and restore plan one minute after graphical login and then hourly.

The [`hkk-rescue` command](../packages/hkk-rescue/hkk-rescue.sh) accepts `status`, `generations`, `install`, `update`, `reboot` and `cleanup [--generation NUMBER]`. The last four operations accept `--dry-run`. Initial installation expects an empty prepared layout. An interrupted deployment requires the original action and generation.

**Example — retain five generations and disable periodic reminders**

```nix
{
  hkk.rescue = {
    cleanup.keep = 5;
    notifications.enable = false;
  };
}
```

### Initial installation

[Installer package](../packages/hkk-install/default.nix) · [Preflight and installation](../packages/hkk-install/install.sh)

The flake exports `packages.x86_64-linux.hkk-install`. This package has a fixed target and layout. Its host argument confirms the compiled target. It cannot select an arbitrary flake configuration.

Evaluation requires four destructible disks addressed by ID, five password-prompted LUKS partitions, the expected initrd prompt services, `/mnt` as the Disko root, a provisioned SOPS source, the pre-migration age path and signed boot with TPM protection of signing keys disabled. A configuration that has already migrated these keys can fail this assertion even when the system itself evaluates successfully.

The syntax is `hkk-install HOST [--dry-run]`. The package’s `host` binding supplies the accepted value. Preflight requires an interactive root terminal on a UEFI live system, unused target disks, an available age identity and a clean source revision. It verifies disk identities, secret decryption and the selected Git revision. `--dry-run` stops before disk modification.

> **Warning.** A confirmed installation erases all four selected disks. The installer generates signing keys and verifies the installed EFI images. Firmware key enrollment remains a separate operation. A failure after formatting requires inspection of the prepared mounts and the installer’s retry instructions before any further disk operation.

## Applications

### Package selection

[Application defaults](../home/programs/default.nix) · [System import](../modules/programs/default.nix) · [XDG integration](../home/modules/xdg.nix)

The application module is a NixOS module. It defines `programs.steam.enable` at system scope and extends `home-manager.users.hkk` with application modules and a package filter. The remaining examples in this section identify the applicable scope.

| Scope | Option | Default or shared contribution | Purpose |
| --- | --- | --- | --- |
| NixOS | `environment.systemPackages` | Contributions from system modules | Installs packages for the system. |
| NixOS | `programs.steam.enable` | `true` | Controls the system Steam module. |
| Home Manager | `home.packages` | `kdePackages.filelight`, `saleae-logic-2`, `pulseview`, `sigrok-cli`, `spotify` | Adds these packages to the merged user profile. Other modules may contribute additional packages. |
| Home Manager | `home.excludePackages` | `[]` | Removes matching package values from the merged `home.packages` list. Declared only in the extended user module. |
| Home Manager | `programs.<name>.enable` | `true` for `git`, `vim`, `btop`, `fastfetch`, `vesktop`, `brave`, `obsidian` and `vscodium` | Enables the corresponding program module and its configuration. |

The filter uses `lib.subtractLists` after list merging. Entries are package values from `pkgs`. A string such as `"spotify"` is invalid. The filter leaves system packages, development shells, module enable flags and separately declared launchers unchanged.

**Example — change the system and user application set**

```nix
{ pkgs, ... }:
{
  programs.steam.enable = false;
  home-manager.users.hkk = {
    home.packages = [ pkgs.kdePackages.kate ];
    home.excludePackages = [ pkgs.spotify pkgs.pulseview ];
    programs.vesktop.enable = false;
  };
}
```

Restoring an inherited package requires removing its entry from the exclusion list. Restoring an inherited program setting requires removing the local override. A separate definition of `home.excludePackages = []` contributes an empty list and does not cancel other exclusions.

**Inspection**

```sh
nix eval --json .#nixosConfigurations."$target".config.home-manager.users.hkk.home.packages \
  --apply 'packages: map (package: package.name) packages'
```

### Brave and file associations

[Browser profile](../home/programs/brave.nix) · [Chromium policies](../modules/programs/brave.nix) · [MIME associations](../home/modules/xdg.nix)

| Scope and prefix | Fields | Behavior |
| --- | --- | --- |
| Home Manager, `programs.brave` | `package`, `extensions` | Defaults to `pkgs.brave-origin` and a list of extension records identified by `id`. A regular list definition replaces the default set. |
| Home Manager, `programs.brave` | `commandLineArgs` | Selects Wayland, KWallet 6 and dark mode. |
| Home Manager, `programs.brave` | `dictionaries`, `nativeMessagingHosts` | Provides English and Polish dictionaries and Plasma browser integration. |
| NixOS, `programs.chromium` | `enable`, `extraOpts` | The policy module is enabled by default. Policies disable Rewards, Wallet, VPN, AI Chat, News and several reporting features. Spell checking uses Polish and US English. |
| NixOS, `programs.chromium` | `extraOptsRecommended` | Recommends a visible bookmark bar, disabled background mode and enabled hardware acceleration. |
| Home Manager, `xdg.mimeApps` | `enable`, `defaultApplications` | Selects Dolphin for directories and `brave-origin.desktop` for HTML, HTTP and HTTPS when Brave is enabled. |

The policy page is `brave://policy`. Changing the browser package can require a corresponding desktop entry change in both MIME associations and [Quicklaunch](#panel-layout). The module sets `force = true` for the configuration and data copies of `mimeapps.list`.

**Example — Home Manager browser profile with a single extension**

```nix
{
  programs.brave.extensions = [
    { id = "eimadpbcbfnmbkopoojfekhnkhdbieeh"; }
  ];
}
```

### Vesktop

The [Vesktop module](../home/programs/discord.nix) configures the client under `programs.vesktop.settings` and Vencord under `programs.vesktop.vencord.settings`. Both `programs.vesktop.mutableSettings` and `programs.vesktop.vencord.mutableSettings` default to `true`.

The client uses the stable branch, hardware acceleration, tray integration and minimize-to-tray. Client update checks and Vencord automatic updates are disabled. The field `vencord.settings.plugins.<plugin>.enabled` selects a plugin. Additional fields under the same plugin record configure its behavior.

**Example — Home Manager tray and plugin overrides**

```nix
{
  programs.vesktop = {
    settings.minimizeToTray = false;
    vencord.settings.plugins.ImageZoom.enabled = false;
  };
}
```

### Obsidian

[Vault module](../home/programs/obsidian/default.nix) · [Plugin selection](../home/programs/obsidian/plugins/default.nix) · [Property definitions](../home/programs/obsidian/plugins/properties.nix)

`programs.obsidian.vaults.<name>.target` specifies a directory relative to the home directory. A new attribute adds a vault. Existing vault declarations remain in effect. Changes to a target require separate handling of existing notes.

| Field under `programs.obsidian.defaultSettings` | Shared configuration |
| --- | --- |
| `app` | Spell checking in `pl` and `en-US`, line numbers and visible properties. Vim mode, live preview, readable line length and Markdown link mode are disabled. Links update automatically and use relative paths. |
| `appearance` | System theme, base font size 14, Inter text and JetBrains Mono code. |
| `corePlugins` | List of plugin names and records. [Daily notes](../home/programs/obsidian/plugins/daily-notes.nix) use `Daily`, `YYYY/MM/YYYY-MM-DD` and `Templates/Daily`. [File recovery](../home/programs/obsidian/plugins/file-recovery.nix) uses a five-minute interval and 30-day retention. [Templates](../home/programs/obsidian/plugins/templates.nix) have a separate record. |
| `communityPlugins` | [Dataview](../home/programs/obsidian/plugins/dataview.nix) and [Templater](../home/programs/obsidian/plugins/templater.nix). Dataview enables inline queries and disables JavaScript queries. Templater reads `Templates` with automatic creation triggers disabled. |
| `extraFiles."types.json".text` | JSON property type map, including text, lists, numbers, checkboxes, dates and timestamps. |

A regular definition of either plugin list replaces that default list. A change to one shared plugin can instead be made in its imported record. Core plugin records use `name` and community plugin records use `pkg`. Both support `enable` and `settings`.

**Example — Home Manager vault with core plugins only**

```nix
{
  programs.obsidian = {
    vaults.research.target = "Documents/Obsidian/Research";
    defaultSettings.communityPlugins = [];
  };
}
```

The `defaultSettings` change applies to all vaults inheriting that field.

### VSCodium and Fastfetch

The [VSCodium application module](../home/programs/vscodium/default.nix) sets `programs.vscodium.mutableExtensionsDir` and `programs.vscodium.profiles.default.mutableUserSettings` to `true`. The [common editor profile](../home/programs/vscodium/profiles/common.nix) supplies `userSettings` and `extensions`. Its defaults select a native title bar and disable compact Explorer folders. Development shells supply a [separate launcher](#editor-profiles) even when the Home Manager application is disabled.

The [Fastfetch module](../home/programs/fastfetch.nix) defines display, logo and module settings under `programs.fastfetch.settings`. `general.playerName` selects Spotify. `logo.type` defaults to `"kitty"` and `logo.source` selects the [bundled image](../assets/fastfetch/logo1.png). The ordered `modules` list selects the active information blocks. A definition in the module’s `let` expression becomes visible when referenced by that list. A complete replacement of the existing regular list requires an explicit override or an edit to the list.

**Example — Home Manager compact Fastfetch output**

```nix
{ lib, ... }:
{
  programs.fastfetch.settings.modules = lib.mkForce [
    "os" "kernel" "cpu" "memory" "uptime"
  ];
}
```

## Plasma desktop

### Session and workspace

[System session](../modules/plasma.nix) · [Home Manager integration](../home/modules/plasma/default.nix) · [Appearance](../home/modules/plasma/plasma-look.nix)

| Scope | Options | Default behavior |
| --- | --- | --- |
| NixOS | `services.desktopManager.plasma6.enable`, `enableQt5Integration` | Both default to `true`. `hardware.graphics.enable` follows Plasma 6. `services.xserver.enable` defaults to `false`. |
| NixOS | `services.displayManager.sddm.enable`, `theme`, `wayland.enable`, `wayland.compositor` | With Plasma enabled, SDDM uses Breeze, Wayland and KWin. The default session is `"plasma"`. |
| NixOS | `services.displayManager.autoLogin.enable`, `autoLogin.user`, `sddm.autoLogin.relogin` | Automatic login is enabled for `"hkk"` at boot. Automatic login after logout is disabled. |
| Home Manager | `programs.plasma.enable` | Follows the system Plasma 6 switch. |
| Home Manager | `programs.plasma.overrideConfig`, `programs.plasma.immutableByDefault` | Both default to `true`. Managed preferences can overwrite local edits and prevent changes in the graphical interface. |
| Home Manager | `programs.plasma.workspace` | `theme` and `iconTheme` use `"breeze-dark"`. `colorScheme` uses `"BreezeDark"`. `cursor.theme` is `"Breeze_Snow"` and `cursor.size` is 24. |
| Home Manager | `programs.plasma.kwin.borderlessMaximizedWindows`, `programs.plasma.fonts` | Maximized windows are borderless. The default font is Noto Sans 10, with size 8 for small text and JetBrainsMono Nerd Font Mono 10 for fixed-width text. |

**Example — require interactive login and enable idle locking**

```nix
{
  services.displayManager.autoLogin.enable = false;
  home-manager.users.hkk.programs.plasma.kscreenlocker.autoLock = true;
}
```

The [screen locker](../home/modules/plasma/kscreenlocker.nix) sets `autoLock = false`, `lockOnResume = true` and `passwordRequired = true` by default. The PAM integration for loading KWallet credentials during autologin requires Plasma, SDDM and automatic login.

### Displays and input devices

[Display service](../home/modules/plasma/display.nix) · [Pointer defaults](../home/modules/plasma/mouse.nix) · [Laptop input](../home/modules/plasma/touchpad.nix)

All fields in this section are relative to Home Manager’s `programs.plasma`.

| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `display.enable` | Boolean | `true` | Applies declared outputs after the Wayland compositor starts. |
| `display.outputs` | Attribute set of string maps | `{}` | Maps each connector to KScreen setting names and string values. An empty map generates no display service. |
| `input.mouse.enable` | Boolean | `true` | Sets the shared Libinput pointer defaults in `kcminputrc`. |
| `input.mice` | List of device records | Device-dependent | Supplies device-specific pointer settings, including generated TrackPoint records. |
| `input.laptop.enable` | Boolean | `false` | Generates input records for the selected laptop devices. |
| `input.laptop.touchpad`, `input.laptop.trackpoint` | Device record or `null` | `null` | Each record requires the strings `name`, `vendorId` and `productId`. Either device can be omitted. |

`kscreen-doctor -o` lists connector names and supported modes when the tool is available. The module emits one `output.<connector>.<key>.<value>` argument per setting. The Nix type checks strings. KScreen interprets mode, position, priority, scale, rotation, color profile, HDR and variable refresh rate values at runtime.

**Example — Home Manager display settings**

```nix
{
  programs.plasma.display.outputs."DP-1" = {
    mode = "2560x1440@60";
    position = "0,0";
    scale = "1.0";
    rotation = "none";
    priority = "1";
  };
}
```

`systemctl --user status hkk-display.service` reports the last application attempt. Disabling `display.enable` stops generation of the service. Existing compositor state can persist.

The generated touchpad record enables natural scrolling, tap-to-click, two-finger scrolling and disabling while typing. The TrackPoint record disables natural scrolling. Both use the `"none"` acceleration profile. The generic pointer settings are independent of these records.

**Example — Home Manager touchpad identification**

```nix
{
  programs.plasma.input.laptop = {
    enable = true;
    touchpad = {
      name = "Example Touchpad";
      vendorId = "1234";
      productId = "5678";
    };
  };
}
```

The example identifiers are placeholders. Device-specific settings require the exact names and identifiers exposed by the input device.

### PowerDevil profiles

[PowerDevil module](../home/modules/plasma/powerdevil.nix) · [System charging policy](#battery-charging-and-power-management)

Home Manager’s `programs.plasma.powerdevil.enable` defaults to `false`. Enabling it adds three profiles and sets `general.pausePlayersOnSuspend = true`. The field `programs.plasma.powerdevil.fullCharge.enable` defaults to `true` and creates `hkk/charge-full` under the XDG configuration directory. The corresponding system integration must also be present for temporary full charging.

| Field under `programs.plasma.powerdevil.<profile>` | `AC` | `battery` | `lowBattery` |
| --- | --- | --- | --- |
| `powerProfile` | `"performance"` | `"balanced"` | `"powerSaving"` |
| `dimDisplay.enable` | `false` | `true` | `true` |
| `dimDisplay.idleTimeout` | Unset | 900 s | 300 s |
| `turnOffDisplay.idleTimeout` | `"never"` | 3600 s | 600 s |
| `autoSuspend.idleTimeout` | 10800 s | 5400 s | 900 s |
| `inhibitLidActionWhenExternalMonitorConnected` | `true` | `true` | `false` |
| `displayBrightness`, `keyboardBrightness` | Unset | Unset | 25%, 0% |

Shared values select `"showLogoutScreen"` for `powerButtonAction` and `"sleep"` for both `whenLaptopLidClosed` and `autoSuspend.action`. Battery warning levels follow UPower. `batteryLevels.criticalAction = "nothing"` leaves the critical action to UPower.

**Example — Home Manager battery suspend after 30 minutes**

```nix
{
  programs.plasma.powerdevil = {
    enable = true;
    fullCharge.enable = false;
    battery.autoSuspend.idleTimeout = 30 * 60;
  };
}
```

### Panel layout

The [panel module](../home/modules/plasma/plasma-panels.nix) supplies `programs.plasma.panels` as a default list. A regular list definition replaces both panels. Each panel’s `widgets` list controls placement and order. The reusable records under `hkk.plasma.widgets` have a string `name` containing the plasmoid ID and a `config` attribute set. A widget is included by referencing its record in a panel.

| Default panel | Geometry and behavior | Widgets in display order |
| --- | --- | --- |
| Top | All screens, centered, full width, height 32, fixed, adaptive opacity | Kickoff, separator, Quicklaunch, spacer, window title, spacer, system tray, separator, window buttons, top colorizer |
| Bottom | All screens, centered, fitted width, height 48, floating, dodges windows | Milou, Icons-only Task Manager, digital clock |

The module installs Application Title Bar, Panel Colorizer and Advanced Separator with Plasma. The `panelcolorizer.bottom` record is available for custom layouts. The default bottom panel does not reference it.

**Example — Home Manager single-panel layout**

```nix
{ config, ... }:
let
  widgets = config.hkk.plasma.widgets;
in
{
  programs.plasma.panels = [
    {
      location = "bottom";
      height = 40;
      screen = "all";
      widgets = [
        widgets.kickoff
        widgets.icontasks
        "org.kde.plasma.panelspacer"
        widgets.systemtray
        widgets.digitalclock
      ];
    }
  ];
}
```

### Widget settings

[Launchers](#application-launchers) · [Task manager and tray](#task-manager-and-system-tray) · [Clock](#digital-clock) · [Window controls](#window-title-and-buttons) · [Appearance](#separators-and-colorization)

The following paths are relative to `hkk.plasma.widgets` in Home Manager. The widget modules define the accepted field types. A field override preserves the surrounding record and panel order.

**Example — Home Manager clock and task filtering**

```nix
{
  hkk.plasma.widgets = {
    digitalclock.config.Appearance = {
      showDate = true;
      dateFormat = "custom";
      customDateFormat = "yyyy-MM-dd";
    };
    icontasks.config.General.showOnlyCurrentDesktop = false;
  };
}
```

#### Application launchers

[`kickoff.config`](../home/modules/plasma/widgets/kickoff.nix) contains `popupWidth = 650` and `popupHeight = 500`, both positive integers. The other Kickoff fields belong to `kickoff.config.General`.

| Fields | Values and defaults |
| --- | --- |
| `icon`, `menuLabel` | Strings. The icon is `"nix-snowflake-white"` and the label is empty. |
| `alphaSort`, `compactMode`, `paneSwap` | `true`, `true` and `false`. |
| `favoritesDisplay`, `applicationsDisplay` | Each accepts 0 or 1 and defaults to 1. |
| `primaryActions`, `systemFavorites` | Action selector 0–3, default 3. The favorites string contains lock, logout, session save, user switch, suspend, hibernate, reboot and shutdown actions. |
| `showActionButtonCaptions`, `pin`, `switchCategoryOnHover` | All default to `false`. |

[`quicklaunch.config.General`](../home/modules/plasma/widgets/quicklaunch.nix) accepts `launcherUrls`, an ordered list of desktop file URLs, and `maxSectionCount`, a positive integer defaulting to 1. The shared list contains Brave, Dolphin, Konsole, Spotify and Steam. Each URL must resolve in the profile that provides the desktop file.

**Example — Home Manager launcher list**

```nix
{
  hkk.plasma.widgets.quicklaunch.config.General.launcherUrls = [
    "file:///run/current-system/sw/share/applications/org.kde.dolphin.desktop"
    "file:///run/current-system/sw/share/applications/org.kde.konsole.desktop"
  ];
}
```

#### Task manager and system tray

[`icontasks.config.General`](../home/modules/plasma/widgets/icontasks.nix) controls window filtering, grouping and interaction.

| Fields | Values and defaults |
| --- | --- |
| `launchers`, `fill` | Empty list of strings and `false`. Pinned tasks are independent of Quicklaunch. |
| `showToolTips`, `highlightWindows`, `indicateAudioStreams` | All default to `true`. |
| `iconSpacing`, `maxStripes`, `forceStripes` | Spacing accepts 0, 1 or 3 and defaults to 1. The stripe count is positive and defaults to 1. Forced stripes are disabled. |
| `groupingStrategy`, `groupedTaskVisualization`, `sortingStrategy` | Integer ranges 0–1, 0–3 and 0–5, with defaults 0, 0 and 1. |
| `minimizeActiveTaskOnClick`, `middleClickAction` | `true` and 2. Middle-click accepts 0–5. |
| `wheelEnabled`, `wheelSkipMinimized` | Wheel mode 0–3, default 0. Skipping minimized tasks defaults to `true`. |
| `showOnlyCurrentScreen`, `showOnlyCurrentDesktop`, `showOnlyCurrentActivity` | All default to `true`. |
| `showOnlyMinimized`, `unhideOnAttention`, `reverseMode` | `false`, `true` and `false`. |

[`systemtray.config.General`](../home/modules/plasma/widgets/systemtray.nix) uses lists of identifiers for `extraItems`, `disabledStatusNotifiers`, `hiddenItems`, `shownItems`, `knownItems` and `iconOrder`. The defaults add `org.hkk.ipsec` when Plasma and strongSwan are active and hide `org.kde.merkuro.contact.applet`. The remaining lists are empty.

`showAllItems`, `manualIconOrder`, `scaleIconsToFit` and `pin` default to `false`. `reverseIconOrder` defaults to `true`. `iconSize` accepts 0 or 1 and defaults to 1. `iconSpacing` is a positive integer with default 2.

#### Digital clock

[`digitalclock.config.Appearance`](../home/modules/plasma/widgets/digitalclock.nix) controls the time display, calendar and typography.

| Fields | Values and defaults |
| --- | --- |
| `showDate`, `dateFormat`, `customDateFormat` | Date enabled. Formats are `"shortDate"`, `"longDate"`, `"isoDate"` and `"custom"`. The default is `"custom"` with `"dd.MM.yyyy"`. |
| `showSeconds`, `displayTimezoneFormat`, `dateDisplayFormat` | Integer selectors 0–2 with defaults 0, 0 and 2. |
| `timeFormat`, `use24hFormat` | String `"default"` and positive integer 2. |
| `selectedTimeZones`, `lastSelectedTimezone` | String list `[ "Local" ]` and string `"Local"`. |
| `showLocalTimezone`, `wheelChangesTimezone`, `pin` | All default to `false`. |
| `firstDayOfWeek`, `showWeekNumbers`, `enabledCalendarPlugins` | Integer −1 through 6, default 1. Week numbers are enabled. The calendar plugin list is empty. |
| `autoFontAndSize`, `fontFamily`, `fontStyleName` | Automatic sizing is enabled. Both string fields are empty. |
| `fontSize`, `fontWeight`, `boldText`, `italicText` | Positive integers 10 and 50. Both style flags are disabled. |

#### Window title and buttons

[`windowTitle`](../home/modules/plasma/widgets/window-title.nix) and [`windowButtons`](../home/modules/plasma/widgets/window-buttons.nix) use the Application Title Bar plasmoid. Both expose `config.Appearance` and `config.Behavior`.

| Group | Common fields and defaults |
| --- | --- |
| `Appearance` | `widgetElements` selects the title or the minimize, maximize and close buttons. `widgetHorizontalAlignment` is 4 for the title and 2 for buttons. `widgetVerticalAlignment` is 128. `widgetFillWidth` and `overrideElementsMaximized` are disabled. |
| `Behavior` | `widgetActiveTaskSource = "ActiveTask"`. Filtering by `widgetActiveTaskFilterByActivity`, `widgetActiveTaskFilterByScreen` and `widgetActiveTaskFilterByVirtualDesktop` is enabled. `widgetActiveTaskFilterNotMaximized` and `widgetMouseAreaWheelEnabled` are disabled. `widgetMouseAreaClickEnabled` is enabled for the title only. |

The title appearance uses `windowTitleSource = "AppName"`, `windowTitleFontSizeMode = "FixedSize"`, `windowTitleFontSize = 11`, `windowTitleFontBold = false` and `windowTitleMaximumWidth = 640`. Both `windowTitleHorizontalAlignment` and `windowTitleVerticalAlignment` are `"Center"`. `windowTitleHideEmpty` is enabled and `windowTitleUndefined` is empty.

The title behavior sets `widgetMouseAreaLeftDragAction = "Window Move"` and `widgetMouseAreaLeftDoubleClickAction = "Window Maximize"`. The strings `widgetMouseAreaLeftClickAction`, `widgetMouseAreaLeftLongPressAction` and `widgetMouseAreaMiddleClickAction` are empty.

Button appearance uses `widgetButtonsIconsTheme = "Breeze"`, `widgetButtonsAspectRatio = 100`, `widgetButtonsAnimation = 100`, `widgetButtonsMargins = 5`, `widgetMargins = 1` and `widgetSpacing = 2`. `widgetElementsDisabledMode` is `"Deactivated"` and `widgetToolTipMode` is `"Always"`. The behavior field `disableButtonsForNotHoveredWidget` defaults to `false`.

#### Separators and colorization

[`separator.config.General`](../home/modules/plasma/widgets/separator.nix) uses a relative `height` of 70 in the range 1–100. `fixedHeightEnabled` defaults to `false` and `fixedHeight` defaults to 22. The positive `width` defaults to 1. The nonnegative `leftMargin` and `rightMargin` default to 6 and `radius` to 0. `initialized` and `syncDetach` are enabled, `syncId` is 0 and `lineColor` is a JSON string using the window text color at 0.4 opacity.

[`panelcolorizer.<position>.config.General`](../home/modules/plasma/widgets/panelcolorizer.nix) accepts `top` or `bottom` as the position. `isEnabled`, `hideWidget`, `enableDBusService` and `blacklistSpacers` default to `true`. `enableDebug`, `animatePropertyChanges`, `islandsEnabled` and `islandSeparatorPairing` default to `false`. `animationDuration` is a nonnegative integer with default 250. `presetAutoloading` and `globalSettings` are JSON strings. The top preset styles the panel background. The bottom preset styles individual widgets.

### Dolphin and XDG directories

[XDG directories](../home/modules/xdg.nix) · [Places defaults](../home/modules/dolphin/default.nix) · [Bookmark service](../home/modules/dolphin/places.nix) · [Trash policy](../home/modules/dolphin/trash.nix)

`xdg.userDirs.enable` and `xdg.userDirs.createDirectories` default to `true`. Directory paths and bookmark visibility are independent. `hkk.dolphin.places.<place>.enable` is a Boolean. The following table lists the shared Home Manager settings.

| Place | Directory setting | Default visibility |
| --- | --- | --- |
| `home`, `trash` | Home directory and `trash:/` | Shown |
| `documents`, `projects`, `pictures` | Corresponding `xdg.userDirs` fields under the home directory | Shown |
| `downloads` | `xdg.userDirs.download`, singular | Shown |
| `desktop` | `xdg.userDirs.desktop`, default `~/.local/share/desktop` | Hidden |
| `music`, `videos` | `xdg.userDirs.music` and `xdg.userDirs.videos`, initially `null` | Hidden |

The `dolphin-places` user service updates `user-places.xbel` using the [XSL transformation](../home/modules/dolphin/places.xsl). Enabling a place backed by a null directory requires a path.

**Example — Home Manager music shortcut and trash limits**

```nix
{ config, ... }:
{
  xdg.userDirs.music = "${config.home.homeDirectory}/Music";
  hkk.dolphin = {
    places.music.enable = true;
    trash = {
      retentionDays = 14;
      maxSizePercent = 1;
    };
  };
}
```

`hkk.dolphin.trash.enable` defaults to `true`. `retentionDays` is a positive integer with default 30. `maxSizePercent` accepts 1–100 and defaults to 2. The module sets KDE time and size limits and installs a persistent daily `hkk-trash-cleanup.timer`. The timer removes expired items from the user’s XDG trash directory.

### Desktop applications and services

| Module | Home Manager configuration |
| --- | --- |
| [Baloo](../home/modules/plasma/baloo.nix) | `programs.plasma.configFile."baloofilerc"."Basic Settings"."Indexing-Enabled"` defaults to `true`. Basic indexing is enabled and hidden directories are excluded. |
| [KWallet](../home/modules/plasma/kwallet.nix) | `programs.plasma.configFile."kwalletrc".Wallet` enables a single `kdewallet` and keeps it open. KSecretD and the Secret Service API are enabled. Brave also selects KWallet through its command-line arguments. |
| [Notifications](../home/modules/plasma/notifications.nix) | `programs.plasma.configFile."plasmanotifyrc"` disables popups, history, badges and do-not-disturb popups for Spectacle and Vesktop. |
| [Spectacle](../home/modules/plasma/spectacle.nix) | `programs.plasma.spectacle.shortcuts.launch` uses `Meta+Shift+Print`. `captureRectangularRegion` uses `Print` and `Meta+Shift+S`. Automatic saving targets `Screenshots` under the XDG pictures directory. |
| [Konsole](../home/modules/konsole.nix) | `programs.konsole.enable` defaults to `true` and `defaultProfile` to `"hkk"`. `profiles.hkk` uses Breeze and JetBrainsMono Nerd Font Mono 11. `extraConfig` controls the window, tab bar, search and split views. The [system wrapper](../modules/programs/konsole.nix) adds `--hide-toolbars` when Plasma 6 is enabled. |

## Shell and development

### Interactive shells

The [Home Manager shell module](../home/modules/shell/default.nix) enables Bash, Zsh and Nushell, and adds `fd`, `bat`, `ripgrep` and `rgi` to the user profile. `rgi [QUERY]` runs interactive ripgrep searches through fzf with a numbered bat preview. The [system account shell](#local-accounts-and-secrets) is selected independently.

`programs.zsh.enableCompletion`, `programs.zsh.autosuggestion.enable` and `programs.zsh.syntaxHighlighting.enable` default to `true`. The module binds Ctrl+Left and Ctrl+Right to word navigation. [Bash and Zsh aliases](../home/modules/shell/aliases.nix) define `ls`, `ll`, `la`, `lt` and `lla` through eza.

The tool prefix is `programs.<tool>`. Each tool below defaults to `enable = true`. The fields `enableBashIntegration`, `enableZshIntegration` and `enableNushellIntegration` control individual shell hooks where supplied.

| Tool | Enabled integrations in the shared module | Configuration |
| --- | --- | --- |
| [Starship](../home/modules/shell/starship.nix) | Bash, Zsh, Nushell | `presets = [ "gruvbox-rainbow" ]`. |
| [Atuin](../home/modules/shell/atuin.nix) | Bash, Zsh, Nushell | `flags` includes `--disable-up-arrow`. Ctrl+R selects history search. `settings.auto_sync` and `settings.update_check` are disabled. |
| [zoxide](../home/modules/shell/zoxide.nix) | Bash, Zsh, Nushell | `options = [ "--cmd" "cd" ]` integrates directory selection with `cd`. |
| [fzf](../home/modules/shell/fzf.nix) | Bash, Zsh, Nushell | `defaultCommand` and `fileWidget.command` use fd with hidden files and exclude `.git`. `changeDirWidget` previews directories with eza. File previews use bat. |
| [eza](../home/modules/shell/eza.nix) | Bash, Zsh | Git status and directory-first ordering are enabled. Nushell integration is disabled. The separate aliases still invoke eza if its module is disabled. |
| [direnv](../home/modules/shell/direnv/default.nix) | Zsh and Git explicitly enabled | `nix-direnv.enable = true`. `config.global.hide_env_diff` and `log_filter` control terminal output. |

**Example — Home Manager shell integration overrides**

```nix
{
  programs.atuin.enable = false;
  programs.starship.enableNushellIntegration = false;
  programs.fzf.defaultCommand = "fd --type f";
}
```

### Git

[User configuration](../home/modules/git.nix) · [Identity provisioning](../modules/programs/git.nix)

`programs.git.enable` and `programs.git.lfs.enable` default to `true`. The module includes `/run/secrets/git-identity` and sets `programs.git.settings.user.useConfigOnly = true`. The identity comes from the shared SOPS source. The secret file is owned by the configured user with mode `0400`.

| Field under `programs.git.settings` | Default |
| --- | --- |
| `init.defaultBranch`, `core.editor` | `"master"`, `"vim"` |
| `pull.ff`, `push.autoSetupRemote` | `"only"`, `true` |
| `fetch.prune`, `rerere.enabled` | `true`, `true` |
| `merge.conflictStyle`, `diff.algorithm` | `"zdiff3"`, `"histogram"` |
| `color.ui` | `"auto"` |

### Editor profiles

[Flake development shells](../flake.nix) · [Profile builder](../home/programs/vscodium/launcher.nix) · [Launcher](../home/programs/vscodium/codium.sh)

`devShells.x86_64-linux.default` supplies a `codium` command with the [NixOS profile](../home/programs/vscodium/profiles/nixos.nix). The Pico shells select the [embedded development profile](../home/programs/vscodium/profiles/rpi-pico.nix). The launcher merges each profile with the [common profile](../home/programs/vscodium/profiles/common.nix).

| Profile attribute | Type | Meaning |
| --- | --- | --- |
| `name` | String | Determines the directory under `$XDG_DATA_HOME/hkk/vscodium`, defaulting to `~/.local/share/hkk/vscodium`. |
| `userSettings` | Attribute set | Recursively overrides common settings. |
| `extensions` | List of packages | Appends extensions to the common YAML and OpenAI extension set. |
| `tasks` | Optional list | Generates a version 2.0.0 task file. An existing user task file is preserved. |

The launcher synchronizes settings when the declaration changes. It removes keys managed by the previous declaration, applies the new values and retains unrelated keys. An existing settings file is backed up as `settings.bak` during synchronization. An unexpected file or link at the managed `User/settings.json` path stops startup.

```sh
nix develop .#default
codium .
```

### direnv integration

The [direnv library](../home/modules/shell/direnv/stdlib.sh) handles `use flake /etc/nixos#<shell>` specially. It watches the editor and development directories and clears previous launcher trust variables. Other flake paths use the normal direnv handler.

| `.envrc` entry | Effect |
| --- | --- |
| `use flake /etc/nixos#pico` | Loads the Pico shell with normal editor workspace trust handling. |
| `use flake /etc/nixos#default trusted` | Loads the default shell and exports `HKK_CODIUM_ROOT` and `HKK_CODIUM_TRUST=1`. This is the [repository entry](../.envrc). |

The trusted launch path requires one directory argument matching the approved root, an existing `.envrc` and a successful direnv trust check. The launcher then opens a new window with workspace trust disabled for that invocation and a separate data directory keyed by the project path. Other invocations follow the normal launcher path.

### Raspberry Pi Pico SDK

The [Pico development module](../development/rpi-pico/default.nix) exports six shells for `x86_64-linux`. Each shell supplies the SDK with submodules, a cross-compiler, CMake, Ninja, clang tools, Python, picotool, pioasm, OpenOCD, picocom, PulseView and sigrok tools.

| Shell | `PICO_BOARD` | `PICO_PLATFORM` | `PICO_GCC_TRIPLE` |
| --- | --- | --- | --- |
| `pico` | `pico` | `rp2040` | `arm-none-eabi` |
| `pico-w` | `pico_w` | `rp2040` | `arm-none-eabi` |
| `pico2` | `pico2` | `rp2350-arm-s` | `arm-none-eabi` |
| `pico2-w` | `pico2_w` | `rp2350-arm-s` | `arm-none-eabi` |
| `pico2-riscv` | `pico2` | `rp2350-riscv` | `riscv32-none-elf` |
| `pico2-w-riscv` | `pico2_w` | `rp2350-riscv` | `riscv32-none-elf` |

**Example — inspect the selected toolchain without opening an interactive shell**

```sh
nix develop .#pico2-riscv --command printenv PICO_BOARD PICO_PLATFORM PICO_GCC_TRIPLE
```

| Variable | Value or function |
| --- | --- |
| `PICO_SDK_PATH`, `PICO_SVD_FILE` | SDK directory and the selected chip’s peripheral description. |
| `PICO_TOOLCHAIN_PATH`, `PICO_GDB` | Compiler package and debugger executable. RISC-V uses the `rv32imac` architecture and `ilp32` ABI. |
| `PICO_OPENOCD_INTERFACE` | `interface/cmsis-dap.cfg`. |
| `PICO_OPENOCD_TARGET` | `target/rp2040.cfg`, `target/rp2350.cfg` or `target/rp2350-riscv.cfg` according to the platform. |
| `FREERTOS_KERNEL_PATH` | Pinned FreeRTOS kernel source available to projects. |
| `picotool_DIR`, `pioasm_DIR` | CMake package directories for the host tools. |
| `CMAKE_GENERATOR`, `CMAKE_EXPORT_COMPILE_COMMANDS` | `Ninja` and `ON`. |
| `CLANGD_FLAGS` | Permits clangd to query the selected cross-compiler drivers. |
| `PICO_UART_PORT`, `PICO_UART_BAUD` | Optional [UART launcher](../home/programs/vscodium/profiles/scripts/rpi-pico-uart.sh) overrides. Without an explicit port, exactly one Raspberry Pi Debug Probe serial interface must match. Default baud rate is 115200. |

The Pico editor profile separates builds by board, platform and build type and copies the compilation database to `build/compile_commands.json`. Debug configurations support SWD build and launch, reset to `main` and attach with halt. Tasks support SWD or USB programming and SWD reset. Programming tasks modify the connected device.

### USB access

The [Pico rules](../modules/udev/rpi-pico.nix) and [Saleae rules](../modules/udev/saleae-logic-2.nix) are optional NixOS imports. A development shell supplies user-space tools independently of these rules. The example uses paths relative to a module in `hosts/<host>/`.

```nix
{
  imports = [
    ../../modules/udev/rpi-pico.nix
    ../../modules/udev/saleae-logic-2.nix
  ];
}
```

Both modules apply `uaccess` to matching devices. The Pico module matches USB vendor `2e8a` and products `0003`, `0009`, `000a`, `000c` and `000f`. Its TTY rules cover `0009`, `000a` and `000c`. The hidraw rule covers `000c`. The Saleae module selects USB device `0925:3881`. Removing a module from the import list removes its rule contribution.

## Option index

The index groups related fields by their Nix attribute paths. A prefix denotes a group of options. The linked entries specify defaults, constraints and the scope in which each value is defined.

### NixOS options

| Option or prefix | Reference |
| --- | --- |
| `boot.kernelPackages`, `boot.loader`, `boot.plymouth`, `boot.tmp` | [Base system](#base-system) |
| `boot.lanzaboote`, `boot.lanzaboote.measuredBoot` | [Secure Boot and measured boot](#secure-boot-and-measured-boot) |
| `containers.pihole` | [Pi-hole container](#pi-hole-container) |
| `disko.devices.disk` | [Disk layout](#disk-layout) |
| `environment.systemPackages` | [Package selection](#package-selection) |
| `hardware.battery.chargeThresholds` | [Battery charging](#battery-charging-and-power-management) |
| `hardware.bluetooth`, `hardware.enableAllFirmware` | [Base system](#base-system) |
| `hkk.pam.defaults`, `hkk.pam.<service>`, `hkk.pam.sudo.timeout` | [PAM policies](#pam-policies) |
| `hkk.rescue`, `hkk.rescue.cleanup`, `hkk.rescue.notifications` | [Rescue management](#rescue-management) |
| `hkk.secureBoot.tpm.enable` | [Key migration and recovery](#key-migration-and-recovery) |
| `hkk.snapshotGenerations` | [Rebuild transactions](#rebuild-transactions) |
| `hkk.sops.tpm.enable` | [Local accounts and secrets](#local-accounts-and-secrets) |
| `hkk.storage.luks.autoUnlock` | [Automatic unlocking](#automatic-and-interactive-unlocking) |
| `hkk.storage.luks.containers.<name>` | [LUKS containers](#luks-containers) |
| `hkk.storage.luks.onDemandKeys.<store>` | [Disk key management](#disk-key-management) |
| `hkk.storage.luks.prompt.groups.<group>` | [Interactive unlocking](#automatic-and-interactive-unlocking) |
| `hkk.storage.mounts.<group>` | [Mount groups](#mount-groups) |
| `hkk.storage.udisks` | [UDisks visibility](#udisks-visibility) |
| `i18n`, `networking.timeServers` | [Base system](#base-system) |
| `networking.acme."itcrowd.net.pl".enable` | [HTTPS and ACME](#https-and-acme) |
| `networking.firewall`, `networking.networkmanager`, `networking.nftables` | [DNS and firewall](#dns-and-firewall) |
| `networking.pihole.enable`, `networking.pihole.https` | [Pi-hole container](#pi-hole-container) |
| `nix.gc`, `nix.optimise`, `nix.settings`, `nixpkgs.config.allowUnfree` | [Nix store and logs](#nix-store-and-logs) |
| `programs.chromium` | [Browser policies](#brave-and-file-associations) |
| `programs.steam.enable` | [Package selection](#package-selection) |
| `security.pam.adminPassword` | [Administrative passwords](#administrative-passwords) |
| `security.pam.services`, `security.pam.u2f`, `services.fprintd` | [PAM policies](#pam-policies) |
| `services.btrfs.autoScrub`, `services.smartd.tests` | [SMART and Btrfs maintenance](#smart-and-btrfs-maintenance) |
| `services.desktopManager.plasma6`, `services.displayManager` | [Session and workspace](#session-and-workspace) |
| `services.journald`, `systemd.coredump` | [Nix store and logs](#nix-store-and-logs) |
| `services.openssh` | [SSH](#ssh) |
| `services.pipewire`, `services.timesyncd` | [Base system](#base-system) |
| `services.resolved` | [DNS and firewall](#dns-and-firewall) |
| `services.snapper` | [Snapper policies](#snapper-policies) |
| `services.strongswan` | [IPsec](#ipsec) |
| `services.udev.packages` | [USB access](#usb-access) |
| `services.upower` | [Power management](#battery-charging-and-power-management) |
| `sops.secrets`, `users.users` | [Local accounts and secrets](#local-accounts-and-secrets) |
| `swapFile`, `zramSwap` | [Swap and zram](#swap-and-zram) |

### Home Manager options

| Option or prefix | Reference |
| --- | --- |
| `hkk.dolphin.places.<place>.enable`, `hkk.dolphin.trash` | [Dolphin and XDG directories](#dolphin-and-xdg-directories) |
| `hkk.plasma.widgets.digitalclock` | [Digital clock](#digital-clock) |
| `hkk.plasma.widgets.icontasks`, `hkk.plasma.widgets.systemtray` | [Task manager and system tray](#task-manager-and-system-tray) |
| `hkk.plasma.widgets.kickoff`, `hkk.plasma.widgets.quicklaunch` | [Application launchers](#application-launchers) |
| `hkk.plasma.widgets.panelcolorizer`, `hkk.plasma.widgets.separator` | [Separators and colorization](#separators-and-colorization) |
| `hkk.plasma.widgets.windowButtons`, `hkk.plasma.widgets.windowTitle` | [Window title and buttons](#window-title-and-buttons) |
| `home.excludePackages`, `home.packages` | [Package selection](#package-selection) |
| `programs.atuin`, `programs.bash`, `programs.eza`, `programs.fzf` | [Interactive shells](#interactive-shells) |
| `programs.brave` | [Brave and file associations](#brave-and-file-associations) |
| `programs.direnv` | [direnv integration](#direnv-integration) |
| `programs.fastfetch`, `programs.vscodium` | [VSCodium and Fastfetch](#vscodium-and-fastfetch) |
| `programs.git` | [Git](#git) |
| `programs.konsole` | [Desktop applications and services](#desktop-applications-and-services) |
| `programs.nushell`, `programs.starship`, `programs.zoxide`, `programs.zsh` | [Interactive shells](#interactive-shells) |
| `programs.obsidian` | [Obsidian](#obsidian) |
| `programs.plasma.configFile`, `programs.plasma.spectacle` | [Desktop applications and services](#desktop-applications-and-services) |
| `programs.plasma.display`, `programs.plasma.input.laptop`, `programs.plasma.input.mouse` | [Displays and input devices](#displays-and-input-devices) |
| `programs.plasma.enable`, `programs.plasma.kscreenlocker`, `programs.plasma.workspace` | [Session and workspace](#session-and-workspace) |
| `programs.plasma.panels` | [Panel layout](#panel-layout) |
| `programs.plasma.powerdevil` | [PowerDevil profiles](#powerdevil-profiles) |
| `programs.vesktop` | [Vesktop](#vesktop) |
| `xdg.mimeApps` | [File associations](#brave-and-file-associations) |
| `xdg.userDirs` | [Dolphin and XDG directories](#dolphin-and-xdg-directories) |
