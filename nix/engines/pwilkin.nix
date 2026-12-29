# pwilkin/strix-halo: llama.cpp with a custom ROCr and HIP that keep PM4 command lists between graph runs.
# The arguments are the ones of upstream's launchers.
{
  spec = {
    port = 8143;
    version = "b0f31f5";
    models = {
      qwen38-27b = {
        sources = [
          {
            repo = "ilintar/qwen3.8-27b-gguf-strix-halo";
            revision = "96c04f96a641f25e56deb3cadefe5399e6b7960b";
            files = [
              "Qwen3.8-27B-IQ4_XS-ALL-IMATRIX-Q8-OUT-MTP.gguf"
              "Qwen3.8-27B-DFlash2-IQ4_XS.gguf"
            ];
          }
          {
            repo = "bartowski/Qwen3.8-27B-GGUF";
            revision = "87410e7b9a5c21e6ca70c0c9cc5237de909fe621";
            files = [
              "mmproj-Qwen3.8-27B-bf16.gguf"
            ];
          }
        ];
        args = [
          "--model"
          "qwen3.8-27b-gguf-strix-halo/Qwen3.8-27B-IQ4_XS-ALL-IMATRIX-Q8-OUT-MTP.gguf"
          "--mmproj"
          "Qwen3.8-27B-GGUF/mmproj-Qwen3.8-27B-bf16.gguf"
          "--mmproj-device"
          "ROCm0"
          "--batch-size"
          "2048"
          "--ubatch-size"
          "512"
          "--spec-type"
          "draft-dflash"
          "--spec-draft-model"
          "qwen3.8-27b-gguf-strix-halo/Qwen3.8-27B-DFlash2-IQ4_XS.gguf"
          "--spec-draft-device"
          "ROCm0"
          "--spec-draft-ngl"
          "99"
          "--spec-draft-n-min"
          "0"
          "--spec-draft-n-max"
          "6"
          "--spec-draft-p-min"
          "0.10"
        ];
        context = 65536;
      };
      qwen38-flash-next = {
        sources = [
          {
            repo = "ilintar/qwen3.8-flash-next-gguf-strix-halo";
            revision = "ba5b0d696d6997d82fcc55ba3f8e6128db6e0311";
            files = [
              "Qwen3.8-Flash-Next-IQ4_NL-PROJFIX-00001-of-00009.gguf"
              "Qwen3.8-Flash-Next-IQ4_NL-PROJFIX-00002-of-00009.gguf"
              "Qwen3.8-Flash-Next-IQ4_NL-PROJFIX-00003-of-00009.gguf"
              "Qwen3.8-Flash-Next-IQ4_NL-PROJFIX-00004-of-00009.gguf"
              "Qwen3.8-Flash-Next-IQ4_NL-PROJFIX-00005-of-00009.gguf"
              "Qwen3.8-Flash-Next-IQ4_NL-PROJFIX-00006-of-00009.gguf"
              "Qwen3.8-Flash-Next-IQ4_NL-PROJFIX-00007-of-00009.gguf"
              "Qwen3.8-Flash-Next-IQ4_NL-PROJFIX-00008-of-00009.gguf"
              "Qwen3.8-Flash-Next-IQ4_NL-PROJFIX-00009-of-00009.gguf"
              "mtp-Qwen3.8-Flash-Next-shared-Q8_0.gguf"
            ];
          }
        ];
        args = [
          "--model"
          "qwen3.8-flash-next-gguf-strix-halo/Qwen3.8-Flash-Next-IQ4_NL-PROJFIX-00001-of-00009.gguf"
          "--lazy-mode"
          "on-direct"
          "--cache-type-k"
          "f16"
          "--cache-type-v"
          "f16"
          "--batch-size"
          "16384"
          "--ubatch-size"
          "16384"
          "--spec-type"
          "draft-mtp"
          "--spec-draft-model"
          "qwen3.8-flash-next-gguf-strix-halo/mtp-Qwen3.8-Flash-Next-shared-Q8_0.gguf"
          "--spec-draft-device"
          "ROCm0"
          "--spec-draft-ngl"
          "99"
          "--spec-draft-n-max"
          "3"
        ];
        context = 65536;
      };
    };
    model = "qwen38-27b";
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
      package = import ./pwilkin-package.nix { inherit pkgs; };
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = env;
      prepare = lib.concatMapStrings download selected.sources;
      # The file names in the arguments are relative to the engine's model directory.
      run = ''
        cd ${models}/pwilkin
        exec ${package}/bin/llama-server --host 0.0.0.0 --port ${port} \
          --alias ${model} --offline --no-ui --metrics --jinja --parallel 1 \
          --device ROCm0 --gpu-layers 999 --flash-attn on --fit off --load-mode none \
          --ctx-size ${toString selected.context} ${lib.escapeShellArgs selected.args}
      '';
    };
}
