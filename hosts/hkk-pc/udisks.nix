{
  hkk.storage.udisks = {
    useMapperNames = true;

    # Show cryptroot and a single entry for the two-device storage filesystem.
    hide = {
      luksPartitions = "all";
      containers     = "all";

      mappers = {
        intel = [ "work" "rescue" ];
        adata = [ "storage1" ];
      };
    };
  };

  # Thunar (GVFS) specific
  fileSystems = {
    "/".options        = [ "x-gvfs-show" "x-gvfs-name=System  (/)" ];
    "/storage".options = [ "x-gvfs-show" "x-gvfs-name=Storage (/storage)" ];
  };
}