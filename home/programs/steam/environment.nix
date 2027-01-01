{ lib, ... }:

{
  environment = {
    MESA_SHADER_CACHE_MAX_SIZE = lib.mkDefault "8G";
    DXVK_LOG_LEVEL             = lib.mkDefault "warn";
  };
}