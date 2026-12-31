{
  pkgs,
  lib,
  cfg,
  catalog,
  gufoPackage,
  maya,
  podmanPackage,
  inputs ? { },
  name,
  model,
}:
let
  inherit (lib) escapeShellArgs optionalString;
  spec = catalog.${name};
  engine = cfg.${name};
  selected = spec.models.${model};
  port = toString engine.port;
  env = engine.environment;
  models = lib.escapeShellArg cfg.modelsDir;
  # Only the selected model is fetched. Keep large, resumable files out of the store.
  download =
    m:
    let
      dir = if m ? files then baseNameOf m.repo else m.local_dir or "";
      args =
        m.files or (
          (map (x: "--exclude=${x}") (m.exclude or [ ])) ++ (map (x: "--include=${x}") (m.include or [ ]))
        );
      files =
        m.files or (m.required or (builtins.filter (file: !(lib.hasInfix "*" file)) (
          m.include or [
            m.checkpoint
            m.vision
          ]
        ))
        );
      # A profile can pin sha256 per file. The check runs once, before the stamp is written.
      hashChecks = lib.concatMapStrings (file: ''
        test "$(${pkgs.coreutils}/bin/sha256sum "$dir/${file}" | cut -d" " -f1)" = "${m.checksums.${file}}" || {
          echo "sha256 mismatch for ${m.repo}/${file}" >&2
          exit 1
        }
      '') (lib.attrNames (m.checksums or { }));
    in
    ''
      dir=${models}/${lib.escapeShellArg "${name}/${dir}"}
      stamp="$dir/.owl-${m.revision}"
      for file in ${escapeShellArgs files}; do
        if [[ ! -s "$dir/$file" ]]; then rm -f "$stamp"; break; fi
      done
      if [[ ! -f "$stamp" ]]; then
        ${
          if m ? sha256 then
            ''
              ${pkgs.aria2}/bin/aria2c --continue --check-integrity --auto-file-renaming=false \
                --checksum=sha-256=${m.sha256} --dir="$dir" --out=${m.checkpoint} \
                https://huggingface.co/${m.repo}/resolve/${m.revision}/${m.checkpoint}
            ''
          else
            ''
              hf download ${m.repo} --revision ${m.revision} --local-dir "$dir" ${escapeShellArgs args}
              hf cache verify ${m.repo} --revision ${m.revision} --local-dir "$dir"
              ${hashChecks}
            ''
        }
        for file in ${escapeShellArgs files}; do test -s "$dir/$file"; done
        ${optionalString (selected.sequentialCopy or false) ''
          (cd "$dir" && ${pkgs.bash}/bin/bash ${./sequential-copy.sh} ${escapeShellArgs files})
        ''}
        touch "$stamp"
      fi
    '';
  # A model that sets minFreeGiB must fit before its first download starts.
  needSpace =
    m:
    let
      dir = "${models}/${lib.escapeShellArg name}";
    in
    ''
      if [[ ! -f ${dir}/${lib.escapeShellArg (m.local_dir or "")}/.owl-${m.revision} ]]; then
        have=$(du -s --block-size=1G ${dir} | cut -f1)
        free=$(df --output=avail --block-size=1G ${dir} | tail -1)
        if (( have + free < ${toString m.minFreeGiB} )); then
          echo "${name} needs ${toString m.minFreeGiB} GiB for the model. Only $((have + free)) GiB is available." >&2
          exit 1
        fi
      fi
    '';
  files = import ./engine-files.nix;
  checkpoint = selected.checkpoint;
  image =
    selected.image or "ghcr.io/peonist-ai/halogen-flash-server@${spec.imageDigest}";
  hasNpu = cfg.npuModels != [ ];
  containerEnv =
    (selected.env or { })
    // lib.optionalAttrs (checkpoint != "") {
      HALOGEN_CHECKPOINT = "/models/${checkpoint}";
    }
    // lib.optionalAttrs (cfg.vision && selected ? vision) {
      HALOGEN_VISION_TOWER = "/models/${selected.vision}";
    }
    // lib.optionalAttrs hasNpu {
      HALOGEN_NPU_MODELS = lib.concatStringsSep "," cfg.npuModels;
      HALOGEN_DOWNLOAD = spec.models.stock.repo;
    }
    // env;
  podman = ''
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
    export PATH="/run/wrappers/bin:$PATH"
  '';
  waitForRuntimeDir = ''
    for i in {1..30}; do
      [[ -d "$XDG_RUNTIME_DIR" ]] && break
      sleep 1
    done
    test -d "$XDG_RUNTIME_DIR"
  '';
  crucibleImage = "ghcr.io/jaedync/crucible-strix-halo@${catalog.crucible.imageDigest}";
  fhs = import ./runtime.nix { inherit pkgs; };
  inside = text: ''
    exec ${fhs}/bin/owl-hip ${pkgs.writeShellScript "owl-${name}-${model}" ''
      set -euo pipefail
      ${text}
    ''}
  '';
  mayaDir = "$HOME/.local/share/owl/maya-${maya.rev}-${baseNameOf (toString fhs)}";
  mayaArgs = escapeShellArgs (
    selected.model
    ++ [
      "--vram-reserve-mib"
      (toString (selected.vram_reserve_mib or 1024))
    ]
    ++ lib.optionals (selected ? context) [
      "--context"
      (toString selected.context)
    ]
  );
  marker = "owl-${model}-${builtins.substring 0 12 (builtins.hashString "sha256" mayaArgs)}.json";
