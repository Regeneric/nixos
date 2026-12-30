{ pkgs, ... }:

let
  launch = name: mode: program: {
    inherit name mode program;
    type         = "go";
    request      = "launch";
    debugAdapter = "dlv-dap";
  };

  task = label: command: args: {
    inherit label command args;
    type           = "process";
    options.cwd    = "\${workspaceFolder}";
    problemMatcher = [ ];
  };

  go = "${pkgs.go}/bin/go";
in
{
  name = "rpi-go";

  userSettings = {
    "go.toolsManagement.autoUpdate"      = false;
    "go.toolsManagement.checkForUpdates" = "off";

    "[go]" = {
      "editor.formatOnSave" = true;
      "editor.codeActionsOnSave"."source.organizeImports" = "explicit";
    };

    "launch" = {
      version = "0.2.0";
      configurations = [
        (launch "Go - Debug current package" "debug" "\${fileDirname}")
        (launch "Go - Debug main package" "debug" "\${workspaceFolder}")
        (launch "Go - Debug package tests" "test" "\${fileDirname}")
      ];
    };
  };

  tasks = [
    ((task "Go - Build" go [ "build" "./..." ]) // {
      group = { kind = "build"; isDefault = true; };
    })
    ((task "Go - Test" go [ "test" "./..." ]) // {
      group = { kind = "test"; isDefault = true; };
    })
    (task "Go - Vet" go [ "vet" "./..." ])
    (task "Go - Run current package" go [ "run" "\${fileDirname}" ])
    (task "GPIO - Detect chips" "${pkgs.libgpiod}/bin/gpiodetect" [ ])
    (task "GPIO - List lines" "${pkgs.libgpiod}/bin/gpioinfo" [ ])
  ];

  extensions = with pkgs.nix-vscode-extensions.vscode-marketplace-release; [
    golang.go
  ];
}