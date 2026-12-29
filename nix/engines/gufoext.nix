# Gufo with the Hy4 Flash extension of franzmoca/hy4-gufo-extension.
{
  spec = {
    port = 8147;
    version = "0.6.0";
    models = {
      hy41 = {
        # The last shard of Tencent's checkpoint is the DFly2.1 drafter.
        minFreeGiB = 175;
        sources = [
          {
            repo = "AngelSlim/Hy4.1-flash-GGUF";
            revision = "a5fecdf3d22005a259ffb6ba1fbe79305bcf0847";
            files = [
              "Hy4.1-flash-Q4_K_M-00001-of-00002.gguf"
              "Hy4.1-flash-Q4_K_M-00002-of-00002.gguf"
              "mmproj-hy4.1-flash-bf16.gguf"
            ];
          }
          {
            repo = "tencent/Hy4.1-flash";
            revision = "e08355106a4203e212bc512c809912a28d2509ff";
            files = [
              "model-00132-of-00132.safetensors"
            ];
          }
        ];
        args = [
          "--model"
          "Hy4.1-flash-GGUF/Hy4.1-flash-Q4_K_M-00001-of-00002.gguf"
          "--mmproj"
          "Hy4.1-flash-GGUF/mmproj-hy4.1-flash-bf16.gguf"
          "--dfly-model"
          "Hy4.1-flash/model-00132-of-00132.safetensors"
          "--sessions"
          "1"
        ];
        context = 131072;
      };
      hy4 = {
        minFreeGiB = 160;
        sources = [
          {
            repo = "turboderp/Hy4-flash-exl3";
            revision = "f4b66a88b4d8937fec21ad695f6baa405105ee12";
            files = [
              "config.json"
              "generation_config.json"
              "quantization_config.json"
              "processor_config.json"
              "chat_template.jinja"
              "tokenizer.json"
              "tokenizer_config.json"
              "model.safetensors.index.json"
              "ngram_embedding.safetensors"
              "model-00001-of-00011.safetensors"
              "model-00002-of-00011.safetensors"
              "model-00003-of-00011.safetensors"
              "model-00004-of-00011.safetensors"
              "model-00005-of-00011.safetensors"
              "model-00006-of-00011.safetensors"
              "model-00007-of-00011.safetensors"
              "model-00008-of-00011.safetensors"
              "model-00009-of-00011.safetensors"
              "model-00010-of-00011.safetensors"
              "model-00011-of-00011.safetensors"
            ];
          }
          {
            repo = "AngelSlim/Hy4-flash-DFly2-B6";
            revision = "91d837cf0f63738415139af749ae3e6b5dc7f3b6";
            files = [
              "config.json"
              "model.safetensors"
            ];
          }
          {
            repo = "Xylolabs/Hy4-flash-GGUF";
            revision = "677913779080669146ba8b7dc2558fc72379af30";
            files = [
              "mmproj-Hy4-flash-BF16.gguf"
            ];
          }
        ];
        args = [
          "--model"
          "Hy4-flash-exl3"
          "--mmproj"
          "Hy4-flash-GGUF/mmproj-Hy4-flash-BF16.gguf"
          "--dfly-model"
          "Hy4-flash-DFly2-B6"
          "--sessions"
          "1"
        ];
        context = 131072;
      };
    };
    model = "hy41";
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
      package = import ./gufoext-package.nix { inherit pkgs gufoPackage; };
      main = lib.head selected.sources;
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = env;
      prepare =
        needSpace {
          inherit (main) revision;
          inherit (selected) minFreeGiB;
          local_dir = baseNameOf main.repo;
        }
        + lib.concatMapStrings download selected.sources
        + ''
          mkdir -p "$HOME/.cache/gufoext/${model}"
        '';
      # The file names in the arguments are relative to the engine's model directory.
      run = ''
        cd ${models}/gufoext
        exec ${package}/bin/gufo serve --host 0.0.0.0 --port ${port} llm --served-model-name ${model} \
          --context ${toString selected.context} --cache-disk "$HOME/.cache/gufoext/${model}" ${lib.escapeShellArgs selected.args}
      '';
    };
}
