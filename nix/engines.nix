{
  pkgs,
  lib,
  cfg,
  catalog,
  gufoPackage,
  maya,
  podmanPackage,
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
            ''
        }
        for file in ${escapeShellArgs files}; do test -s "$dir/$file"; done
        ${optionalString (selected.sequentialCopy or false) ''
          (cd "$dir" && ${pkgs.bash}/bin/bash ${./sequential-copy.sh} ${escapeShellArgs files})
        ''}
        touch "$stamp"
      fi
    '';
  checkpoint = selected.checkpoint;
  image =
    selected.image or "ghcr.io/peonist-ai/halogen-flash-server:${lib.removePrefix "v" spec.version}";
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
  deepstrix = import ./deepstrix.nix {
    inherit pkgs;
    inherit (spec) version;
  };
  marker = "owl-${model}-${builtins.substring 0 12 (builtins.hashString "sha256" mayaArgs)}.json";
in
{
  halogen = {
    path = [
      podmanPackage
      pkgs.huggingface-cli
    ];
    environment.HF_HUB_DISABLE_XET = "1";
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

  deepstrix = {
    path = [ pkgs.huggingface-cli ];
    environment = env;
    prepare = ''
      if [[ ! -f ${models}/deepstrix/${selected.local_dir}/.owl-${selected.revision} ]]; then
        have=$(du -s --block-size=1G ${models}/deepstrix | cut -f1)
        free=$(df --output=avail --block-size=1G ${models}/deepstrix | tail -1)
        if (( have + free < ${toString selected.minFreeGiB} )); then
          echo "DeepStrix needs ${toString selected.minFreeGiB} GiB for the checkpoint. Only $((have + free)) GiB is available." >&2
          exit 1
        fi
      fi
    ''
    + download selected
    + ''
      meta="$HOME/.cache/deepstrix/engram_meta-${selected.revision}.bin"
      if [[ ! -s "$meta" ]]; then
        ${deepstrix}/bin/deepstrix-engram-meta \
          --tokenizer ${models}/deepstrix/${selected.local_dir}/tokenizer.json --output "$meta.new"
        mv "$meta.new" "$meta"
      fi
    '';
    run = ''
      exec ${deepstrix}/bin/deepstrix-serve --host 0.0.0.0 --port ${port} \
        --model ${models}/deepstrix/${selected.local_dir} \
        --engram-meta "$HOME/.cache/deepstrix/engram_meta-${selected.revision}.bin" \
        --cache-gib 0 --headroom-gib 12 --engram-cache-mb 512 \
        --max-seq ${toString selected.context} ${escapeShellArgs (selected.args or [ ])}
    '';
  };

  crucible = {
    path = [
      podmanPackage
      pkgs.huggingface-cli
    ];
    environment.HF_HUB_DISABLE_XET = "1";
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
.${name}
