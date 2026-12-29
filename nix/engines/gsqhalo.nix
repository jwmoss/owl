# GSQHalo.cpp. llama.cpp fork for the small GSQ-RCO files of Qwen3.8-Flash-Next, with a chat cache on the SSD.
{
  spec = {
    port = 8105;
    version = "0-unstable-2026-10-11";
    models =
      let
        gsq = name: {
          # Apache-2.0 according to the model card. The base model has the Qwen Community License 1.0.
          repo = "ISTA-DASLab/Qwen3.8-Flash-Next-GSQ-RCO-GGUF";
          revision = "c3e6af47c7b11706ce9e81bf93044468c696c2aa";
          local_dir = "gsq-rco";
          include = [
            "${name}/Qwen3.8-Flash-Next-GSQ-RCO-${name}-00001-of-00002.gguf"
            "${name}/Qwen3.8-Flash-Next-GSQ-RCO-${name}-00002-of-00002.gguf"
            "mmproj-Qwen3.8-Flash-Next-BF16.gguf"
          ];
          # The draft head. Qwen Community License 1.0.
          draft = {
            repo = "unsloth/Qwen3.8-Flash-Next-GGUF";
            revision = "f5d175de2cf7f720d45d6064019a81fcf056e986";
            local_dir = "mtp";
            include = [ "MTP/mtp-Qwen3.8-Flash-Next-Q8_0.gguf" ];
          };
          context = 262144;
        };
      in
      {
        iq3xxs = gsq "IQ3_XXS"; # 71 GiB. All upstream measurements use this file.
        iq3s = gsq "IQ3_S"; # 78 GiB. Better quality.
      };
    model = "iq3xxs";
  };
  engine =
    {
      pkgs,
      lib,
      spec,
      selected,
      model,
      models,
      port,
      env,
      download,
      ...
    }:
    let
      package = import ./gsqhalo-package.nix {
        inherit pkgs;
        inherit (spec) version;
      };
      inherit (selected) draft;
      dir = "${models}/gsqhalo";
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = {
        ROCBLAS_USE_HIPBLASLT = "1";
      }
      // env;
      prepare =
        download selected
        + download draft
        + ''
          mkdir -p "$HOME/.cache/gsqhalo/${model}"
        '';
      # The flags are the upstream setup for one chat of 256K tokens.
      run = ''
        exec ${package}/bin/llama-server --host 0.0.0.0 --port ${port} --alias ${model} \
          -m ${dir}/${selected.local_dir}/${builtins.head selected.include} \
          --mmproj ${dir}/${selected.local_dir}/mmproj-Qwen3.8-Flash-Next-BF16.gguf \
          -md ${dir}/${draft.local_dir}/${builtins.head draft.include} \
          --spec-type draft-mtp --spec-draft-n-max 3 --spec-draft-p-min 0.3 \
          -c ${toString selected.context} -np 1 -ngl 999 -fa on -lm dio -lzm on-direct -t 4 -b 8192 -ub 8192 \
          --cache-ram 2048 -ctxcp 8 --cache-dir "$HOME/.cache/gsqhalo/${model}" --cache-dir-max 81920 \
          --jinja --reasoning on --reasoning-effort xhigh ${lib.escapeShellArgs (selected.args or [ ])}
      '';
    };
}
