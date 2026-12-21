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
    npuModels = "test,other"; # the old string form
  };
  custom = machine {
    modelsDir = "/srv/owl models";
    npuModels = [ "test" ];
    ttmPagesLimit = 1000;
    minFreeMemoryGiB = 50;
    backup.target = "/mnt/store/owl";
  };
  units = all.systemd.services;
  names = [ "maya" ] ++ map (s: pkgs.lib.removeSuffix ".service" s) units.maya.conflicts;
  # Every enabled engine contributes one unit per catalog model.
  unitCount = builtins.foldl' (
    n:
    engine:
    n + builtins.length (builtins.attrNames (import ./catalog.nix).${engine}.models)
  ) 0 [ "halogen" "maya" "gufo" ];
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
    assert builtins.length names == unitCount;
    assert pkgs.lib.hasInfix "aria2c" units.halogen-abliterated.preStart;
    assert builtins.all (n: builtins.length units.${n}.conflicts == unitCount - 1) names;
    assert builtins.all (n: units.${n}.wantedBy == [ ]) (builtins.filter (n: n != "maya") names);
    assert units.maya.wantedBy == [ "multi-user.target" ];
    assert pkgs.lib.hasInfix "DeepSeek-V4.1-Flash-1214-UD-IQ2_XXS" units.gufo-deepseek41.script;
    assert pkgs.lib.hasInfix "1214-DSpark-draft" units.gufo-deepseek41.script;
    assert pkgs.lib.hasInfix "--stream-experts" units.gufo-deepseek41.script;
    assert builtins.elem "maya.service" units.gufo.conflicts;
    assert builtins.elem "gufo.service" units.maya.after;
    assert builtins.elem "halogen-fabric-clock.service" units.halogen.requires;
    assert builtins.elem 8082 all.networking.firewall.allowedTCPPorts;
    assert builtins.all (n: pkgs.lib.hasInfix "ExecStart=" (render n)) names;
    assert defaults.systemd.services.halogen.unitConfig.RequiresMountsFor == [ "/home/owl/models" ];
    assert !(defaults.systemd.services ? owl-backup);
    assert !(custom.systemd.services.owl-backup.serviceConfig ? User);
    assert pkgs.lib.hasInfix "setpriv --reuid=owl --regid=users" custom.systemd.services.owl-backup.script;
    assert
      custom.systemd.services.owl-backup.unitConfig.RequiresMountsFor == [
        "/srv/owl models"
        "/mnt/store/owl"
      ];
    assert pkgs.lib.hasInfix "'/srv/owl models'/$engine" custom.systemd.services.owl-backup.script;
    assert custom.systemd.timers.owl-backup.timerConfig.OnCalendar == [ "weekly" ];
    assert defaults.boot.kernelModules == [ ];
    assert builtins.elem "ttm.pages_limit=29637703" defaults.boot.kernelParams;
    assert pkgs.lib.hasInfix "104857600" defaults.systemd.services.halogen.preStart;
    assert all.services.owl.npuModels == [ "test" "other" ];
    assert pkgs.lib.hasInfix "--env=HALOGEN_NPU_MODELS=test,other" units.halogen.script;
    assert builtins.elem "amdxdna" all.boot.kernelModules;
    assert custom.systemd.services.halogen.unitConfig.RequiresMountsFor == [ "/srv/owl models" ];
    assert pkgs.lib.hasInfix "'/srv/owl models'/halogen:/models" custom.systemd.services.halogen.script;
    assert builtins.elem "ttm.pages_limit=1000" custom.boot.kernelParams;
    assert pkgs.lib.hasInfix "52428800" custom.systemd.services.halogen.preStart;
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
