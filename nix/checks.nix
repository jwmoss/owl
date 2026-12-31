{
  pkgs,
  module,
  nixosSystem,
}:
let
  inherit (pkgs) lib;
  catalog = import ./catalog.nix;
  engineNames = builtins.attrNames catalog;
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
  all = machine (lib.genAttrs engineNames (_: { enable = true; }) // {
    defaultEngine = "maya";
    openFirewall = true;
    npuModels = "test,other"; # the old string form
  });
  custom = machine {
    modelsDir = "/srv/owl models";
    npuModels = [ "test" ];
    ttmPagesLimit = 1000;
    minFreeMemoryGiB = 50;
    backup.target = "/mnt/store/owl";
  };
  crucibleOnly = machine {
    halogen.enable = false;
    crucible.enable = true;
    defaultEngine = "crucible";
  };
  deepstrixOnly = machine {
    halogen.enable = false;
    deepstrix.enable = true;
    defaultEngine = "deepstrix";
    npuModels = [ "test" ]; # Halogen settings can stay while Halogen is off.
  };
  units = all.systemd.services;
  names = [ "maya" ] ++ map (s: pkgs.lib.removeSuffix ".service" s) units.maya.conflicts;
  # Every enabled engine contributes one unit per catalog model.
  unitCount = lib.foldl' (n: engine: n + builtins.length (builtins.attrNames engine.models)) 0 (
    builtins.attrValues catalog
  );
  ports = map (engine: engine.port) (builtins.attrValues catalog);
  # Force evaluation of the actual units, without building GPU packages or downloading models.
  render = name: all.systemd.units."${name}.service".text;
in
{
  sequentialCopy =
    let
      engine = import ./engines.nix {
        inherit pkgs;
        inherit (pkgs) lib;
        name = "gufo";
        model = "deepseek41";
        catalog = import ./catalog.nix;
        cfg.modelsDir = "test models";
        gufoPackage = null;
        maya = null;
        podmanPackage = null;
      };
    in
    pkgs.runCommand "owl-sequential-copy" { } ''
      set -euo pipefail
      export HOME=$TMPDIR
      hf() {
        if [[ $1 == download ]]; then
          shift 6 # download REPO --revision REV --local-dir DIR
          for file in "$@"; do
            mkdir -p "$dir/$(dirname "$file")"
            echo "$file" > "$dir/$file"
            ln "$dir/$file" "$dir/$file.original"
          done
        else
          [[ "$*" == "cache verify "* ]]
        fi
      }
      prepare() {
        ${engine.prepare}
      }
      prepare
      shopt -s globstar
      for file in "test models"/gufo/**/*.gguf; do
        cmp "$file" "$file.original"
        test ! "$file" -ef "$file.original"
        ln "$file" "$file.saved"
      done
      hf() { exit 1; }
      prepare
      for file in "test models"/gufo/**/*.gguf; do
        test "$file" -ef "$file.saved"
      done

      # A skipped or corrupt copy must leave the verified download intact.
      df() { echo 0; }
      export -f df
      bash ${./sequential-copy.sh} "$file"
      test "$file" -ef "$file.saved"
      unset -f df
      dd() { echo corrupt > "''${2#of=}"; }
      export -f dd
      if bash ${./sequential-copy.sh} "$file"; then exit 1; fi
      test "$file" -ef "$file.saved"
      cmp "$file" "$file.original"
      touch "$out"
    '';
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
    assert pkgs.lib.hasInfix "--env=HALOGEN_ROPE_YARN=4" units.halogen-long.script;
    assert pkgs.lib.hasInfix "--env=HALOGEN_CTX=1048576" units.halogen-long.script;
    assert pkgs.lib.hasInfix "--env=HALOGEN_KV_POOL_POSITIONS=1048576" units.halogen-long.script;
    assert pkgs.lib.hasInfix "--env=HALOGEN_MAX_TOK=16384" units.halogen-long.script;
    assert !(pkgs.lib.hasInfix "HALOGEN_ROPE_YARN" units.halogen.script);
    assert !(defaults.systemd.services ? maya);
    assert !(defaults.systemd.services ? gufo);
    assert !(defaults.systemd.services ? crucible);
    assert crucibleOnly.virtualisation.podman.enable;
    assert crucibleOnly.users.users.owl.linger;
    assert pkgs.lib.hasInfix "crucible-strix-halo@sha256:" units.crucible.script;
    assert pkgs.lib.hasInfix "halogen-flash-server@sha256:" units.halogen.script;
    assert pkgs.lib.hasInfix "sha256 mismatch" units.halogen.preStart;
    assert pkgs.lib.hasInfix "--trunk /models/nemochonk-full-k54" units.crucible.script;
    assert pkgs.lib.hasInfix "NemoChonk-Nano-95B-A7B-EXL3-full-k54" units.crucible.preStart;
    assert !(pkgs.lib.hasInfix "--trunk" units.crucible-qwen4.script);
    assert units.crucible.serviceConfig.TimeoutStopSec == 150;
    assert builtins.elem 8790 all.networking.firewall.allowedTCPPorts;
    assert builtins.isString all.system.build.toplevel.drvPath;
    assert builtins.length names == unitCount;
    assert pkgs.lib.hasInfix "aria2c" units.halogen-abliterated.preStart;
    assert builtins.all (n: builtins.length units.${n}.conflicts == unitCount - 1) names;
    assert builtins.all (n: units.${n}.wantedBy == [ ]) (builtins.filter (n: n != "maya") names);
    assert units.maya.wantedBy == [ "multi-user.target" ];
    assert pkgs.lib.hasInfix "DeepSeek-V4.1-Flash-1214-UD-IQ2_XXS" units.gufo-deepseek41.script;
    assert pkgs.lib.hasInfix "1214-DSpark-draft" units.gufo-deepseek41.script;
    assert pkgs.lib.hasInfix "--stream-experts" units.gufo-deepseek41.script;
    # Two engines cannot share a port, and only Halogen is on by default.
    assert lib.length (lib.unique ports) == lib.length ports;
    assert builtins.filter (n: defaults.services.owl.${n}.enable) engineNames == [ "halogen" ];
    assert defaults.services.owl.engineNames == engineNames;
    assert units.deepstrix.serviceConfig.NoNewPrivileges;
    assert !(units.halogen.serviceConfig ? NoNewPrivileges);
    assert !(defaults.systemd.services ? deepstrix);
    assert deepstrixOnly.systemd.services.deepstrix.wantedBy == [ "multi-user.target" ];
    assert deepstrixOnly.boot.kernelModules == [ "amdxdna" ];
    assert !(deepstrixOnly.systemd.services ? halogen);
    assert !(deepstrixOnly.systemd.services ? halogen-fabric-clock);
    assert !deepstrixOnly.virtualisation.podman.enable;
    assert pkgs.lib.hasInfix "--max-seq 131072" units.deepstrix.script;
    assert builtins.elem "deepstrix.service" units.maya.conflicts;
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
