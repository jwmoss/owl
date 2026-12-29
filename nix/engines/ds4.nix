# DwarfStar (antirez/ds4). A small C engine. It reads DeepSeek V4.1 Flash experts and n-gram tables from the SSD.
{
  spec = {
    port = 8107;
    version = "0-unstable-2026-12-27";
    models = {
      # MIT. The 341 GiB file has 189 GiB of n-gram tables that stay on the SSD.
      deepseek41 = {
        repo = "antirez/deepseek-v4.1-flash-gguf";
        revision = "4eeb4ecb485cac2d94a0f489d0bb5c19e2ebe422";
        local_dir = "deepseek41";
        include = [ "DeepSeek-V4.1-Flash-1214-IQ2_XXS-Q2_K-imatrix.gguf" ];
        minFreeGiB = 356;
        args = [ "--ssd-streaming" ];
        context = 32768;
      };
      # Mistral 5 Ecosystem Open-Weight License. The image encoder is in the file.
      nemochonk = {
        repo = "antirez/mistral-5-nano-gguf";
        revision = "cd71ee4a9abcc4473ca915fc5acc2e69f90ba2f7";
        local_dir = "nemochonk";
        include = [ "NemoChonk-Nano-95B-A7B-Preview-Q8_0-MXFP4.gguf" ];
        context = 32768;
      };
      # Apache-2.0. The 38 GiB n-gram table stays on the SSD.
      qwen4 = {
        repo = "antirez/qwen4-35b-a3b-gguf";
        revision = "c62113c65a1619373b5da0e950ad2231e1f8192d";
        local_dir = "qwen4";
        include = [ "Qwen4-35B-A3B-Q4_K-Routed-BF16.gguf" ];
        context = 32768;
      };
    };
    model = "nemochonk";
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
      package = import ./ds4-package.nix {
        inherit pkgs;
        inherit (spec) version;
      };
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = env;
      prepare =
        lib.optionalString (selected ? minFreeGiB) (needSpace selected)
        + download selected
        + ''
          mkdir -p "$HOME/.cache/ds4/${model}"
        '';
      run = ''
        exec ${package}/bin/ds4-server --rocm --host 0.0.0.0 --port ${port} \
          -m ${models}/ds4/${selected.local_dir}/${builtins.head selected.include} --ctx ${toString selected.context} \
          --kv-disk-dir "$HOME/.cache/ds4/${model}" --kv-disk-space-mb 8192 \
          ${lib.escapeShellArgs (selected.args or [ ])}
      '';
    };
}
