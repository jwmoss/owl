{ gufoPackage, maya }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    mkOption
    types
    mkIf
    optional
    optionals
    mapAttrs
    ;
  cfg = config.services.owl;
  catalog = import ./catalog.nix;
  names = builtins.attrNames catalog;
  enabled = builtins.filter (n: cfg.${n}.enable) names;
  npu = cfg.halogen.enable && cfg.npuModels != "";
  boot = cfg.defaultEngine;
  engineOptions = name: spec: {
    enable = mkOption {
      type = types.bool;
      default = name == "halogen";
    };
    port = mkOption {
      type = types.port;
      default = spec.port;
    };
    model = mkOption {
      type = types.enum (builtins.attrNames spec.models);
      default = spec.model;
    };
    environment = mkOption {
      type = types.attrsOf types.str;
      default = { };
    };
  };
  fabricTool = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/peonist-ai/halogen-flash-server/${catalog.halogen.version}/deploy/host/halogen-fabric-clock";
    sha256 = catalog.halogen.fabricSha256;
  };
  sleepTargets = [
    "suspend.target"
    "hibernate.target"
    "hybrid-sleep.target"
    "suspend-then-hibernate.target"
  ];
  # Plain names serve the configured models. Other models get a separate unit for fast switches.
  units = builtins.listToAttrs (
    lib.concatMap (
      name:
      map (
        model:
        lib.nameValuePair (if model == cfg.${name}.model then name else "${name}-${model}") {
          inherit name model;
        }
      ) (builtins.attrNames catalog.${name}.models)
    ) enabled
  );
  mkService =
    unit:
    { name, model }:
    let
      engine = import ./engines.nix {
        inherit
          pkgs
          lib
          cfg
          catalog
          gufoPackage
          maya
          name
          model
          ;
        podmanPackage = config.virtualisation.podman.package;
      };
      clock = optional (name == "halogen" && npu) "halogen-fabric-clock.service";
      others = builtins.filter (n: n != unit) (builtins.attrNames units);
    in
    {
      description = "Owl ${name} (${model})";
      wantedBy = optional (unit == boot) "multi-user.target";
      wants = [ "network-online.target" ];
      requires = clock;
      after = [
        "network-online.target"
        "linger-users.service"
      ]
      ++ clock
      ++ map (n: "${n}.service") (builtins.filter (n: n < unit) others);
      conflicts = map (n: "${n}.service") others;
      onFailure = optional (unit != boot) "owl-fallback.service";
      startLimitIntervalSec = 900;
      startLimitBurst = 4;
      path = [
        pkgs.gawk
        pkgs.gnugrep
        pkgs.coreutils
      ]
      ++ (engine.path or [ ]);
      environment = engine.environment or { };
      preStart = ''
        set -euo pipefail
        awk '/^MemTotal:/ {exit ($2 < 115000 * 1024)}' /proc/meminfo || {
          echo "Owl needs 128 GB. Set the BIOS UMA frame buffer to its minimum." >&2
          exit 1
        }
        test -r /dev/kfd && test -w /dev/kfd || { echo "Cannot access /dev/kfd" >&2; exit 1; }
        grep -qs '^gfx_target_version 110501$' /sys/class/kfd/kfd/topology/nodes/*/properties || {
          echo "No gfx1151 GPU found" >&2
          exit 1
        }
        for i in {1..40}; do
          awk '/^MemAvailable:/ {exit ($2 < 104857600)}' /proc/meminfo && break
          sleep 2
        done
        awk '/^MemAvailable:/ {exit ($2 < 104857600)}' /proc/meminfo || {
          echo "Less than 100 GiB available after 80 seconds" >&2
          exit 1
        }
        mkdir -p "$HOME/models/${name}" "$HOME/.cache/${name}"
        ${engine.prepare}
      '';
      script = engine.run;
      serviceConfig = {
        User = cfg.user;
        WorkingDirectory = "~";
        Restart = "on-failure";
        RestartMode = "direct";
        RestartSec = 30;
        TimeoutStartSec = "24h";
        LimitMEMLOCK = "infinity";
      }
      // (engine.serviceConfig or { });
    };
in
{
  options.services.owl = {
    enable = lib.mkEnableOption "Owl on AMD Strix Halo";
    user = mkOption {
      type = types.str;
      default = "owl";
      description = "Account for engines and model storage.";
    };
    defaultEngine = mkOption {
      type = types.enum names;
      default = "halogen";
    };
    openFirewall = mkOption {
      type = types.bool;
      default = false;
    };
    vision = mkOption {
      type = types.bool;
      default = true;
      description = "Use the Halogen vision tower when available.";
    };
    npuModels = mkOption {
      type = types.str;
      default = "";
      description = "Halogen NPU model list.";
    };
  }
  // mapAttrs engineOptions catalog;

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = pkgs.stdenv.hostPlatform.system == "x86_64-linux";
        message = "Owl requires x86_64-linux.";
      }
      {
        assertion = builtins.elem boot enabled;
        message = "Enable services.owl.${boot}, the default engine.";
      }
    ];
    users.users.${cfg.user} = {
      isNormalUser = lib.mkDefault true;
      extraGroups = [
        "render"
        "video"
      ];
      linger = mkIf cfg.halogen.enable true;
    };
    hardware.enableRedistributableFirmware = true;
    hardware.graphics.enable = true;
    boot.initrd.kernelModules = [ "amdgpu" ];
    boot.kernelParams = [
      "ttm.pages_limit=29637703"
      "ttm.page_pool_size=29637703"
      "kho=off"
    ];
    boot.kernel.sysctl = {
      "vm.compact_unevictable_allowed" = 0;
      "vm.compaction_proactiveness" = 20;
    };
    systemd.tmpfiles.rules = [ "w /sys/kernel/mm/transparent_hugepage/defrag - - - - defer" ];
    virtualisation.podman.enable = mkIf cfg.halogen.enable true;
    networking.firewall.allowedTCPPorts = optionals cfg.openFirewall (map (n: cfg.${n}.port) enabled);
    systemd.services = mapAttrs mkService units // {
      owl-fallback = mkIf (builtins.length (builtins.attrNames units) > 1) {
        description = "Return to the Owl boot engine";
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${pkgs.systemd}/bin/systemctl start --no-block ${boot}.service";
        };
      };
      halogen-fabric-clock = mkIf npu {
        after = [ "systemd-modules-load.service" ] ++ sleepTargets;
        wantedBy = [ "multi-user.target" ] ++ sleepTargets;
        path = [
          pkgs.gawk
          pkgs.gnugrep
          pkgs.coreutils
        ];
        serviceConfig.Type = "oneshot";
        script = "exec ${pkgs.runtimeShell} ${fabricTool} hold";
      };
    };
  };
}
