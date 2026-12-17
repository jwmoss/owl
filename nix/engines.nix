{
  pkgs,
  lib,
  cfg,
  catalog,
  gufoPackage,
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
  # Only the selected model is fetched. Keep large, resumable files out of the store.
  download =
    m:
    let
      dir = if m ? files then baseNameOf m.repo else m.local_dir or "";
      args =
        m.files or (
          (map (x: "--exclude=${x}") (m.exclude or [ ])) ++ (map (x: "--include=${x}") (m.include or [ ]))
        );
      files = m.files or (lib.optional (m.checkpoint != "") (baseNameOf m.checkpoint));
    in
    ''
      dir="$HOME/models/${name}/${dir}"
      stamp="$dir/.owl-${m.revision}"
      for file in ${escapeShellArgs files}; do
        if [[ ! -s "$dir/$file" ]]; then rm -f "$stamp"; break; fi
      done
      if [[ ! -f "$stamp" ]]; then
        hf download ${m.repo} --revision ${m.revision} --local-dir "$dir" ${escapeShellArgs args}
        for file in ${escapeShellArgs files}; do test -s "$dir/$file"; done
        ${
          if m ? sha256 then
            ''echo "${m.sha256}  $dir/${m.checkpoint}" | sha256sum -c -''
          else
            ''hf cache verify ${m.repo} --revision ${m.revision} --local-dir "$dir"''
        }
        touch "$stamp"
      fi
    '';
  checkpoint = selected.checkpoint;
  image = selected.image or spec.image;
  hasNpu = cfg.npuModels != "";
  containerEnv =
    (selected.env or { })
    // lib.optionalAttrs (checkpoint != "") {
      HALOGEN_CHECKPOINT = "/models/${checkpoint}";
    }
    // lib.optionalAttrs (cfg.vision && selected ? vision) {
      HALOGEN_VISION_TOWER = "/models/${selected.vision}";
    }
    // lib.optionalAttrs hasNpu {
      HALOGEN_NPU_MODELS = cfg.npuModels;
      HALOGEN_DOWNLOAD = spec.models.stock.repo;
    }
    // env;
  podman = ''
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
    export PATH="/run/wrappers/bin:$PATH"
  '';
  fhs = import ./runtime.nix { inherit pkgs; };
  inside = text: ''
    exec ${fhs}/bin/owl-hip ${pkgs.writeShellScript "owl-${name}-${model}" ''
      set -euo pipefail
      ${text}
    ''}
  '';
  mayaSource = pkgs.fetchurl {
    url = "https://github.com/mw00/project-maya/archive/${spec.commit}.tar.gz";
    sha256 = "d5cbd3b36899cd630e81f7fb9eb129cbca9b59d624f3f6969779efb75e532775";
  };
  mayaDir = "$HOME/.local/share/owl/maya-${spec.commit}-${pkgs.python312.version}";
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
    environment.HF_HUB_DISABLE_XET = "1";
    prepare =
      podman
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
        -v "$HOME/models/halogen:/models${optionalString (!hasNpu) ":ro"}" ${image}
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

  gufo = {
    path = [ pkgs.huggingface-cli ];
    environment = env;
    prepare = lib.concatMapStrings download selected.sources + ''
      mkdir -p "$HOME/.cache/gufo/${model}"
    '';
    run = ''
      cd "$HOME/models"
      exec ${gufoPackage}/bin/gufo serve --host 0.0.0.0 --port ${port} llm --served-model-name ${model} \
        --context ${toString selected.context} --cache-disk "$HOME/.cache/gufo/${model}" ${escapeShellArgs selected.args}
    '';
  };

  maya = {
    environment = env;
    prepare = inside ''
      mkdir -p "${mayaDir}"
      cd "${mayaDir}"
      if [[ ! -f ${marker} ]]; then
        tar -xzf ${mayaSource} --strip-components=1
        ./maya.sh --backend hip --gpu 0 --model ${mayaArgs} --models-dir "$HOME/models/maya/${model}" \
          --yes --download-model --no-start --no-speed-calibration --port ${port}
        for f in maya-*.json; do
          if grep -Fq "$HOME/models/maya/${model}/" "$f"; then cp "$f" ${marker}; break; fi
        done
        test -s ${marker}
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
