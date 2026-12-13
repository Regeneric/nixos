{ config, ... }:

{
  config.swapFile = {
    enable = true;
    size   = 32 * 1024;
  };
}
