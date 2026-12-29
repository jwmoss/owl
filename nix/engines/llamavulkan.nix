# Nathanw1014's llama.cpp fork for Strix Halo, with Vulkan and the RADV driver from nixpkgs.
{
  spec = {
    port = 8142;
    version = "0.8.0";
    # Upstream needs the last six flags: the engram table stays mapped on the host.
    # MTP drafting is off, because it can be slower than plain decode in this fork.
    models = {
      qwen38-flash-next = {
        repo = "unsloth/Qwen3.8-Flash-Next-GGUF";
        revision = "f5d175de2cf7f720d45d6064019a81fcf056e986";
        local_dir = "Qwen3.8-Flash-Next-GGUF";
        include = [
          "UD-IQ4_XS/Qwen3.8-Flash-Next-UD-IQ4_XS-00001-of-00004.gguf"
          "UD-IQ4_XS/Qwen3.8-Flash-Next-UD-IQ4_XS-00002-of-00004.gguf"
          "UD-IQ4_XS/Qwen3.8-Flash-Next-UD-IQ4_XS-00003-of-00004.gguf"
          "UD-IQ4_XS/Qwen3.8-Flash-Next-UD-IQ4_XS-00004-of-00004.gguf"
          "mmproj-BF16.gguf"
        ];
        context = 131072;
        args = [
          "--model"
          "UD-IQ4_XS/Qwen3.8-Flash-Next-UD-IQ4_XS-00001-of-00004.gguf"
          "--mmproj"
          "mmproj-BF16.gguf"
          "--ubatch-size"
          "2048"
          "--cache-type-k"
          "q8_0"
          "--cache-type-v"
          "q8_0"
          "--load-mode"
          "mmap"
          "--no-host"
          "--no-repack"
          "--fit"
          "off"
        ];
      };
      qwen4-35b = {
        repo = "unsloth/Qwen4-35B-A3B-GGUF";
        revision = "e1bd2361e113c6445bcacb4f1f9c8b99e46a2dda";
        local_dir = "Qwen4-35B-A3B-GGUF";
        include = [
          "UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf"
          "UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf"
          "mmproj-BF16.gguf"
        ];
        context = 262144;
        args = [
          "--model"
          "UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf"
          "--mmproj"
          "mmproj-BF16.gguf"
          "--ubatch-size"
          "2048"
          "--cache-type-k"
          "q8_0"
          "--cache-type-v"
          "q8_0"
          "--load-mode"
          "mmap"
          "--no-host"
          "--no-repack"
          "--fit"
          "off"
        ];
      };
    };
    model = "qwen38-flash-next";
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
      package = import ./llamavulkan-package.nix { inherit pkgs; };
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = env;
      prepare = download selected;
      # The file names in the arguments are relative to the model directory.
      run = ''
        export MESA_SHADER_CACHE_DIR="$HOME/.cache/llamavulkan"
        cd ${models}/llamavulkan/${selected.local_dir}
        exec ${package}/bin/llama-server --host 0.0.0.0 --port ${port} \
          --alias ${model} --offline --no-ui --metrics --jinja --parallel 1 --gpu-layers 999 --flash-attn on \
          --ctx-size ${toString selected.context} ${lib.escapeShellArgs selected.args}
      '';
    };
}
