# ds4fa: the Strix Halo fork of DwarfStar (antirez/ds4). It reads DeepSeek V4 Flash experts from the SSD.
{
  spec = {
    port = 8148;
    version = "0-unstable-2026-12-30";
    models = {
      # MIT. The 95 GiB file holds the routed experts at ROCmFP2/3/4.
      deepseek-v4-flash = {
        repo = "Lucebox/DeepSeek-V4-Flash-ROCMFPX";
        revision = "b82f49c98e72ad57fbd9fd7e931e1391975cb1dc";
        local_dir = "rocmfpx";
        include = [ "DeepSeek-V4-Flash-ROCMFP2-STRIX.gguf" ];
        minFreeGiB = 115;
        context = 32768;
        draft = {
          repo = "Lucebox/DeepSeek-V4-Flash-DSpark-Drafter-GGUF";
          revision = "8e8bbf5bdb384b6e867d01ad3215be70b1d920c5";
          local_dir = "draft";
          include = [ "DeepSeek-V4-Flash-DSpark-draft-Q4RMFP4-denseF16.gguf" ];
        };
      };
    };
    model = "deepseek-v4-flash";
  };
  engine =
    {
      pkgs,
      lib,
      spec,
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
      package = import ./ds4fa-package.nix {
        inherit pkgs;
        inherit (spec) version;
      };
      dir = "${models}/ds4fa";
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = {
        DS4_ROCM_STREAM_MODEL_CACHE_GB = "32";
      }
      // env;
      prepare =
        needSpace selected
        + download selected
        + download selected.draft
        + ''
          mkdir -p "$HOME/.cache/ds4fa/${model}"
        '';
      run = ''
        exec ${package}/bin/ds4-server --rocm --host 0.0.0.0 --port ${port} \
          -m ${dir}/${selected.local_dir}/${builtins.head selected.include} \
          -c ${toString selected.context} \
          --kv-disk-dir "$HOME/.cache/ds4fa/${model}" --kv-disk-space-mb 8192 \
          --ssd-streaming --ssd-streaming-cache-experts 32GB \
          --dspark --mtp ${dir}/${selected.draft.local_dir}/${builtins.head selected.draft.include} \
          ${lib.escapeShellArgs (selected.args or [ ])}
      '';
    };
}
