{
  hkk.storage.udisks = {
    useMapperNames = true;

    # I only want decrypted cryptroot to be visible
    hide = {
      luksPartitions = "all";
      containers     = "all";
    };
  };
}
