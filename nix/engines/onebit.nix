# 1bit engine. It serves a GGUF through a checked Loom program, or through its llama.cpp fork on HRX.
{
  spec = {
    port = 8122;
    version = "2026.52";
    # The engine finds the Loom program by the SHA-256 of the GGUF, so other revisions run on the slower route.
    models = {
      qwen4 = {
        repo = "unsloth/Qwen4-35B-A3B-GGUF";
        revision = "252c8a4e6592fd0e6e9a603f0230eb55eddcbe5c";
        local_dir = "Qwen4-35B-A3B-GGUF";
        minFreeGiB = 50;
        include = [
          "UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf"
          "UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf"
        ];
        context = 131072;
      };
      qwen38-27b = {
        repo = "unsloth/Qwen3.8-27B-GGUF";
        revision = "4af51b3542f775b0a8e4b310bfb3f17e01c306c9";
        local_dir = "Qwen3.8-27B-GGUF";
        minFreeGiB = 32;
        include = [ "Qwen3.8-27B-UD-Q4_K_XL.gguf" ];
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
      model,
      models,
      port,
      env,
      download,
      needSpace,
      ...
    }:
    let
      package = import ./onebit-package.nix { inherit pkgs; };
      file = "${models}/onebit/${selected.local_dir}/${builtins.head selected.include}";
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = env;
      prepare = needSpace selected + download selected;
      # On first use the engine gets the pinned Loom program and its draft model from Hugging Face.
      # The Loom program sets its own context. --ctx-size applies to the llama.cpp route.
      run = ''
        export XDG_CACHE_HOME="$HOME/.cache/onebit" XDG_STATE_HOME="$HOME/.cache/onebit/state"
        export ONEBIT_LOOM_CARDS="$HOME/.cache/onebit/loom-cards" GGML_HRX_JIT_CACHE_DIR="$HOME/.cache/onebit/hrx-jit"
        exec ${package}/bin/1bit serve -m ${file} --host 0.0.0.0 --port ${port} --alias ${model} \
          --ctx-size ${toString selected.context} ${lib.escapeShellArgs (selected.args or [ ])}
      '';
    };
}
