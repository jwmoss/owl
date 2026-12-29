# Strigid: NemoChonk Nano 95B on the GPU. Strigid is a fork of Gufo for this one model.
{
  spec = {
    port = 8115;
    version = "0.7.1";
    models.nemochonk-nano = {
      repo = "unsloth/NemoChonk-Nano-95B-A7B-Preview-GGUF";
      revision = "25d0e9572ce7fec24a70273d1b1e745f5f052290"; # Strigid pins the same commit.
      local_dir = "NemoChonk-Nano-95B-A7B-Preview-GGUF";
      context = 262144;
      include = [
        "UD-Q4_K_XL/NemoChonk-Nano-95B-A7B-Preview-UD-Q4_K_XL-00001-of-00002.gguf"
        "UD-Q4_K_XL/NemoChonk-Nano-95B-A7B-Preview-UD-Q4_K_XL-00002-of-00002.gguf"
        "mtp-NemoChonk-Nano-95B-A7B-Preview-Q8_0.gguf"
        "mmproj-BF16.gguf"
      ];
    };
    model = "nemochonk-nano";
  };
  engine =
    {
      pkgs,
      spec,
      selected,
      models,
      port,
      env,
      download,
      ...
    }:
    let
      package = import ./strigid-package.nix {
        inherit pkgs;
        inherit (spec) version;
      };
      dir = "${models}/strigid/${selected.local_dir}";
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = env;
      prepare = download selected;
      run = ''
        export XDG_CACHE_HOME="$HOME/.cache/strigid" XDG_DATA_HOME="$HOME/.cache/strigid/data"
        exec ${package}/bin/strigid serve --host 0.0.0.0 --port ${port} --sessions 8 \
          --max-request-bytes 33554432 llm \
          --model ${dir}/${builtins.head selected.include} \
          --mtp-model ${dir}/mtp-NemoChonk-Nano-95B-A7B-Preview-Q8_0.gguf \
          --mmproj ${dir}/mmproj-BF16.gguf \
          --served-model-name nemochonk-nano-95b-a7b --accept-any-model \
          --context ${toString selected.context} --max-tokens 32768 \
          --reasoning-budget 2048 --thinking-answer-room 1024 \
          --cache-ram-bytes 17179869184 --speculative mtp
      '';
    };
}
