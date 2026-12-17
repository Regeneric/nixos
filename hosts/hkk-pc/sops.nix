{
  sops.defaultSopsFile = ../../secrets/hkk-pc.yaml;
  hkk.sops.tpm.enable  = false;    # SOPS with TPM is opt-in
}
