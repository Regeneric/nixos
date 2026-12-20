{
  sops.defaultSopsFile = ../../secrets/hkk-pc.yaml;
  hkk.sops.tpm.enable  = true;    # SOPS with TPM is opt-in
}
