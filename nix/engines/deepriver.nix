# BlackRiver-AI's DeepRiver: Gufo with patches for DeepSeek V4.1 Flash. Experts stream from NVMe.
{
  spec = {
    port = 8144;
    version = "0.5.0";
    models = {
      deepseek41 = {
        # The context and cache sizes are the ones that upstream measured on a 128 GB machine.
        minFreeGiB = 255;
        sequentialCopy = true;
        sources = [
          {
            repo = "AtomicChat/DeepSeek-V4.1-Flash-1214-GSQ-RCO-GGUF";
            revision = "253fc5128d161f8824a2f3a52f7335dfdf71685f";
            files = [
              "IQ2_XXS/DeepSeek-V4.1-Flash-1214-GSQ-RCO-IQ2_XXS-00001-of-00007.gguf"
              "IQ2_XXS/DeepSeek-V4.1-Flash-1214-GSQ-RCO-IQ2_XXS-00002-of-00007.gguf"
              "IQ2_XXS/DeepSeek-V4.1-Flash-1214-GSQ-RCO-IQ2_XXS-00003-of-00007.gguf"
              "IQ2_XXS/DeepSeek-V4.1-Flash-1214-GSQ-RCO-IQ2_XXS-00004-of-00007.gguf"
              "IQ2_XXS/DeepSeek-V4.1-Flash-1214-GSQ-RCO-IQ2_XXS-00005-of-00007.gguf"
              "IQ2_XXS/DeepSeek-V4.1-Flash-1214-GSQ-RCO-IQ2_XXS-00006-of-00007.gguf"
              "IQ2_XXS/DeepSeek-V4.1-Flash-1214-GSQ-RCO-IQ2_XXS-00007-of-00007.gguf"
              "DeepSeek-V4.1-Flash-1214-DSpark.gguf"
              "mmproj-DeepSeek-V4.1-Flash-1214-BF16.gguf"
            ];
          }
        ];
        args = [
          "--model"
          "DeepSeek-V4.1-Flash-1214-GSQ-RCO-GGUF/IQ2_XXS/DeepSeek-V4.1-Flash-1214-GSQ-RCO-IQ2_XXS-00001-of-00007.gguf"
          "--mmproj"
          "DeepSeek-V4.1-Flash-1214-GSQ-RCO-GGUF/mmproj-DeepSeek-V4.1-Flash-1214-BF16.gguf"
          "--sessions"
          "1"
          "--stream-experts"
          "--expert-cache-bytes"
          "95907853231"
          "--cache-ram-bytes"
          "4294967296"
          "--cache-disk-bytes"
          "34359738368"
          "--think"
          "auto"
          "--reasoning-effort"
          "auto"
          "--speculative"
          "dspark"
          "--dspark-model"
          "DeepSeek-V4.1-Flash-1214-GSQ-RCO-GGUF/DeepSeek-V4.1-Flash-1214-DSpark.gguf"
        ];
        context = 1048576;
      };
    };
    model = "deepseek41";
  };
  engine =
    {
      pkgs,
      lib,
      selected,
      model,
      models,
      port,
      env,
      download,
      needSpace,
      gufoPackage,
      ...
    }:
    let
      package = import ./deepriver-package.nix { inherit pkgs gufoPackage; };
      main = lib.head selected.sources;
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = {
        DS41_PREFILL_BATCH = "2048";
      }
      // env;
      prepare =
        needSpace {
          inherit (main) revision;
          inherit (selected) minFreeGiB;
          local_dir = baseNameOf main.repo;
        }
        + lib.concatMapStrings download selected.sources
        + ''
          mkdir -p "$HOME/.cache/deepriver/${model}"
        '';
      # The file names in the arguments are relative to the engine's model directory.
      run = ''
        cd ${models}/deepriver
        exec ${package}/bin/gufo serve --host 0.0.0.0 --port ${port} llm --served-model-name ${model} \
          --context ${toString selected.context} --cache-disk "$HOME/.cache/deepriver/${model}" ${lib.escapeShellArgs selected.args}
      '';
    };
}
