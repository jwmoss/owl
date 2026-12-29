# Strixite: Qwen4 and Qwen3.8 Flash Next in the .strixw format on the GPU.
{
  spec = {
    port = 8112;
    version = "0.8.0";
    models = {
      qwen4-35b = {
        repo = "wemoh/Qwen4-35B-A3B-strixw";
        revision = "2155c3450ed15157bd1824801ed9b2baa0181da9";
        local_dir = "Qwen4-35B-A3B-strixw";
        config = "strix-server.conf";
        context = 524288;
        include = [
          "Qwen4-35B-A3B/config.json"
          "Qwen4-35B-A3B/generation_config.json"
          "Qwen4-35B-A3B/preprocessor_config.json"
          "Qwen4-35B-A3B/tokenizer-compat/tokenizer.json"
          "converted/Qwen4-35B-A3B.ngram-s4/ngram.table"
          "converted/Qwen4-35B-A3B.q8/vision.strixw"
          "converted/Qwen4-35B-A3B.q8/weights.strixw"
        ];
      };
      qwen38-flash-next = {
        repo = "wemoh/Qwen3.8-Flash-Next-strixw";
        revision = "b64f3a69070c68721cbbf5ffa701ecee164b0991";
        local_dir = "Qwen3.8-Flash-Next-strixw";
        minFreeGiB = 130; # The model is 115 GiB.
        config = "strix-server-flash-next.conf";
        context = 524288;
        include = [
          "Qwen3.8-Flash-Next/config.json"
          "Qwen3.8-Flash-Next/generation_config.json"
          "Qwen3.8-Flash-Next/preprocessor_config.json"
          "Qwen3.8-Flash-Next/tokenizer.json"
          "converted/Qwen3.8-Flash-Next.U-gdn_in-g128/vision.strixw"
          "converted/Qwen3.8-Flash-Next.U-gdn_in-g128/weights.strixw"
          "converted/Qwen3.8-Flash-Next.ngram-q8/ngram.table"
        ];
      };
    };
    model = "qwen4-35b";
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
      package = import ./strixite-package.nix {
        inherit pkgs;
        inherit (spec) version;
      };
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = env // {
        HSA_DISABLE_COREDUMP_ON_EXCEPTION = "1";
      };
      prepare = lib.optionalString (selected ? minFreeGiB) (needSpace selected) + download selected;
      # The server finds the weights, n-gram table and tokenizer below STRIX_MODELS_DIR.
      run = ''
        export STRIX_MODELS_DIR=${models}/strixite/${selected.local_dir}
        exec ${package}/bin/strix_server --config ${package}/share/strixite/${selected.config} \
          --host 0.0.0.0 --port ${port} --capacity ${toString selected.context} \
          --prompt-cache-dir "$HOME/.cache/strixite/prompt-cache"
      '';
      # Exit code 4 means that there is not enough free memory. A restart does not help.
      serviceConfig.RestartPreventExitStatus = 4;
    };
}
