{ lib, pkgs, ... }:

let
  codium = import ../../../home/programs/vscodium/launcher.nix {
    inherit pkgs;
    profile = ../../../home/programs/vscodium/profiles/rpi-pico/c_cpp;
  };

  sdk = pkgs.pico-sdk.override {
    withSubmodules = true;
  };

  # Optional for Pico projectss
  freertos = pkgs.fetchFromGitHub {
    owner = "raspberrypi";
    repo  = "FreeRTOS-Kernel";
    rev   = "4f7299d6ea746b27a9dd19e87af568e34bd65b15";
    hash  = "sha256-rZmoq24aNmnDr3t1qk1n88hj5mMz5vDrMsGwgVX4FXQ=";
  };

  riscvPkgs = import pkgs.path {
    localSystem = pkgs.stdenv.buildPlatform;
    crossSystem = pkgs.lib.systems.examples.riscv32-embedded // {
      gcc = {
        arch = "rv32imac";
        abi  = "ilp32";
      };
    };
  };

  riscvTools = pkgs.buildEnv {
    name        = "pico-riscv-tools";
    pathsToLink = [ "/bin" ]; 
    paths = [
      riscvPkgs.stdenv.cc
      riscvPkgs.stdenv.cc.bintools
    ];
  };

  mkPico = { board, platform }:
    let
      riscv     = platform == "rp2350-riscv";
      chip      = if platform == "rp2040" then "rp2040" else "rp2350";
      toolchain = if riscv then riscvTools else pkgs.gcc-arm-embedded;
      triple    = if riscv then "riscv32-none-elf" else "arm-none-eabi";
      driver    = "${toolchain}/bin/${triple}";
    in
    pkgs.mkShell {
      packages = with pkgs; [
        codium
        clang-tools
        cmake
        ninja
        python3
        picotool
        pioasm
        openocd-rp2040
        picocom
        toolchain
        pulseview
        sigrok-cli
        sigrok-firmware-fx2lafw
      ] ++ lib.optionals riscv [
        pkgs.gdb    # ARM uses arm-none-eabi-gdb
      ];

      picotool_DIR                  = "${pkgs.picotool}/lib/cmake/picotool";
      pioasm_DIR                    = "${pkgs.pioasm}/lib/cmake/pioasm";

      PICO_SDK_PATH                 = "${sdk}/lib/pico-sdk";
      PICO_SVD_FILE                 = "${sdk}/lib/pico-sdk/src/${chip}/hardware_regs/${lib.toUpper chip}.svd";
      PICO_BOARD                    = board;
      PICO_PLATFORM                 = platform;
      PICO_TOOLCHAIN_PATH           = "${toolchain}";
      PICO_GCC_TRIPLE               = triple;
      PICO_GDB                      = if riscv then "${pkgs.gdb}/bin/gdb" else "${toolchain}/bin/arm-none-eabi-gdb";
      PICO_OPENOCD_INTERFACE        = "interface/cmsis-dap.cfg";
      
      PICO_OPENOCD_TARGET    =
        if riscv then "target/rp2350-riscv.cfg"
        else if platform == "rp2040" then "target/rp2040.cfg"
        else "target/rp2350.cfg";

      FREERTOS_KERNEL_PATH          = "${freertos}";

      CMAKE_GENERATOR               = "Ninja";
      CMAKE_EXPORT_COMPILE_COMMANDS = "ON";
      CLANGD_FLAGS                  = "--query-driver=${driver}-gcc,${driver}-g++";
    };
in
{
  pico-c = mkPico {
    board    = "pico";
    platform = "rp2040"; 
  };

  pico-w-c = mkPico {
    board    = "pico_w";
    platform = "rp2040";
  };

  pico2-c = mkPico {
    board    = "pico2";
    platform = "rp2350-arm-s";
  };

  pico2-w-c = mkPico {
    board    = "pico2_w";
    platform = "rp2350-arm-s";
  };

  pico2-riscv-c = mkPico {
    board    = "pico2";
    platform = "rp2350-riscv";
  };

  pico2-w-riscv-c = mkPico {
    board    = "pico2_w";
    platform = "rp2350-riscv";
  };
}
