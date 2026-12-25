{ config, lib, pkgs, ... }:

let
  sddm = config.services.displayManager.sddm;

  # Restore the normal UI if the Acer is disconnected.
  showForm = ''
    {
        const target = "DP-1"
        const current = Screen.name
        if (!current) return true
        const screens = Application.screens
        for (let i = 0; i < screens.length; ++i) {
            if (screens[i].name === target) {
                return current === target
            }
        }
        return true
    }
  '';

  insertAfter = file: anchor: lines: ''
    substituteInPlace ${file} --replace-fail ${lib.escapeShellArg anchor} ${lib.escapeShellArg (anchor + "\n" + lines)}
  '';

  share = "${pkgs.kdePackages.plasma-desktop}/share";
  shell = "plasma/shells/org.kde.plasma.desktop";
  login = "sddm/themes/breeze/Main.qml";
  lock  = "${shell}/contents/lockscreen";

  ui = pkgs.runCommandLocal "hkk-pc-login-ui" {} ''
    mkdir -p "$out/sddm/themes" "$out/plasma/shells"
    cd "$out"
    cp -R --no-preserve=mode "${share}/sddm/themes/breeze" sddm/themes/breeze
    cp -R --no-preserve=mode "${share}/${shell}" "${shell}"

    ${insertAfter login "id: root" "enabled: ${showForm}"}
    ${insertAfter login "id: loginScreenRoot" "visible: root.enabled"}
    ${insertAfter "${lock}/LockScreen.qml" "LockScreenUi {" "enabled: ${showForm}\nvisible: enabled"}
    ${insertAfter "${lock}/LockScreenUi.qml" "onUiVisibleChanged: {" "if (!visible) return"}
  '';
in
{
  config = lib.mkIf config.services.desktopManager.plasma6.enable {
    services.displayManager.sddm.settings.Theme.ThemeDir =
      lib.mkIf (sddm.enable && sddm.theme == "breeze") "${ui}/sddm/themes";

    home-manager.users.hkk.xdg.dataFile."${shell}".source = "${ui}/${shell}";
  };
}