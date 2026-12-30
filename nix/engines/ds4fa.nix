# ds4fa: the Strix Halo fork of DwarfStar (antirez/ds4). It reads DeepSeek V4 Flash experts from the SSD.
{
  spec = {
    port = 8148;
    version = "0-unstable-2026-12-30";
    models = {
      # MIT. The 81 GiB file is the 0731 release in IQ2_XXS with a mixed Q2_K/Q8 imatrix recipe.
      deepseek-v4-flash = {
        repo = "julianmb/DeepSeek-V4-Flash-0731-IQ2XXS-STRIX";
        revision = "d0ee374681ac0596cde95a24ec19836dc5685f03";
        local_dir = "deepseek-v4-flash-0731";
        include = [ "DeepSeek-V4-Flash-0731-IQ2XXS-STRIX.gguf" ];
        minFreeGiB = 95;
        context = 32768;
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
        + ''
          mkdir -p "$HOME/.cache/ds4fa/${model}"
        '';
      run = ''
        exec ${package}/bin/ds4-server --rocm --host 0.0.0.0 --port ${port} \
          -m ${dir}/${selected.local_dir}/${builtins.head selected.include} \
          -c ${toString selected.context} \
          --kv-disk-dir "$HOME/.cache/ds4fa/${model}" --kv-disk-space-mb 8192 \
          --ssd-streaming --ssd-streaming-cache-experts 32GB \
          ${lib.escapeShellArgs (selected.args or [ ])}
      '';
    };
}
