{
  sops.defaultSopsFile = ../../secrets/hkk-tp.yaml;
  hkk.sops.tpm.enable  = true;    # SOPS with TPM is opt-in
}
