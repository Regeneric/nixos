{
  sops.defaultSopsFile = ../../secrets/hkk-vm.yaml;
  hkk.sops.tpm.enable  = true;    # SOPS with TPM is opt-in
}
