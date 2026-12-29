# Upstream llama.cpp with ROCm. The build flags follow Lychee-Technology/llama-cpp-for-strix-halo.
{
  spec = {
    port = 8141;
    version = "b13792";
    models = {
      qwen4-35b = {
        repo = "unsloth/Qwen4-35B-A3B-GGUF";
        revision = "e1bd2361e113c6445bcacb4f1f9c8b99e46a2dda";
        local_dir = "Qwen4-35B-A3B-GGUF";
        include = [
          "UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf"
          "UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf"
          "MTP/mtp-Qwen4-35B-A3B-Q8_0.gguf"
          "mmproj-BF16.gguf"
        ];
        context = 262144;
        args = [
          "--model"
          "UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf"
          "--mmproj"
          "mmproj-BF16.gguf"
          "--spec-type"
          "draft-mtp"
          "--spec-draft-model"
          "MTP/mtp-Qwen4-35B-A3B-Q8_0.gguf"
          "--spec-draft-ngl"
          "99"
          "--spec-draft-n-max"
          "3"
          "--ubatch-size"
          "2048"
        ];
      };
      nemochonk = {
        # The Mistral license limits large commercial use.
        repo = "unsloth/NemoChonk-Nano-95B-A7B-Preview-GGUF";
        revision = "230bd63684ec5070de38c6feecec8ce2767de429";
        local_dir = "NemoChonk-Nano-95B-A7B-Preview-GGUF";
        include = [
          "UD-Q4_K_XL/NemoChonk-Nano-95B-A7B-Preview-UD-Q4_K_XL-00001-of-00002.gguf"
          "UD-Q4_K_XL/NemoChonk-Nano-95B-A7B-Preview-UD-Q4_K_XL-00002-of-00002.gguf"
          "mtp-NemoChonk-Nano-95B-A7B-Preview-Q8_0.gguf"
          "mmproj-BF16.gguf"
        ];
        context = 131072;
        args = [
          "--model"
          "UD-Q4_K_XL/NemoChonk-Nano-95B-A7B-Preview-UD-Q4_K_XL-00001-of-00002.gguf"
          "--mmproj"
          "mmproj-BF16.gguf"
          "--spec-type"
          "draft-mtp"
          "--spec-draft-model"
          "mtp-NemoChonk-Nano-95B-A7B-Preview-Q8_0.gguf"
          "--spec-draft-ngl"
          "99"
          "--spec-draft-n-max"
          "3"
          "--ubatch-size"
          "2048"
        ];
      };
      qwen38-27b = {
        repo = "ggml-org/Qwen3.8-27B-GGUF";
        revision = "04022f64f79dd60cc01a1916a0021683f6bf5a06";
        local_dir = "Qwen3.8-27B-GGUF";
        include = [
          "Qwen3.8-27B-Q4_K_M.gguf"
          "mtp-Qwen3.8-27B-Q8_0.gguf"
          "mmproj-Qwen3.8-27B-BF16.gguf"
        ];
        context = 131072;
        args = [
          "--model"
          "Qwen3.8-27B-Q4_K_M.gguf"
          "--mmproj"
          "mmproj-Qwen3.8-27B-BF16.gguf"
          "--spec-type"
          "draft-mtp"
          "--spec-draft-model"
          "mtp-Qwen3.8-27B-Q8_0.gguf"
          "--spec-draft-ngl"
          "99"
          "--spec-draft-n-max"
          "3"
          "--ubatch-size"
          "2048"
        ];
      };
    };
    model = "qwen4-35b";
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
      ...
    }:
    let
      package = import ./llamacpp-package.nix { inherit pkgs; };
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = {
        GGML_CUDA_ENABLE_UNIFIED_MEMORY = "1";
      }
      // env;
      prepare = download selected;
      # The file names in the arguments are relative to the model directory.
      run = ''
        cd ${models}/llamacpp/${selected.local_dir}
        exec ${package}/bin/llama-server --host 0.0.0.0 --port ${port} \
          --alias ${model} --offline --no-ui --metrics --jinja --parallel 1 --gpu-layers 999 --flash-attn on \
          --ctx-size ${toString selected.context} ${lib.escapeShellArgs selected.args}
      '';
    };
}
