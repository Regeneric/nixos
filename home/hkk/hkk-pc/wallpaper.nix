{
  programs.plasma = {
    workspace = {
      wallpaper         = lib.mkDefault [
        "${../../../assets/wallpapers/akira1.png}"    # Display 0
        "${../../../assets/wallpapers/akira1.png}"    # Display 1
      ];
      wallpaperFillMode = lib.mkDefault "preserveAspectCrop";
    };
  };
}