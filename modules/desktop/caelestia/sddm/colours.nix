{ pkgs }:

let
  roles = {
    background       = "background";
    mainCard         = "surfaceContainerLow";
    subComponents    = "surfaceContainerHigh";
    text             = "onSurface";
    textDark         = "secondary";
    primary          = "primary";
    onPrimary        = "onPrimary";
    secondary        = "secondary";
    onSuccess        = "onSuccess";
    inverseOnSurface = "inverseOnSurface";
    outline          = "outline";
  };
in
pkgs.writeShellScript "sddm-colours" ''
  exec ${pkgs.jq}/bin/jq -ers --argjson roles '${builtins.toJSON roles}' '
    if length != 1 then error("Expected one scheme") else .[0].colours end
    | . as $colours | $roles | to_entries[]
    | $colours[.value] as $hex
    | if ($hex | type == "string" and test("^[0-9a-fA-F]{6}$") and length == 6)
      then "\(.key)=#\($hex)"
      else error("Invalid colour: \(.value)")
      end
  '
''