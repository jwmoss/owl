# hipEngine: a HIP server without PyTorch. The first start of a model compiles its kernels.
{
  spec = {
    port = 8136;
    models = {
      # Unsloth changed the tensor types on 2026-12-28. hipEngine 0.13.1 was measured with this older revision.
      qwen4-35b = {
        repo = "unsloth/Qwen4-35B-A3B-GGUF";
        revision = "3260a77d6f04ad2a5b227b1915b6a1d148140fad";
        local_dir = "Qwen4-35B-A3B-GGUF";
        include = [
          "UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf"
          "UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf"
          "MTP/mtp-Qwen4-35B-A3B-Q8_0.gguf"
        ];
        model = "UD-Q4_K_XL";
        context = 131072;
      };
      # The n-gram table (27 GiB) stays on disk and is read through mmap.
      qwen38-flash-next = {
        repo = "unsloth/Qwen3.8-Flash-Next-GGUF";
        revision = "f5d175de2cf7f720d45d6064019a81fcf056e986";
        local_dir = "Qwen3.8-Flash-Next-GGUF";
        minFreeGiB = 125; # The files are 108 GiB.
        include = [
          "UD-Q4_K_XL/Qwen3.8-Flash-Next-UD-Q4_K_XL-00001-of-00004.gguf"
          "UD-Q4_K_XL/Qwen3.8-Flash-Next-UD-Q4_K_XL-00002-of-00004.gguf"
          "UD-Q4_K_XL/Qwen3.8-Flash-Next-UD-Q4_K_XL-00003-of-00004.gguf"
          "UD-Q4_K_XL/Qwen3.8-Flash-Next-UD-Q4_K_XL-00004-of-00004.gguf"
          "MTP/mtp-Qwen3.8-Flash-Next-Q8_0.gguf"
        ];
        model = "UD-Q4_K_XL";
        context = 65536;
      };
      nemochonk-nano = {
        repo = "mistralai/NemoChonk-Nano-95B-A7B-Preview";
        revision = "001e8a39c5a0559a4da5683056bcc5547f0a2a18";
        local_dir = "NemoChonk-Nano-95B-A7B-Preview";
        required = [
          "consolidated-00001-of-00004.safetensors"
          "consolidated-00002-of-00004.safetensors"
          "consolidated-00003-of-00004.safetensors"
          "consolidated-00004-of-00004.safetensors"
          "consolidated.safetensors.index.json"
          "params.json"
          "tekken.json"
        ];
        model = ".";
        context = 131072;
      };
    };
    model = "qwen4-35b";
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
      package = import ./hipengine-package.nix { inherit pkgs; };
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = env;
      prepare = lib.optionalString (selected ? minFreeGiB) (needSpace selected) + download selected;
      # An MTP head in the MTP folder loads without a flag.
      run = ''
        exec ${package}/bin/hipengine serve --host 0.0.0.0 --port ${port} \
          --model ${models}/hipengine/${selected.local_dir}/${selected.model} \
          --served-model-name ${model} --backend hip_gfx1151 \
          --max-context-tokens ${toString selected.context} ${lib.escapeShellArgs (selected.args or [ ])}
      '';
    };
}
