# DravenRayne's Deepspire: DeepRiver with more patches. Its default model reads EXL3 experts.
let
  sources = [
    {
      repo = "AtomicChat/DeepSeek-V4.1-Flash-1214-GSQ-RCO-GGUF";
      revision = "253fc5128d161f8824a2f3a52f7335dfdf71685f";
      files = [
        "IQ2_XXS/DeepSeek-V4.1-Flash-1214-GSQ-RCO-IQ2_XXS-00001-of-00007.gguf"
        "IQ2_XXS/DeepSeek-V4.1-Flash-1214-GSQ-RCO-IQ2_XXS-00002-of-00007.gguf"
        "IQ2_XXS/DeepSeek-V4.1-Flash-1214-GSQ-RCO-IQ2_XXS-00003-of-00007.gguf"
        "IQ2_XXS/DeepSeek-V4.1-Flash-1214-GSQ-RCO-IQ2_XXS-00004-of-00007.gguf"
        "IQ2_XXS/DeepSeek-V4.1-Flash-1214-GSQ-RCO-IQ2_XXS-00005-of-00007.gguf"
        "IQ2_XXS/DeepSeek-V4.1-Flash-1214-GSQ-RCO-IQ2_XXS-00006-of-00007.gguf"
        "IQ2_XXS/DeepSeek-V4.1-Flash-1214-GSQ-RCO-IQ2_XXS-00007-of-00007.gguf"
        "mmproj-DeepSeek-V4.1-Flash-1214-BF16.gguf"
      ];
    }
    {
      repo = "MicaQuant/DeepSeek-V4.1-Flash-1214-DSpark-MRE";
      revision = "c9247319d815e366b5ee1ac0a9a9650350c8e113";
      files = [
        "DeepSeek-V4.1-Flash-1214-DSpark-MRE-IQ2_XXS.gguf"
      ];
    }
  ];
  args = [
    "--model"
    "DeepSeek-V4.1-Flash-1214-GSQ-RCO-GGUF/IQ2_XXS/DeepSeek-V4.1-Flash-1214-GSQ-RCO-IQ2_XXS-00001-of-00007.gguf"
    "--mmproj"
    "DeepSeek-V4.1-Flash-1214-GSQ-RCO-GGUF/mmproj-DeepSeek-V4.1-Flash-1214-BF16.gguf"
    "--sessions"
    "1"
    "--stream-experts"
    "--cache-ram-bytes"
    "4294967296"
    "--cache-disk-bytes"
    "34359738368"
    "--think"
    "auto"
    "--reasoning-effort"
    "auto"
    "--speculative"
    "dspark"
    "--dspark-model"
    "DeepSeek-V4.1-Flash-1214-DSpark-MRE/DeepSeek-V4.1-Flash-1214-DSpark-MRE-IQ2_XXS.gguf"
  ];
in
{
  spec = {
    port = 8145;
    version = "0.8.0";
    models = {
      deepseek41 = {
        # The expert file needs 450 GiB while it is made and 340 GiB after that.
        minFreeGiB = 460;
        exl3 = {
          repo = "Mia-AiLab/DeepSeek-V4.1-Flash-1214-One-DGX-Spark";
          revision = "79cfc0c795b7a4035e0ea4f74bc79d8fd47cb7a0";
          local_dir = "DeepSeek-V4.1-Flash-1214-One-DGX-Spark";
          exclude = [ "assets/*" ];
          required = [
            "config.json"
            "dense-00.safetensors"
          ];
          sidecarId = "59d408dfc97775936949c5aaefb2028366b0263d05ab71f202312f14c49f1b71";
        };
        inherit sources;
        sequentialCopy = true;
        args = args ++ [
          "--expert-cache-bytes"
          "85899345920"
          "--exl3-expert-sidecar"
          "exl3-sidecar"
        ];
        context = 1048576;
      };
      deepseek41-iq2 = {
        # The fallback of upstream: the experts come from the GGUF file.
        minFreeGiB = 255;
        inherit sources;
        sequentialCopy = true;
        args = args ++ [
          "--expert-cache-bytes"
          "95907853231"
        ];
        context = 1048576;
      };
    };
    model = "deepseek41";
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
      gufoPackage,
      ...
    }:
    let
      package = import ./deepspire-package.nix { inherit pkgs gufoPackage; };
      main = lib.head selected.sources;
      # The default model reads its experts from an EXL3 file. This machine makes it from another checkpoint.
      sidecar = "${models}/deepspire/exl3-sidecar";
      pack = "${models}/deepspire/${selected.exl3.local_dir}";
      buildSidecar = ''
        if [[ ! -f ${sidecar}/.owl-${selected.exl3.revision} ]]; then
          ${download selected.exl3}
          ${package}/bin/deepspire-build-sidecar --root ${pack} --out ${sidecar} \
            --layers 40 --experts 384 --hidden 5120 --inter 2304
          ${package}/bin/deepspire-verify-sidecar --root ${pack} --sidecar ${sidecar} \
            --expected-sidecar-id ${selected.exl3.sidecarId}
          touch ${sidecar}/.owl-${selected.exl3.revision}
          rm -r ${pack} # The server does not read it.
        fi
      '';
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = {
        DS41_PREFILL_BATCH = "2048";
      }
      // env;
      prepare =
        needSpace {
          inherit (main) revision;
          inherit (selected) minFreeGiB;
          local_dir = baseNameOf main.repo;
        }
        + lib.concatMapStrings download selected.sources
        + lib.optionalString (selected ? exl3) buildSidecar
        + ''
          mkdir -p "$HOME/.cache/deepspire/${model}"
        '';
      # The file names in the arguments are relative to the engine's model directory.
      run = ''
        cd ${models}/deepspire
        exec ${package}/bin/gufo serve --host 0.0.0.0 --port ${port} llm --served-model-name ${model} \
          --context ${toString selected.context} --cache-disk "$HOME/.cache/deepspire/${model}" ${lib.escapeShellArgs selected.args}
      '';
    };
}
