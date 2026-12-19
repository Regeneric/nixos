{ hkkPcRestorePlan, ... }:

{
  environment.etc."hkk-restore/hosts/hkk-pc.json".source = hkkPcRestorePlan;
}