in
{
  halogen = {
    path = [
      podmanPackage
      pkgs.huggingface-cli
    ];
    prepare =
      podman
      + waitForRuntimeDir
      + lib.concatMapStrings download (
        lib.optional (selected.needs_stock && model != "stock") spec.models.stock ++ [ selected ]
      )
      + ''
        podman image exists ${image} || podman pull ${image}
      '';
    run = podman + ''
      exec podman run --rm --name halogen -p ${port}:8731 \
        --device /dev/kfd --device /dev/dri --group-add keep-groups --ipc=host --ulimit memlock=-1:-1 \
        ${optionalString hasNpu "--device /dev/accel/accel0"} ${
          escapeShellArgs (selected.podman_args or [ ])
        } \
        -e HALOGEN_CACHE_DIR=/cache -v "$HOME/.cache/halogen:/cache" \
        ${escapeShellArgs (lib.mapAttrsToList (k: v: "--env=${k}=${v}") containerEnv)} \
        -v ${models}/halogen:/models${optionalString (!hasNpu) ":ro"} ${image}
    '';
    serviceConfig = {
      ExecStop = pkgs.writeShellScript "stop-halogen" (
        podman + "exec ${podmanPackage}/bin/podman stop -t 60 halogen"
      );
      SuccessExitStatus = [
        137
        143
      ];
      Delegate = true;
    };
  };

  crucible = {
    path = [
      podmanPackage
      pkgs.huggingface-cli
    ];
    prepare =
      podman
      + waitForRuntimeDir
      + lib.concatMapStrings download ([ selected ] ++ (selected.extra or [ ]))
      + ''
        mkdir -p "$HOME/.cache/crucible/states"
        chmod 700 "$HOME/.cache/crucible/states"
        podman image exists ${crucibleImage} || podman pull ${crucibleImage}
      '';
    # The API port opens only after the model is ready.
    run = podman + ''
      exec podman run --rm --name crucible -p ${port}:8790 \
        --device /dev/kfd --device /dev/dri --group-add keep-groups --ipc=host --ulimit memlock=-1:-1 \
        --security-opt seccomp=unconfined \
        ${escapeShellArgs (lib.mapAttrsToList (k: v: "--env=${k}=${v}") ((selected.env or { }) // env))} \
        -v "$HOME/.cache/crucible/states:/states" -v ${models}/crucible:/models:ro \
        ${crucibleImage} /models/${selected.local_dir} --host 0.0.0.0 --port 8790 --state-dir /states \
        --ctx ${toString selected.context} ${escapeShellArgs (selected.args or [ ])}
    '';
    serviceConfig = {
      # A clean stop saves conversation state. Upstream allows 130 seconds.
      ExecStop = pkgs.writeShellScript "stop-crucible" (
        podman + "exec ${podmanPackage}/bin/podman stop -t 130 crucible"
      );
      TimeoutStopSec = 150;
      SuccessExitStatus = [
        137
        143
      ];
      Delegate = true;
    };
  };

  gufo = {
    path = [ pkgs.huggingface-cli ];
    environment = env;
    prepare = lib.concatMapStrings download selected.sources + ''
      mkdir -p "$HOME/.cache/gufo/${model}"
    '';
    run = ''
      cd ${models}
      exec ${gufoPackage}/bin/gufo serve --host 0.0.0.0 --port ${port} llm --served-model-name ${model} \
        --context ${toString selected.context} --cache-disk "$HOME/.cache/gufo/${model}" ${escapeShellArgs selected.args}
    '';
  };

  maya = {
    environment = env;
    prepare = inside ''
      mkdir -p "${mayaDir}"
      cd "${mayaDir}"
      if [[ ! -f .source-ready ]]; then
        cp -r ${maya}/. .
        chmod -R u+w .
        touch .source-ready
      fi
      if [[ ! -s ${marker} || ! -x .venv/bin/python || ! -d ${models}/maya/${model} ]]; then
        ./maya.sh --backend hip --gpu 0 --model ${mayaArgs} --models-dir ${models}/maya/${model} \
          --yes --download-model --no-start --no-speed-calibration --port ${port}
        for f in maya-*.json; do
          if grep -Fq ${models}/maya/${model}/ "$f"; then cp "$f" ${marker}.new; break; fi
        done
        test -s ${marker}.new
        mv ${marker}.new ${marker}
      fi
    '';
    run = inside ''
      cd "${mayaDir}"
      exec .venv/bin/python maya.py --config ${marker} --host 0.0.0.0 --port ${port}
    '';
    serviceConfig.SuccessExitStatus = [
      241
      143
    ];
  };

}
.${name} or (files.${name}.engine {
  inherit
    pkgs
    lib
    cfg
    spec
    selected
    model
    models
    port
    env
    download
    needSpace
    podman
    waitForRuntimeDir
    podmanPackage
    inputs
    gufoPackage
    ;
})
