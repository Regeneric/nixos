{
  sops.defaultSopsFile = ../../secrets/hkk-pi.yaml;
  hkk.sops.tpm.enable  = false;    # There's no TPM on RPi 5
}