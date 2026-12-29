# Super Roc. Gufo fork for its own ROCmFP4 GGUF files. Models are up to 98 GiB and stay in memory.
{
  spec = {
    port = 8103;
    version = "0.27.3";
    models = {
      # Apache-2.0. The recipe file sets the drafter, the vision file and the tested speed settings.
      qwen4 = {
        repo = "kingjones777/Qwen4-35B-A3B-ROCmFP4-GGUF";
        revision = "be13256bafeb339f6e79a8849a24fdac61dc036e";
        local_dir = "qwen4";
        include = [
          "Qwen4-35B-A3B-Q4_0-ROCmFP4-STRIX_LEAN-w2.gguf"
          "mtp-Qwen4-35B-A3B-Q8_0-ROCmFP4-w2-head-compact512.gguf"
          "mmproj-Qwen4-35B-A3B-BF16.gguf"
          "superroc-recipe.json"
        ];
        checkpoint = "Qwen4-35B-A3B-Q4_0-ROCmFP4-STRIX_LEAN-w2.gguf";
        args = [
          "--recipe"
          "auto"
        ];
        context = 65536;
      };
      # Mistral 5 Ecosystem Open-Weight License. Not a gated repository.
      nemochonk = {
        repo = "kingjones777/NemoChonk-Nano-95B-A7B-Preview-ROCmFP4-GGUF";
        revision = "565b436e46b1c0a08ff531b2e3754e6e03660a2a";
        local_dir = "nemochonk";
        include = [
          "NemoChonk-Nano-95B-A7B-Q4_ROCMFP4_FAST-MXFP4-00001-of-00002.gguf"
          "NemoChonk-Nano-95B-A7B-Q4_ROCMFP4_FAST-MXFP4-00002-of-00002.gguf"
          "superroc-recipe.json"
        ];
        checkpoint = "NemoChonk-Nano-95B-A7B-Q4_ROCMFP4_FAST-MXFP4-00001-of-00002.gguf";
        args = [
          "--recipe"
          "auto"
        ];
        context = 65536;
      };
      # Qwen Community License 1.0. Not a gated repository.
      flash-next = {
        repo = "kingjones777/Qwen3.8-Flash-Next-ROCmFP4-STRIX_LEAN-GGUF";
        revision = "4f01624f29687fe3da29e336c12c48c60bb11530";
        local_dir = "flash-next";
        include = map (n: "Qwen3.8-Flash-Next-Q4_0-ROCmFP4-STRIX_LEAN-0000${n}-of-00003.gguf") [
          "1"
          "2"
          "3"
        ];
        checkpoint = "Qwen3.8-Flash-Next-Q4_0-ROCmFP4-STRIX_LEAN-00001-of-00003.gguf";
        context = 32768;
      };
    };
    model = "qwen4";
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
      ...
    }:
    let
      package = import ./superroc-package.nix {
        inherit pkgs;
        inherit (spec) version;
      };
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = env;
      prepare = download selected + ''
        mkdir -p "$HOME/.cache/superroc/${model}"
      '';
      run = ''
        exec ${package}/bin/superroc serve --host 0.0.0.0 --port ${port} llm \
          --model ${models}/superroc/${selected.local_dir}/${selected.checkpoint} --served-model-name ${model} \
          --context ${toString selected.context} --cache-disk "$HOME/.cache/superroc/${model}" \
          ${lib.escapeShellArgs (selected.args or [ ])}
      '';
    };
}
