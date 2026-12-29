{ lib, ... }:

{ 
  hkk.secureBoot.tpm.enable           = true;
  boot.lanzaboote.measuredBoot.strict = true;

  # This firmware measures the separator and both EFI images into PCR 4
  # without a separate EFI action event (350-action-efi-application).
  boot.lanzaboote.measuredBoot.upstreamStaticMeasurements = lib.mkForce [
    "500-separator.pcrlock.d/300-0x00000000.pcrlock"
    "400-secureboot-separator.pcrlock.d/300-0x00000000.pcrlock"
  ];
}
