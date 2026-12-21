# Run on x86_64 with pkgs from the pinned nixpkgs input. No external network
# or host disks are used. Only the plan and the remote repository are fixtures.
{ pkgs }:

let
  fixture = pkgs.runCommand "installer-fixture" {
    nativeBuildInputs = [ pkgs.git pkgs.age pkgs.sops ];
  } ''
    export HOME=$TMPDIR
    mkdir -p "$out/source/packages/hkk-install"
    cd "$out/source"
    age-keygen -o "$out/key"
    recipient=$(age-keygen -y "$out/key")
    echo "dummy: value" > "$TMPDIR/dummy.yaml"
    sops encrypt --age "$recipient" "$TMPDIR/dummy.yaml" > test.yaml
    printf 'keys:\n  - &hkk-vm %s\n' "$recipient" > .sops.yaml
    echo '{}' > flake.nix
    echo '{}' > flake.lock
    touch packages/hkk-install/install.sh
    cat > packages/hkk-install/plan.nix <<'PLAN'
    {
      hkk-vm = builtins.derivation {
        name = "test-plan";
        system = "x86_64-linux";
        builder = "/bin/sh";
        args = [ "-c" ${builtins.toJSON ("echo '" + builtins.toJSON {
          host = "hkk-vm";
          system = "x86_64-linux";
          disks = [ "/dev/vdb" ];
          encrypted = [ { name = "cryptroot"; uuid = "test"; } ];
          secrets = [ "/tmp/source/test.yaml" ];
          root = "/dev/mapper/cryptroot";
          bootPath = "/boot";
          bootDevice = "/dev/vdb1";
          agePath = "/nix/var/secrets/age.key";
          disko = "/run/current-system/sw/bin/false";
          pki = "/nix/var/secrets/secureboot";
          sbctlConfig = "/tmp/source/test.yaml";
        } + "' > $out")} ];
      };
    }
    PLAN
    cp -R "$out/source" "$out/origin"
    cd "$out/origin"
    git init -q -b master
    git add .
    git -c user.name=Test -c user.email=test@example.invalid commit -qm fixture
    git rev-parse HEAD > "$out/revision"
  '';
  installer = import ../. {
    self = {
      inputs.nixpkgs.legacyPackages.x86_64-linux = pkgs;
      outPath = "${fixture}/source";
      rev = pkgs.lib.removeSuffix "\n" (builtins.readFile "${fixture}/revision");
    };
  };
in
pkgs.testers.runNixOSTest {
  name = "hkk-install-preflight";
  nodes.machine = { lib, ... }: {
    virtualisation = {
      memorySize = 1600;
      emptyDiskImages = [ 128 ];
      useEFIBoot = true;
      writableStore = true;
    };
    environment.systemPackages = [ installer pkgs.git ];
    nix.settings = {
      substituters = lib.mkForce [];
      sandbox = false;
    };
  };
  testScript = ''
    machine.wait_for_unit("multi-user.target")
    machine.succeed("bash ${./vm.sh} ${fixture}")
  '';
}
