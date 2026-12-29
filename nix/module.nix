{
  gufoPackage,
  maya,
  inputs ? { },
}:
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
  engineFiles = import ./engine-files.nix;
  names = builtins.attrNames catalog;
  enabled = builtins.filter (n: cfg.${n}.enable) names;
  npu = cfg.halogen.enable && cfg.npuModels != [ ];
  usesPodman = lib.any (n: catalog.${n}.podman or false) enabled;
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
          inputs
          name
          model
          ;
        podmanPackage = config.virtualisation.podman.package;
      };
      clock = optional (name == "halogen" && npu) "halogen-fabric-clock.service";
      minFreeKiB = toString (cfg.minFreeMemoryGiB * 1048576);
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
      unitConfig.RequiresMountsFor = [ cfg.modelsDir ];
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
          awk '/^MemAvailable:/ {exit ($2 < ${minFreeKiB})}' /proc/meminfo && break
          sleep 2
        done
        awk '/^MemAvailable:/ {exit ($2 < ${minFreeKiB})}' /proc/meminfo || {
          echo "Less than ${toString cfg.minFreeMemoryGiB} GiB available after 80 seconds" >&2
          exit 1
        }
        mkdir -p ${lib.escapeShellArg "${cfg.modelsDir}/${name}"} "$HOME/.cache/${name}"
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
      # Engines from ./engines are community projects. They cannot use sudo or read keys.
      # Rootless Podman needs setuid helpers, so its engines depend on the container instead.
      // lib.optionalAttrs (engineFiles ? ${name} && !(catalog.${name}.podman or false)) {
        NoNewPrivileges = true;
        InaccessiblePaths = map (dir: "-${config.users.users.${cfg.user}.home}/${dir}") [
          ".ssh"
          ".gnupg"
          ".config/gh"
          ".config/sops"
        ];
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
    modelsDir = mkOption {
      type = types.str;
      default = "${config.users.users.${cfg.user}.home}/models";
      defaultText = lib.literalExpression ''"''${config.users.users.''${config.services.owl.user}.home}/models"'';
      description = "Model weights. The engine units wait until the file system that holds it is mounted.";
    };
    npuModels = mkOption {
      # A comma-separated string is still accepted.
      type = types.coercedTo types.str (s: builtins.filter (m: m != "") (lib.splitString "," s)) (
        types.listOf types.str
      );
      default = [ ];
      example = [
        "qwen3-embedding-0.6b"
        "qwen3-reranker-0.6b"
      ];
      description = "Halogen NPU models. A non-empty list loads the amdxdna driver and the fabric clock service.";
    };
    ttmPagesLimit = mkOption {
      type = types.ints.positive;
      default = 29637703;
      description = "System RAM that the GPU can map, in 4 KiB pages. The default is about 113 GiB of 128 GB.";
    };
    backup = {
      target = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "/mnt/model-cache/owl";
        description = ''
          Folder on a mounted model store. A timer copies each engine folder to `<target>/<engine>`
          and writes `.done` after a complete copy. The copy never deletes a file.
        '';
      };
      startAt = mkOption {
        type = types.str;
        default = "weekly";
        description = "When the backup runs, in systemd calendar format.";
      };
    };
    engineNames = mkOption {
      type = types.listOf types.str;
      default = names;
      readOnly = true;
      description = "All engines that this module defines.";
    };
    minFreeMemoryGiB = mkOption {
      type = types.ints.positive;
      default = 100;
      description = "Free memory that an engine waits for before it starts.";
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
      linger = mkIf usesPodman true;
    };
    hardware.enableRedistributableFirmware = true;
    hardware.graphics.enable = true;
    boot.initrd.kernelModules = [ "amdgpu" ];
    boot.kernelModules = optional (npu || lib.any (n: catalog.${n}.npu or false) enabled) "amdxdna";
    boot.kernelParams = [
      "ttm.pages_limit=${toString cfg.ttmPagesLimit}"
      "ttm.page_pool_size=${toString cfg.ttmPagesLimit}"
      "kho=off"
    ];
    boot.kernel.sysctl = {
      "vm.compact_unevictable_allowed" = 0;
      "vm.compaction_proactiveness" = 20;
    };
    systemd.tmpfiles.rules = [ "w /sys/kernel/mm/transparent_hugepage/defrag - - - - defer" ];
    virtualisation.podman.enable = mkIf usesPodman true;
    networking.firewall.allowedTCPPorts = optionals cfg.openFirewall (map (n: cfg.${n}.port) enabled);
    systemd.services = mapAttrs mkService units // {
      owl-fallback = mkIf (builtins.length (builtins.attrNames units) > 1) {
        description = "Return to the Owl boot engine";
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${pkgs.systemd}/bin/systemctl start --no-block ${boot}.service";
        };
      };
      owl-backup = mkIf (cfg.backup.target != null) {
        description = "Copy the Owl models to the model store";
        inherit (cfg.backup) startAt;
        unitConfig.RequiresMountsFor = [
          cfg.modelsDir
          cfg.backup.target
        ];
        path = [
          pkgs.rsync
          pkgs.coreutils
          pkgs.util-linux
        ];
        # The service runs as root so that it can mount a stale share again. The copy runs as the model user.
        serviceConfig = {
          Type = "oneshot";
          Nice = 19;
          IOSchedulingClass = "idle";
        };
        script = ''
          set -u
          as_user() { setpriv --reuid=${cfg.user} --regid=${
            config.users.users.${cfg.user}.group
          } --init-groups -- "$@"; }
          # An Unraid share can change its file handles. The NFS mount then fails with "Stale file handle".
          # A lazy unmount lets the automount mount the share again with new handles.
          refresh() {
            case "$(findmnt -n -o FSTYPE -T "$1" 2>/dev/null)" in
              nfs | nfs4) umount -l "$(findmnt -n -o TARGET -T "$1")" || true ;;
            esac
          }
          status=0
          for engine in ${lib.escapeShellArgs names}; do
            source=${lib.escapeShellArg cfg.modelsDir}/$engine
            target=${lib.escapeShellArg cfg.backup.target}/$engine
            [ -d "$source" ] || continue
            ok=
            for try in 1 2 3; do
              # .done marks a complete copy. Keep the old marker as .previous while the copy runs.
              if as_user mkdir -p "$target" \
                && { [ ! -f "$target/.done" ] || as_user mv "$target/.done" "$target/.previous"; } \
                && as_user rsync -rlt --exclude=slots/ --exclude='.owl-*' --exclude='.*.??????' \
                  --exclude=.done --exclude=.previous "$source/" "$target/" \
                && as_user touch "$target/.done"; then
                ok=1
                break
              fi
              echo "$engine: copy $try of 3 failed" >&2
              refresh ${lib.escapeShellArg cfg.backup.target}
              sleep 30
            done
            [ -n "$ok" ] || status=1
          done
          exit $status
        '';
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
