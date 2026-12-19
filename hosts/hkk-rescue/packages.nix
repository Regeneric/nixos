{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    # NixOS recovery
    (import ../../packages/hkk-restore { inherit pkgs; })

    btrfs-progs
    e2fsprogs
    dosfstools
    cryptsetup
    parted
    gptfdisk
    smartmontools
    nvme-cli
    ddrescue
    testdisk
    rsync
    efibootmgr
    sbsigntool
    tpm2-tools
    vim
    jq
    htop
    tree
    curl
    wget
    dnsutils
    pciutils
    usbutils
    mc
    tmux
    lsof
    ncdu
    btdu
    ripgrep
    ethtool
    memtester
    openssl
    exfatprogs
    git
    ntfs3g
    stress-ng
    age
    sops
    iw
    dmidecode
    lm_sensors
    lshw
    hdparm
  ];
}