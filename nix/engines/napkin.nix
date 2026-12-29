# NAPKIN. A resident process keeps the weights in GPU memory. The NPU helps with the prompt.
{
  spec = {
    npu = true; # Every model needs the NPU, with firmware 1.1.2.65 or later.
    port = 8123;
    version = "2.9.0";
    # local_dir is the model id of NAPKIN.
    models = {
      # NAPKIN downloads this one itself, at the revision in its catalog, and converts it to 42 GB.
      qwen4 = {
        repo = "amd/Qwen4-35B-A3B-Quark-MXFP4";
        revision = "3a6923b99623cdad0d42ad68935a7fbc7d85cce5";
        local_dir = "qwen4-35b-a3b";
        convert = true;
        minFreeGiB = 60;
        slots = 4;
        context = 131072;
      };
      nemochonk = {
        repo = "mistralai/NemoChonk-Nano-95B-A7B-Preview";
        revision = "8b1fcd46eae2d962c3ccdab0d1dc929990ac2a07";
        local_dir = "mistral-5-nano";
        minFreeGiB = 75;
        required = [
          "params.json"
          "tekken.json"
          "consolidated.safetensors.index.json"
        ]
        ++ builtins.genList (i: "consolidated-0000${toString (i + 1)}-of-00004.safetensors") 4;
        slots = 2;
        context = 131072;
      };
      qwen38 = {
        repo = "amd/Qwen3.8-Flash-Next-Quark-MXFP4-PLEFP8";
        revision = "717c21b486c74655ba21b7da51f7e25a4779b38c";
        local_dir = "qwen3.8-flash-next";
        minFreeGiB = 140;
        required = [
          "config.json"
          "tokenizer.json"
          "model.safetensors.index.json"
        ]
        ++ builtins.genList (
          i:
          "model-${
            builtins.substring (builtins.stringLength (toString (i + 1))) 5 "00000"
          }${toString (i + 1)}-of-00131.safetensors"
        ) 131;
        slots = 1;
        context = 131072;
      };
    };
    model = "qwen4";
  };
  engine =
    {
      pkgs,
      lib,
      selected,
      models,
      port,
      env,
      download,
      needSpace,
      ...
    }:
    let
      package = import ./napkin-package.nix { inherit pkgs; };
      id = selected.local_dir;
      archive = package.engines.${id};
      weights = "${models}/napkin/${id}";
      stamp = "${weights}/.owl-${selected.revision}";
      # NAPKIN writes beside its source, so each version and model gets a writable copy.
      state = "$HOME/.cache/napkin/${id}-${
        builtins.substring 0 12 (builtins.hashString "sha256" "${package} ${archive}")
      }";
      inside = text: ''
        exec ${package}/bin/napkin-env ${pkgs.writeShellScript "owl-napkin-${id}" ''
          set -euo pipefail
          export NAPKIN_WEIGHTS_DIR=${models}/napkin NAPKIN_RUNTIME_DIR="$HOME/.cache/napkin/run"
          export PYTHONPATH="${state}"
          cd "${state}"
          ${text}
        ''}
      '';
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = env;
      prepare =
        needSpace selected
        + lib.optionalString (!(selected.convert or false)) (download selected)
        + ''
          if [[ ! -f "${state}/.ready" || ! -f ${stamp} ]]; then
            mkdir -p "${state}"
            cp -r ${package.src}/. "${state}/"
            chmod -R u+w "${state}"
            mkdir -p "${state}/dados/downloads/${id}"
            cp ${archive} "${state}/dados/downloads/${id}/${archive.name}"
            (${inside "python3 -m napkin pull ${id} --yes"})
            touch "${state}/.ready" ${stamp}
          fi
        '';
      # The server refuses unknown Host headers. Set NAPKIN_ALLOWED_HOSTS to add names.
      # Set NAPKIN_API_TOKEN to require a token.
      run = inside ''
        hosts="localhost,127.0.0.1,$(uname -n),$(uname -n).local"
        for ip in $(ip -4 -o addr show scope global | awk '{ sub("/.*", "", $4); print $4 }'); do hosts+=",$ip"; done
        python3 -m napkin resident --fast --model ${id}
        exec python3 -m napkin serve --model ${id} --host 0.0.0.0 --port ${port} \
          --slots ${toString selected.slots} --context ${toString selected.context} \
          --allow-external --allow-no-token --allowed-hosts "$hosts''${NAPKIN_ALLOWED_HOSTS:+,$NAPKIN_ALLOWED_HOSTS}" ${
            lib.escapeShellArgs (selected.args or [ ])
          }
      '';
    };
}
