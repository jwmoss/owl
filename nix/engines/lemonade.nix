# AMD's Lemonade server. Nix pins its llama.cpp backends, so it downloads no programs when it runs.
{
  spec = {
    port = 8146;
    version = "2026.52.0";
    models = {
      qwen38-27b = {
        repo = "unsloth/Qwen3.8-27B-GGUF";
        revision = "4af51b3542f775b0a8e4b310bfb3f17e01c306c9";
        local_dir = "Qwen3.8-27B-GGUF";
        include = [
          "Qwen3.8-27B-UD-Q4_K_XL.gguf"
          "mmproj-BF16.gguf"
        ];
        context = 131072;
      };
      qwen36-35b = {
        repo = "unsloth/Qwen3.6-35B-A3B-GGUF";
        revision = "a483e9e6cbd595906af30beda3187c2663a1118c";
        local_dir = "Qwen3.6-35B-A3B-GGUF";
        include = [
          "Qwen3.6-35B-A3B-UD-Q4_K_XL.gguf"
          "mmproj-BF16.gguf"
        ];
        context = 262144;
      };
    };
    model = "qwen38-27b";
  };
  engine =
    {
      pkgs,
      cfg,
      selected,
      port,
      env,
      download,
      ...
    }:
    let
      package = import ./lemonade-package.nix { inherit pkgs; };
      vulkan = import ./llamavulkan-package.nix { inherit pkgs; };
      rocm = import ./llamacpp-package.nix { inherit pkgs; };
      # Lemonade lists each model under this directory by its folder name. It loads a model at the first request.
      defaults = (pkgs.formats.json { }).generate "lemonade-defaults.json" {
        extra_models_dir = "${cfg.modelsDir}/lemonade";
        ctx_size = selected.context;
        offline = true;
        no_fetch_executables = true;
        auto_check_model_updates = false;
        broadcast = false;
        llamacpp = {
          backend = "vulkan";
          vulkan_bin = "${vulkan}/bin";
          rocm_bin = "${rocm}/bin";
          args = "--ubatch-size 2048";
        };
      };
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = {
        LEMONADE_DEFAULTS_PATH = "${defaults}";
      }
      // env;
      prepare = download selected;
      # Without an admin key, each network client can change the server settings.
      run = ''
        export LEMONADE_ADMIN_API_KEY="''${LEMONADE_ADMIN_API_KEY:-$(< /proc/sys/kernel/random/uuid)}"
        exec ${package}/bin/lemond "$HOME/.cache/lemonade" "$HOME/.cache/lemonade" --host 0.0.0.0 --port ${port} \
          --no-broadcast
      '';
      serviceConfig.RuntimeDirectory = "lemonade";
    };
}
