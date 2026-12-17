{
  pkgs,
  module,
  nixosSystem,
}:
let
  machine =
    settings:
    (nixosSystem {
      system = "x86_64-linux";
      modules = [
        module
        {
          system.stateVersion = "26.05";
          services.owl = {
            enable = true;
          }
          // settings;
          boot.isContainer = true;
        }
      ];
    }).config;
  defaults = machine { };
  all = machine {
    maya.enable = true;
    gufo.enable = true;
    defaultEngine = "maya";
    openFirewall = true;
    npuModels = "test";
  };
  units = all.systemd.services;
  names = [ "maya" ] ++ map (s: pkgs.lib.removeSuffix ".service" s) units.maya.conflicts;
  # Force evaluation of the actual units, without building GPU packages or downloading models.
  render = name: all.systemd.units."${name}.service".text;
in
{
  tools =
    pkgs.runCommand "owl-tools"
      {
        nativeBuildInputs = [
          pkgs.huggingface-cli
          pkgs.python312
        ];
      }
      ''
        export HOME=$TMPDIR HF_HUB_OFFLINE=1
        hf download --help > download.txt
        grep -q -- '--local-dir' download.txt
        hf cache verify --help > verify.txt
        grep -q -- '--local-dir' verify.txt
        python3.12 -m venv venv
        venv/bin/python -m pip --version
        touch "$out"
      '';
  services =
    assert defaults.systemd.services.halogen.wantedBy == [ "multi-user.target" ];
    assert !(defaults.systemd.services ? maya);
    assert !(defaults.systemd.services ? gufo);
    assert builtins.isString all.system.build.toplevel.drvPath;
    assert builtins.length names == 14;
    assert pkgs.lib.hasInfix "aria2c" units.halogen-abliterated.preStart;
    assert builtins.all (n: builtins.length units.${n}.conflicts == 13) names;
    assert builtins.all (n: units.${n}.wantedBy == [ ]) (builtins.filter (n: n != "maya") names);
    assert units.maya.wantedBy == [ "multi-user.target" ];
    assert builtins.elem "maya.service" units.gufo.conflicts;
    assert builtins.elem "gufo.service" units.maya.after;
    assert builtins.elem "halogen-fabric-clock.service" units.halogen.requires;
    assert builtins.elem 8082 all.networking.firewall.allowedTCPPorts;
    assert builtins.all (n: pkgs.lib.hasInfix "ExecStart=" (render n)) names;
    pkgs.runCommand "owl-services" { } (
      pkgs.lib.concatMapStrings (n: ''
        echo "Checking ${n}"
        bash -n <<'SCRIPT'
        ${builtins.unsafeDiscardStringContext units.${n}.preStart}
        SCRIPT
        bash -n <<'SCRIPT'
        ${builtins.unsafeDiscardStringContext units.${n}.script}
        SCRIPT
      '') names
      + "touch $out"
    );
}
