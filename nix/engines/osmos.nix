# Osmos: an HTTP server that starts one GPU worker. It uses GGUF models.
{
  spec = {
    port = 8113;
    version = "0.39.0";
    models = {
      nemochonk-nano = {
        repo = "mrsirg97-rgb/NemoChonk-Nano-95B-A7B-Preview-GGUF";
        revision = "6871c8b93e49c12b3d68784932810b76f7abe18a";
        local_dir = "NemoChonk-Nano-95B-A7B-Preview-GGUF";
        context = 1048576;
        include = [
          "m5-nano-00001-of-00004.gguf"
          "m5-nano-00002-of-00004.gguf"
          "m5-nano-00003-of-00004.gguf"
          "m5-nano-00004-of-00004.gguf"
          "m5-nano-dense-q8.gguf"
          "mmproj-m5-nano-bf16.gguf"
        ];
        # File roles in osmos.json.
        paths = {
          model = "m5-nano-00001-of-00004.gguf";
          overlay = "m5-nano-dense-q8.gguf";
          mmproj = "mmproj-m5-nano-bf16.gguf";
        };
        vision_tokens = 3025;
        settings = {
          drafter = "inline";
          temperature = 1.0;
          top_p = 1.0;
          min_p = 0.005;
        };
      };
      qwen4-35b = {
        repo = "unsloth/Qwen4-35B-A3B-GGUF";
        revision = "252c8a4e6592fd0e6e9a603f0230eb55eddcbe5c";
        local_dir = "Qwen4-35B-A3B-GGUF";
        context = 1048576;
        include = [
          "UD-Q4_K_M/Qwen4-35B-A3B-UD-Q4_K_M-00001-of-00002.gguf"
          "engram/Qwen4-35B-A3B-engram-BF16.gguf_file"
          "mmproj-BF16.gguf"
        ];
        paths = {
          model = "UD-Q4_K_M/Qwen4-35B-A3B-UD-Q4_K_M-00001-of-00002.gguf";
          engram = "engram/Qwen4-35B-A3B-engram-BF16.gguf_file";
          mmproj = "mmproj-BF16.gguf";
        };
        vision_tokens = 4096;
        settings = {
          drafter = "inline";
          stream_ngram = true;
          preserve_thinking = true;
          temperature = 1.0;
          top_p = 0.95;
          top_k = 20;
        };
      };
      minicpm5 = {
        repo = "openbmb/MiniCPM5-15B-A2.5B-GGUF";
        revision = "9f0e57b2c67d789c4d746ea10090653fa37886c9";
        local_dir = "MiniCPM5-15B-A2.5B-GGUF";
        context = 524288;
        include = [ "MiniCPM5-15B-A2.5B-Q8_0.gguf" ];
        paths.model = "MiniCPM5-15B-A2.5B-Q8_0.gguf";
        drafter = {
          repo = "openbmb/MiniCPM5-15B-A2.5B-DSpark-GGUF";
          revision = "fbb7871fae0a29ca526185497e6aafe15e024e99";
          local_dir = "MiniCPM5-15B-A2.5B-DSpark-GGUF";
          include = [ "MiniCPM5-15B-A2.5B-DSpark.gguf" ];
        };
        settings = {
          temperature = 1.0;
          top_p = 0.95;
        };
      };
    };
    model = "nemochonk-nano";
  };
  engine =
    {
      pkgs,
      lib,
      cfg,
      spec,
      model,
      selected,
      port,
      env,
      download,
      ...
    }:
    let
      package = import ./osmos-package.nix {
        inherit pkgs;
        inherit (spec) version;
      };
      path = m: file: "${cfg.modelsDir}/osmos/${m.local_dir}/${file}";
      config = pkgs.writeText "osmos.json" (
        builtins.toJSON (
          {
            pack = model;
            max_context = selected.context;
            prefill_step = 4096;
            # This path is relative to the folder of osmos.json.
            slots.dir = "./slots-${model}";
          }
          // builtins.mapAttrs (_: path selected) (removeAttrs selected.paths [ "mmproj" ])
          // selected.settings
          // lib.optionalAttrs (selected ? drafter) {
            drafter = path selected.drafter (builtins.head selected.drafter.include);
          }
          // lib.optionalAttrs (selected.paths ? mmproj) {
            vision = {
              mmproj = path selected selected.paths.mmproj;
              tokens = selected.vision_tokens;
            };
          }
        )
      );
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = env;
      prepare =
        download selected
        + lib.optionalString (selected ? drafter) (download selected.drafter)
        + ''
          mkdir -p "$HOME/.cache/osmos/slots-${model}"
          install -m 644 ${config} "$HOME/.cache/osmos/osmos.json"
        '';
      run = ''
        exec ${package}/bin/osmos-api --config "$HOME/.cache/osmos/osmos.json" \
          --engine ${package}/bin/osmos-serve --host 0.0.0.0 --port ${port}
      '';
    };
}
