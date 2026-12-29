# faf: Qwen and Mistral MoE models in the .faf format on the GPU.
{
  spec = {
    port = 8111;
    version = "2.3.1";
    models = {
      thinkingcap-qwen4-35b = {
        repo = "Cheblan/ThinkingCap-Qwen4-35B-A3B-faf";
        revision = "cb37d38f7d578bb8718bf0b405ce27091176f730";
        local_dir = "ThinkingCap-Qwen4-35B-A3B-faf";
        weights = "weights_speedy.faf";
        ngram = "ngram.table";
        tokenizer = "tokenizer.json";
        config = "faf-server.qwen4-35b-a3b.conf";
        include = [
          "weights_speedy.faf"
          "ngram.table"
          "vision.faf"
          "tokenizer.json"
          "config.json"
          "generation_config.json"
          "preprocessor_config.json"
        ];
        args = [
          "--capacity"
          "1048576"
        ];
      };
      nemochonk-nano = {
        repo = "Cheblan/NemoChonk-Nano-95B-A7B-Preview-faf";
        revision = "750a95c9ac793be7e1d956b646dbb16f5fc8fc63";
        local_dir = "NemoChonk-Nano-95B-A7B-Preview-faf";
        weights = "weights_speedy_ht4.faf";
        tokenizer = "tekken.json";
        config = "faf-server.mistral5-nano.conf";
        include = [
          "weights_speedy_ht4.faf"
          "vision.faf"
          "tekken.json"
          "params.json"
        ];
        args = [
          "--slot-capacity"
          "1048576"
        ];
      };
      thinkingcap-qwen38-flash-next = {
        repo = "Cheblan/ThinkingCap-Qwen3.8-Flash-Next-faf";
        revision = "2a48b2d858ab30b3b209adabbdf7e4a9c3337807";
        local_dir = "ThinkingCap-Qwen3.8-Flash-Next-faf";
        minFreeGiB = 130; # The model is 115 GiB.
        weights = "weights.faf";
        ngram = "ngram.table";
        tokenizer = "tokenizer.json";
        config = "faf-server.qwen3.8-flash-next.conf";
        include = [
          "weights.faf"
          "ngram.table"
          "vision.faf"
          "tokenizer.json"
          "config.json"
          "generation_config.json"
          "preprocessor_config.json"
        ];
        args = [
          "--capacity"
          "524288"
        ];
      };
    };
    model = "thinkingcap-qwen4-35b";
  };
  engine =
    {
      pkgs,
      lib,
      spec,
      selected,
      models,
      port,
      env,
      download,
      needSpace,
      ...
    }:
    let
      package = import ./faf-package.nix {
        inherit pkgs;
        inherit (spec) version;
      };
      dir = "${models}/faf/${selected.local_dir}";
      # faf writes its calibration next to the weights. Links keep those files in the cache.
      links = "$HOME/.cache/faf/${selected.local_dir}";
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = env // {
        HSA_DISABLE_COREDUMP_ON_EXCEPTION = "1";
      };
      prepare =
        lib.optionalString (selected ? minFreeGiB) (needSpace selected)
        + download selected
        + ''
          mkdir -p "${links}" "$HOME/.cache/faf/prompt-cache"
          for file in ${lib.escapeShellArgs selected.include}; do ln -sfn ${dir}/"$file" "${links}/$file"; done
        '';
      run = ''
        exec ${package}/bin/faf-server --config ${package}/share/faf/${selected.config} \
          --host 0.0.0.0 --port ${port} \
          --weights "${links}/${selected.weights}" --tokenizer "${links}/${selected.tokenizer}" \
          ${lib.optionalString (selected ? ngram) ''--ngram "${links}/${selected.ngram}"''} \
          --prompt-cache-dir "$HOME/.cache/faf/prompt-cache" ${lib.escapeShellArgs selected.args}
      '';
      # Exit code 4 means that there is not enough free memory. A restart does not help.
      serviceConfig.RestartPreventExitStatus = 4;
    };
}
