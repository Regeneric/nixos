{
  hkk.storage.udisks = {
    useMapperNames = true;

    # I only want decrypted cryptroot and cryptwork to be visible
    hide = {
      luksPartitions = "all";
      containers     = "all";

      mappers = {
        intel = [ "work" "rescue" ];
        adata = [ "storage1" ];
      };
    };
  };
}
