# Ember: DeepSeek V4 Flash with a DSpark drafter on the GPU. The published weights have the refusals removed.
{
  spec = {
    port = 8116;
    version = "2026.9.11";
    models = {
      deepseek-v4-flash-vision = {
        repo = "otheru/DeepSeek-V4-Flash-Vision-Strix-Halo-GGUF";
        revision = "4b551c949d44137efc8b615c6c015a6ce677d9a2";
        local_dir = "DeepSeek-V4-Flash-Vision-Strix-Halo-GGUF";
        context = 131072;
        weights = "DeepSeek-V4-Flash-Vision-Exp-Abliterated-ROCMFPx-Strix-Lean-2.58bpw.gguf";
        mmproj = "mmproj-DeepSeek-V4-Flash-Vision-Exp-F16.gguf";
        include = [
          "DeepSeek-V4-Flash-Vision-Exp-Abliterated-ROCMFPx-Strix-Lean-2.58bpw.gguf"
          "DeepSeek-V4-Flash-0731-Abliterated-DSpark-draft-4.25bpw.gguf"
          "mmproj-DeepSeek-V4-Flash-Vision-Exp-F16.gguf"
        ];
      };
      deepseek-v4-flash = {
        repo = "otheru/DeepSeek-V4-Flash-Strix-Halo-GGUF";
        revision = "91a39aef504d7aadf2ad7b3618a92c5c125410b1";
        local_dir = "DeepSeek-V4-Flash-Strix-Halo-GGUF";
        context = 131072;
        weights = "DeepSeek-V4-Flash-0731-Abliterated-ROCMFPx-Strix-Lean-2.58bpw.gguf";
        include = [
          "DeepSeek-V4-Flash-0731-Abliterated-ROCMFPx-Strix-Lean-2.58bpw.gguf"
          "DeepSeek-V4-Flash-0731-Abliterated-DSpark-draft-4.25bpw.gguf"
        ];
      };
    };
    model = "deepseek-v4-flash-vision";
  };
  engine =
    {
      pkgs,
      lib,
      spec,
      selected,
      models,
      port,
      env,
      download,
      ...
    }:
    let
      package = import ./ember-package.nix {
        inherit pkgs;
        inherit (spec) version;
      };
      dir = "${models}/ember/${selected.local_dir}";
    in
    {
      path = [ pkgs.huggingface-cli ];
      # These two values come from the upstream container.
      environment = env // {
        DFLASH_DS4_SPEC = "1";
        EMBER_DRY_MULTIPLIER = "0.8";
      };
      prepare = download selected;
      run = ''
        export DFLASH_DS4_DRAFT=${dir}/DeepSeek-V4-Flash-0731-Abliterated-DSpark-draft-4.25bpw.gguf
        exec ${package}/bin/ember-dflash -m ${dir}/${selected.weights} \
          ${lib.optionalString (selected ? mmproj) "--vision-mmproj ${dir}/${selected.mmproj}"} \
          --kv-cache-dir "$HOME/.cache/ember" --max-ctx ${toString selected.context} \
          --host 0.0.0.0 --port ${port}
      '';
    };
}
