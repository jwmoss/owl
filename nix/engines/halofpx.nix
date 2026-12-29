# HaloFPX: a llama.cpp fork with ROCmFP4 tensors for Vulkan. Owl runs its server without the Python wrapper.
{
  spec = {
    port = 8137;
    models = {
      ornith15-35b = {
        repo = "julianmb/Ornith-1.5-35B-A3B-ROCmFP4-GGUF";
        revision = "84a8c0e222bfa47c41e5fd2d526206ad646e72ce";
        local_dir = "Ornith-1.5-35B-A3B-ROCmFP4-GGUF";
        include = [
          "Ornith-1.5-35B-A3B-ROCmFP4.gguf"
          "mmproj-Ornith-1.5-35B-BF16.gguf"
        ];
        file = "Ornith-1.5-35B-A3B-ROCmFP4.gguf";
        mmproj = "mmproj-Ornith-1.5-35B-BF16.gguf";
        context = 131072;
        # The model card says to keep the draft at 2 tokens. Longer drafts give unstable text.
        args = [
          "--spec-draft-n-max"
          "2"
          "--spec-draft-p-min"
          "0.6"
        ];
      };
      qwen38-27b = {
        repo = "julianmb/Qwen-3.8-27B-ROCmFP4-FAST-GGUF";
        revision = "1e67b67e0e23324a29a7a4449279685fac364b37";
        local_dir = "Qwen-3.8-27B-ROCmFP4-FAST-GGUF";
        include = [ "Qwen3.8-27B-ROCmFP4-FAST.gguf" ];
        file = "Qwen3.8-27B-ROCmFP4-FAST.gguf";
        context = 131072;
        args = [
          "--spec-draft-n-max"
          "4"
        ];
      };
    };
    model = "ornith15-35b";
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
      ...
    }:
    let
      package = import ./halofpx-package.nix { inherit pkgs; };
      dir = "${models}/halofpx/${selected.local_dir}";
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = env;
      prepare = download selected;
      run = ''
        export MESA_SHADER_CACHE_DIR="$HOME/.cache/halofpx"
        exec ${package}/bin/llama-server --host 0.0.0.0 --port ${port} --alias ${model} \
          -m ${dir}/${selected.file} ${
            lib.optionalString (selected ? mmproj) "-mm ${dir}/${selected.mmproj}"
          } \
          -c ${toString selected.context} -np 1 -ngl 99 -fa on -b 2048 -ub 1024 -ctk q8_0 -ctv q8_0 \
          --jinja --spec-type draft-mtp ${lib.escapeShellArgs selected.args}
      '';
    };
}
