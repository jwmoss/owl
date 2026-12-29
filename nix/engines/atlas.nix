# Atlas, started through its own script for Strix Halo.
{
  spec = {
    port = 8126;
    version = "2026-12-29";
    # The start script reads the settings for a model from its name, so local_dir must keep that name.
    models = {
      qwen4 = {
        repo = "RadixArk/Qwen4-35B-A3B-NVFP4";
        revision = "b5e5f103d0413640b83981af5b9cb932fd0e6d53";
        local_dir = "Qwen4-35B-A3B-NVFP4";
        minFreeGiB = 60;
        required = [
          "config.json"
          "tiktoken.model"
          "model.safetensors.index.json"
        ]
        ++ builtins.genList (
          i: "model-000${if i < 9 then "0" else ""}${toString (i + 1)}-of-00011.safetensors"
        ) 11;
        draft = {
          repo = "RadixArk/Qwen4-35B-A3B-Dflash2";
          revision = "162f0a55c9d0649a91eaf7d4514df15f6c5c95c8";
          local_dir = "Qwen4-35B-A3B-Dflash2";
          required = [
            "config.json"
            "model.safetensors"
          ];
        };
        context = 40960; # The value that upstream tests on Strix Halo.
      };
      qwen38-27b = {
        repo = "nvidia/Qwen3.8-27B-NVFP4";
        revision = "482ca0f3832238542f8f5295dde86b5f22711d80";
        local_dir = "Qwen3.8-27B-NVFP4";
        minFreeGiB = 36;
        required = [
          "config.json"
          "tokenizer.json"
          "model.safetensors.index.json"
        ]
        ++ builtins.genList (i: "model-0000${toString (i + 1)}-of-00003.safetensors") 3;
        context = 32768;
        settings.SSM_CKPT_INTERVAL = "128"; # Upstream advises this for a long context.
      };
    };
    model = "qwen4";
  };
  engine =
    {
      pkgs,
      lib,
      selected,
      models,
      port,
      env,
      download,
      needSpace,
      ...
    }:
    let
      package = import ./atlas-package.nix { inherit pkgs; };
      dir = "${models}/atlas";
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = {
        HOST = "0.0.0.0";
        PORT = port;
        MAX_SEQ_LEN = toString selected.context;
        MODEL_NAME = selected.repo;
      }
      // (selected.settings or { })
      // env;
      prepare =
        needSpace selected
        + download selected
        + lib.optionalString (selected ? draft) (download selected.draft);
      run =
        lib.optionalString (selected ? draft) ''
          export DFLASH=1 DRAFT_MODEL=${dir}/${selected.draft.local_dir}
        ''
        + ''
          export XDG_CACHE_HOME="$HOME/.cache/atlas" HF_HOME="$HOME/.cache/atlas/hf"
          exec ${package}/bin/atlas-serve ${dir}/${selected.local_dir} --no-auto-swap ${
            lib.escapeShellArgs (selected.args or [ ])
          }
        '';
    };
}
