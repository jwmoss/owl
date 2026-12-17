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
  services =
    assert defaults.systemd.services.halogen.wantedBy == [ "multi-user.target" ];
    assert !(defaults.systemd.services ? maya);
    assert !(defaults.systemd.services ? gufo);
    assert builtins.isString all.system.build.toplevel.drvPath;
    assert builtins.length names == 14;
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
