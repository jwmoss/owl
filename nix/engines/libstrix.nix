# libstrix: a vLLM fork with a plugin of kernels for Strix Halo, from the upstream image.
{
  spec = {
    podman = true;
    port = 8131;
    models = {
      qwen4-35b = {
        repo = "asf0/Qwen4-35B-A3B-Strix-W4-G16";
        revision = "3b0de3fe8fea9c2a58c346af2989a6e47046d34f";
        local_dir = "Qwen4-35B-A3B-Strix-W4-G16";
        required = [
          "config.json"
          "model.safetensors.index.json"
          "model-ngram-extra.safetensors"
          "tiktoken.model"
          "tokenization_qwen4.py"
        ]
        ++ builtins.genList (i: "model-w4a16-0000${toString (i + 1)}-of-00006.safetensors") 6;
        extra = [
          {
            repo = "asf0/Qwen4-35B-A3B-Strix-Overlays";
            revision = "210e386bd44dd5e34ab64b6829aeeaa6982a187e";
            local_dir = "Qwen4-35B-A3B-Strix-Overlays";
            required = [ "qwen4-mtp-d5.safetensors" ];
          }
        ];
        env = {
          MTP = "2";
          STRIX_LM_HEAD_W8 = "w4rescore";
          STRIX_QWEN4_MTP_OVERLAY = "/models/Qwen4-35B-A3B-Strix-Overlays/qwen4-mtp-d5.safetensors";
        };
        context = 131072;
        # The tokenizer is Python code in the pinned model repository.
        args = [
          "--trust-remote-code"
          "--mm-encoder-attn-backend=TRITON_ATTN"
          ''--engram-config={"disk_offload": false, "cpu_offload": false}''
          "--kv-cache-dtype=fp8"
          "--max-num-batched-tokens=16384"
          "--tool-call-parser=qwen4"
          "--reasoning-parser=qwen4"
          ''--override-generation-config={"temperature": 1.0, "top_p": 0.95, "top_k": 20}''
        ];
      };
      nemochonk-nano = {
        repo = "asf0/NemoChonk-Nano-95B-Strix-W4";
        revision = "5b0686ee80c500f04e45cfb2ab93f39656df5b1b";
        local_dir = "NemoChonk-Nano-95B-Strix-W4";
        required = [
          "params.json"
          "tekken.json"
          "consolidated.safetensors.index.json"
        ]
        ++ builtins.genList (i: "consolidated-0000${toString (i + 1)}-of-00003.safetensors") 3;
        extra = [
          {
            repo = "asf0/NemoChonk-Nano-95B-Strix-Overlays";
            revision = "9cc0ff3fe176c559486c928a6e3ad49919f88f0e";
            local_dir = "NemoChonk-Nano-95B-Strix-Overlays";
            include = [ "nemochonk-mtp-d5.safetensors" ];
          }
        ];
        env = {
          MTP = "2";
          STRIX_LM_HEAD_W8 = "w4rescore";
          STRIX_MISTRAL5_MTP_OVERLAY = "/models/NemoChonk-Nano-95B-Strix-Overlays/nemochonk-mtp-d5.safetensors";
        };
        context = 131072;
        args = [
          "--tokenizer-mode=mistral"
          "--config-format=mistral"
          "--load-format=mistral"
          "--safetensors-load-strategy=lazy"
          "--kv-cache-dtype=auto"
          "--max-num-batched-tokens=8192"
          "--tool-call-parser=mistral"
          "--reasoning-parser=mistral"
          ''--override-generation-config={"temperature": 1.0, "top_p": 1.0, "min_p": 0.005}''
        ];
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
      podman,
      waitForRuntimeDir,
      podmanPackage,
      ...
    }:
    let
      # Release 0.3.6.
      image = "ghcr.io/asf0/strix-vllm@sha256:c7bc5c0643159ef8e71a04d1f376028f0dcf4d2ea9ece626e21c68b864794788";
      containerEnv = {
        SERVED_MODEL_NAME = model;
        HF_HUB_OFFLINE = "1";
        VLLM_NO_USAGE_STATS = "1";
      }
      // selected.env
      // env;
    in
    {
      path = [
        podmanPackage
        pkgs.huggingface-cli
      ];
      prepare =
        podman
        + waitForRuntimeDir
        + lib.concatMapStrings download ([ selected ] ++ (selected.extra or [ ]))
        + ''
          mkdir -p "$HOME/.cache/libstrix"
          podman image exists ${image} || podman pull ${image}
        '';
      run = podman + ''
        exec podman run --rm --name libstrix -p ${port}:8000 \
          --device /dev/kfd --device /dev/dri --group-add keep-groups --ipc=host --ulimit memlock=-1:-1 \
          --security-opt seccomp=unconfined \
          ${lib.escapeShellArgs (lib.mapAttrsToList (k: v: "--env=${k}=${v}") containerEnv)} \
          -v "$HOME/.cache/libstrix:/cache" -v ${models}/libstrix:/models:ro \
          ${image} /models/${selected.local_dir} --gpu-memory-utilization=0.80 \
          --max-model-len=${toString selected.context} --max-num-seqs=8 --enable-auto-tool-choice \
          ${lib.escapeShellArgs selected.args}
      '';
      serviceConfig = {
        ExecStop = pkgs.writeShellScript "stop-libstrix" (
          podman + "exec ${podmanPackage}/bin/podman stop -t 60 libstrix"
        );
        SuccessExitStatus = [
          137
          143
        ];
        Delegate = true;
      };
    };
}
