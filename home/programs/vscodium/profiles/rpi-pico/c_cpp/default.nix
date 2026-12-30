{ pkgs, ... }:

let
  uart = pkgs.writeShellApplication {
    name          = "pico-uart";
    runtimeInputs = [ pkgs.picocom ];
    text          = builtins.readFile ../../scripts/rpi-pico/uart.sh;
  };

  swd = {
    type            = "cortex-debug";
    servertype      = "openocd";
    cwd             = "\${workspaceFolder}";
    gdbPath         = "\${env:PICO_GDB}";
    toolchainPrefix = "\${env:PICO_GCC_TRIPLE}";
    objdumpPath     = "\${env:PICO_TOOLCHAIN_PATH}/bin/\${env:PICO_GCC_TRIPLE}-objdump";
    svdFile         = "\${env:PICO_SVD_FILE}";

    configFiles = [
      "\${env:PICO_OPENOCD_INTERFACE}"
      "\${env:PICO_OPENOCD_TARGET}"
    ];

    serverArgs = [
      "-c"
      "adapter speed 1000"
    ];
  };

  swdTask = {
    type           = "process";
    command        = "${pkgs.openocd-rp2040}/bin/openocd";
    problemMatcher = [ ];
  };

  swdArgs = pkgs.lib.concatMap (file: [ "-f" file ]) swd.configFiles
    ++ swd.serverArgs;

  buildElf    = "\${command:cmake.launchTargetPath}";
  existingElf = "\${command:cmake.getLaunchTargetPath}";
in
{
  name = "rpi-pico";

  userSettings = {
    "cmake.buildBeforeRun"      = true;
    "cmake.buildDirectory"      = "\${workspaceFolder}/build/\${env:PICO_BOARD}/\${env:PICO_PLATFORM}/\${buildType}";
    "cmake.copyCompileCommands" = "\${workspaceFolder}/build/compile_commands.json";

    "terminal.integrated.profiles.linux"."Pico UART" = {
      path         = "${uart}/bin/pico-uart";
      overrideName = true;
    };

    "launch" = {
      version = "0.2.0";

      configurations = [
        (swd // {
          name            = "Pico SWD - Build, flash and debug";
          request         = "launch";
          executable      = buildElf;
          runToEntryPoint = "main";
        })

        (swd // {
          name            = "Pico SWD - Reset to main";
          request         = "launch";
          executable      = existingElf;
          loadFiles       = [ ];
          runToEntryPoint = "main";
        })

        (swd // {
          name       = "Pico SWD - Attach and halt";
          request    = "attach";
          executable = existingElf;
        })
      ];
    };
  };

  tasks = [
    (swdTask // {
      label = "Pico SWD - Build, flash and run";
      options.env.PICO_ELF = buildElf;
      args = swdArgs ++ [
        "-c" "if {![file isfile $::env(PICO_ELF)]} {error {ELF file not found}}"
        "-c" "program $::env(PICO_ELF) verify reset exit"
      ];
    })

    {
      label          = "Pico USB - Build, flash and run";
      type           = "process";
      command        = "${pkgs.picotool}/bin/picotool";
      args           = [ "load" "-v" "-x" buildElf "-f" ];
      problemMatcher = [ ];
    }

    (swdTask // {
      label = "Pico SWD - Reset";
      args = swdArgs ++ [
        "-c" "init"
        "-c" "reset run"
        "-c" "shutdown"
      ];
    })
  ];

  extensions = with pkgs.nix-vscode-extensions.vscode-marketplace-release; [
    llvm-vs-code-extensions.vscode-clangd
    ms-vscode.cmake-tools
    marus25.cortex-debug
    mcu-debug.debug-tracker-vscode
    mcu-debug.memory-view
    mcu-debug.rtos-views
    mcu-debug.peripheral-viewer
    charcoal141.map-view-embedded
    wibren-wiersma.gcc-stack-usage
    chris-hock.pioasm
    badlogicgames.serial-plotter
  ];
}