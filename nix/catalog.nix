{
  halogen = {
    port = 8731;
    models = rec {
      stock = {
        repo = "peonist-ai/halogen-qwen3.8-flash-next";
        revision = "1dbe404dfa8efa8c1403cd5e263efb2a44187fb0";
        exclude = [
          "*w4b*"
          "*ht43*"
        ];
        checkpoint = "qwen38-flash-next-v2.hgn";
        vision = "qwen38-flash-next-vision.hgn";
        needs_stock = true;
        env = {
          HALOGEN_TEMPERATURE = "1.0";
          HALOGEN_TOP_P = "0.95";
          HALOGEN_TOP_K = "20";
        };
      };
      long = stock // {
        needs_stock = false; # This profile already downloads the stock files.
        env = stock.env // {
          HALOGEN_ROPE_YARN = "4";
          HALOGEN_CTX = "1048576";
          HALOGEN_KV_POOL_POSITIONS = "1048576";
          HALOGEN_MAX_TOK = "16384";
        };
      };
      abliterated = {
        repo = "Quat3rnion/halogen-qwen3.8-flash-next-v2-abliterated";
        revision = "e7783c5822dfda2785a0f5b435abf54df89fe8ee";
        include = [ "qwen38-flash-next-v2-abliterated.hgn" ];
        checkpoint = "qwen38-flash-next-v2-abliterated.hgn";
        vision = "qwen38-flash-next-vision.hgn";
        needs_stock = true;
        env = {
          HALOGEN_TEMPERATURE = "1.0";
          HALOGEN_TOP_P = "0.95";
          HALOGEN_TOP_K = "20";
        };
        sha256 = "7bbac319851b500639462133085156b4f998dec562f511e65ca1c14d7af5163e";
      };
      "27b" = {
        repo = "peonist-ai/halogen-qwen3.8-27b-ht4";
        revision = "19c0abc8752b615e4ab733765bb74eaa79346e5a";
        include = [
          "qwen38-27b-ht4.hgn"
          "qwen38-27b-vision.hgn"
          "tokenizer/*"
        ];
        local_dir = "27b";
        checkpoint = "27b/qwen38-27b-ht4.hgn";
        vision = "27b/qwen38-27b-vision.hgn";
        needs_stock = false;
      };
      qwen4 = {
        repo = "peonist-ai/halogen-qwen4-35b-a3b-ht4";
        revision = "4d08e8b145e2f489d1e1490002d3bcc53a54885c";
        include = [
          "qwen4-35b-a3b-ht4.hgn"
          "qwen4-35b-a3b-ht4-ngram.hgn"
          "qwen4-35b-a3b-drafter-v2.hgn"
          "qwen4-35b-a3b-vision.hgn"
          "tokenizer/*"
        ];
        local_dir = "qwen4";
        checkpoint = "qwen4/qwen4-35b-a3b-ht4.hgn";
        vision = "qwen4/qwen4-35b-a3b-vision.hgn";
        needs_stock = false;
      };
      inkling = {
        repo = "peonist-ai/halogen-inkling-2-mini";
        revision = "f9f58b0a1b9bf422bd644812f40b68d2379c7cdc";
        include = [
          "inkling2-mini.hgn"
          "inkling2-mini-mtp.hgn"
          "inkling2-mini-mtp-vmap.bin"
          "inkling2-mini-vision.hgn"
          "tokenizer/*"
        ];
        local_dir = "inkling";
        checkpoint = "inkling/inkling2-mini.hgn";
        image = "ghcr.io/peonist-ai/halogen-flash-server:0.20.7-inkling-preview";
        podman_args = [
          "--security-opt"
          "seccomp=unconfined"
        ];
        needs_stock = false;
      };
      flint = {
        repo = "RecursiveSI/flint-v1.1-int4";
        revision = "9f9dcd02462e03e17d9a6c6ecee4885fde852697";
        local_dir = "flint-v1.1-int4";
        checkpoint = "";
        required = [
          "config.json"
          "tokenizer.json"
        ]
        ++ builtins.genList (i: "model-0000${toString i}.safetensors") 5;
        image = "ghcr.io/peonist-ai/halogen-flash-server:0.21.0-flint-preview";
        env = {
          HALOGEN_SERVE_MODEL = "flint";
        };
        needs_stock = false;
      };
    };
    model = "stock";
    version = "v0.26.0";
    fabricSha256 = "0dbd47c15f1002e0a8997ec7070e96f3e009125068eab8eccbbd49424a594f5a";
  };
  crucible = {
    port = 8790;
    models = {
      nemochonk = {
        repo = "mistralai/NemoChonk-Nano-95B-A7B-Preview";
        revision = "9cd610c3f4de49ebdaed5ca745acee74757713d6";
        local_dir = "nemochonk";
        required = [
          "params.json"
          "tekken.json"
          "consolidated.safetensors.index.json"
        ]
        ++ builtins.genList (i: "consolidated-0000${toString (i + 1)}-of-00004.safetensors") 4;
        extra = [
          {
            repo = "jaedynch/NemoChonk-Nano-95B-A7B-EXL3-full-k54";
            revision = "5ee92c6adbe501a6d158f3af1b174dc5d4ad2442";
            local_dir = "nemochonk-full-k54";
            required = [
              "trunk.safetensors"
              "trunk.safetensors.index.json"
            ];
          }
        ];
        args = [
          "--trunk"
          "/models/nemochonk-full-k54"
        ];
        context = 262144;
      };
      qwen4 = {
        repo = "heni86/Qwen4-35B-A3B-exl3-4.0bpw-hq";
        revision = "dcb026fade48763e2fa70eb56e6fb477589dee81";
        local_dir = "qwen4";
        required = [
          "config.json"
          "tokenizer.json"
          "model.safetensors.index.json"
          "ngram_embedding.safetensors"
        ]
        ++ builtins.genList (i: "model-0000${toString (i + 1)}-of-00003.safetensors") 3;
        context = 262144;
      };
    };
    model = "nemochonk";
    version = "v0.61.0";
    imageDigest = "sha256:3ee0c989b3a690dd75fa988c4b2970293c48fface81d5cfb0d802f000a82be32";
  };
  maya = {
    port = 8080;
    models = {
      deepseek = {
        model = [ "deepseek-1214-maya-xs" ];
        vram_reserve_mib = 16384;
      };
      glm = {
        model = [ "glm-maya-s" ];
      };
      glm-derisked = {
        model = [
          "glm-maya-m-derisked"
          "--env"
          "MAYA_GLM_RAM_HEADROOM_GB=8"
        ];
        context = 262144;
      };
      hy4 = {
        model = [ "hy4-flash-maya-l" ];
      };
      inkling = {
        model = [ "inkling-2-mini" ];
      };
      qwen4 = {
        model = [
          "qwen4-ud-q4_k_xl"
          "--drafting"
          "mtp"
        ];
      };
    };
    model = "deepseek";
  };
  gufo = {
    port = 8082;
    models = {
      qwen4 = {
        sources = [
          {
            repo = "unsloth/Qwen4-35B-A3B-GGUF";
            revision = "3260a77d6f04ad2a5b227b1915b6a1d148140fad";
            files = [
              "UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf"
              "UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf"
              "mmproj-BF16.gguf"
            ];
          }
          {
            repo = "gufo-org/Qwen4-35B-A3B-DFlash2-GGUF";
            revision = "66d7eb473e4a26ce6331e7cf78a2551b439e341a";
            files = [ "Qwen4-35B-A3B-DFlash2-Q4_K_M.gguf" ];
          }
        ];
        args = [
          "--model"
          "gufo/Qwen4-35B-A3B-GGUF/UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf"
          "--mmproj"
          "gufo/Qwen4-35B-A3B-GGUF/mmproj-BF16.gguf"
          "--speculative"
          "dflash2"
          "--dflash-model"
          "gufo/Qwen4-35B-A3B-DFlash2-GGUF/Qwen4-35B-A3B-DFlash2-Q4_K_M.gguf"
        ];
        context = 262144;
      };
      "qwen4-abliterated" = {
        sources = [
          {
            repo = "SC117/Qwen4-35B-A3B-abliterated-UD-GGUF";
            revision = "f0341d188c5a9b7b1189705216afc071a94646c7";
            files = [
              "UD-Q4_K_XL/Qwen4-35B-A3B-abliterated-UD-Q4_K_XL-00001-of-00002.gguf"
              "UD-Q4_K_XL/Qwen4-35B-A3B-abliterated-UD-Q4_K_XL-00002-of-00002.gguf"
              "mmproj-BF16.gguf"
            ];
          }
          {
            repo = "gufo-org/Qwen4-35B-A3B-DFlash2-GGUF";
            revision = "66d7eb473e4a26ce6331e7cf78a2551b439e341a";
            files = [ "Qwen4-35B-A3B-DFlash2-Q4_K_M.gguf" ];
          }
        ];
        args = [
          "--model"
          "gufo/Qwen4-35B-A3B-abliterated-UD-GGUF/UD-Q4_K_XL/Qwen4-35B-A3B-abliterated-UD-Q4_K_XL-00001-of-00002.gguf"
          "--mmproj"
          "gufo/Qwen4-35B-A3B-abliterated-UD-GGUF/mmproj-BF16.gguf"
          "--speculative"
          "dflash2"
          "--dflash-model"
          "gufo/Qwen4-35B-A3B-DFlash2-GGUF/Qwen4-35B-A3B-DFlash2-Q4_K_M.gguf"
        ];
        context = 262144;
      };
      deepseek41 = {
        sequentialCopy = true;
        sources = [
          {
            repo = "unsloth/DeepSeek-V4.1-Flash-1214-GGUF";
            revision = "d84dcdef7b153330554f89c54070152486b12b8f";
            files = [
              "UD-IQ2_XXS/DeepSeek-V4.1-Flash-1214-UD-IQ2_XXS-00001-of-00006.gguf"
              "UD-IQ2_XXS/DeepSeek-V4.1-Flash-1214-UD-IQ2_XXS-00002-of-00006.gguf"
              "UD-IQ2_XXS/DeepSeek-V4.1-Flash-1214-UD-IQ2_XXS-00003-of-00006.gguf"
              "UD-IQ2_XXS/DeepSeek-V4.1-Flash-1214-UD-IQ2_XXS-00004-of-00006.gguf"
              "UD-IQ2_XXS/DeepSeek-V4.1-Flash-1214-UD-IQ2_XXS-00005-of-00006.gguf"
              "UD-IQ2_XXS/DeepSeek-V4.1-Flash-1214-UD-IQ2_XXS-00006-of-00006.gguf"
              "mmproj-BF16.gguf"
            ];
          }
          {
            repo = "Lucebox/DeepSeek-V4.1-Flash-1214-ROCMFP-GGUF";
            revision = "8b218357ba980f6f20a235683ab4084b402a58a3";
            files = [ "DeepSeek-V4.1-Flash-1214-DSpark-draft-Q2K-Q4K.gguf" ];
          }
        ];
        args = [
          "--model"
          "gufo/DeepSeek-V4.1-Flash-1214-GGUF/UD-IQ2_XXS/DeepSeek-V4.1-Flash-1214-UD-IQ2_XXS-00001-of-00006.gguf"
          "--mmproj"
          "gufo/DeepSeek-V4.1-Flash-1214-GGUF/mmproj-BF16.gguf"
          # Gufo's 128 GiB Strix Halo profile streams experts through a 92 GiB cache.
          "--stream-experts"
          "--expert-cache-bytes"
          "98784247808"
          "--sessions"
          "1"
          "--speculative"
          "dspark"
          "--dspark-model"
          "gufo/DeepSeek-V4.1-Flash-1214-ROCMFP-GGUF/DeepSeek-V4.1-Flash-1214-DSpark-draft-Q2K-Q4K.gguf"
        ];
        context = 131072;
      };
    };
    model = "qwen4";
  };
  deepstrix = {
    port = 8000;
    # v0.0.2 can hang on tool calls: https://github.com/HawgAuto/DeepStrix/issues/2
    version = "0.0.1";
    models = {
      deepseek41 = {
        repo = "deepseek-ai/DeepSeek-V4.1-Flash-1214";
        revision = "1589ebaad349c28fa53ee02584ff0b48c1728522";
        local_dir = "DeepSeek-V4.1-Flash-1214";
        minFreeGiB = 490; # The checkpoint is 476 GiB.
        exclude = [
          "assets/*"
          "inference/*"
        ];
        required = [
          "config.json"
          "tokenizer.json"
          "encoding/encoding.py"
          "model.safetensors.index.json"
        ]
        ++ builtins.genList (
          i: "model-${builtins.substring (builtins.stringLength (toString (i + 1))) 5 "00000"}${toString (i + 1)}-of-00048.safetensors"
        ) 48;
        context = 131072;
      };
    };
    model = "deepseek41";
  };
}
