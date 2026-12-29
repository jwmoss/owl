# vLLM with stable ROCm wheels for Strix Halo, from the kyuz0 toolbox image.
{
  spec = {
    podman = true;
    port = 8133;
    models = {
      qwen36-35b = {
        repo = "cyankiwi/Qwen3.6-35B-A3B-AWQ-4bit";
        revision = "f1e8415c4f29508fe281da4e256df26573213bfd";
        local_dir = "Qwen3.6-35B-A3B-AWQ-4bit";
        required = [
          "config.json"
          "model.safetensors.index.json"
          "tokenizer.json"
        ]
        ++ builtins.genList (i: "model-0000${toString (i + 1)}-of-00006.safetensors") 6;
        context = 131072;
        args = [
          "--tool-call-parser=qwen3_coder"
          "--reasoning-parser=qwen3"
          "--enforce-eager"
        ];
      };
      gpt-oss-120b = {
        repo = "openai/gpt-oss-120b";
        revision = "b5c939de8f754692c1647ca79fbf85e8c1e70f8a";
        local_dir = "gpt-oss-120b";
        exclude = [
          "metal/*"
          "original/*"
        ];
        required = [
          "config.json"
          "model.safetensors.index.json"
          "tokenizer.json"
        ]
        ++ builtins.genList (
          i: "model-000${if i < 10 then "0" else ""}${toString i}-of-00014.safetensors"
        ) 15;
        context = 131072;
        args = [
          "--tool-call-parser=openai"
          "--reasoning-parser=openai_gptoss"
        ];
      };
      qwen35-122b = {
        repo = "cyankiwi/Qwen3.5-122B-A10B-AWQ-4bit";
        revision = "fb0c97deacfc9a140fdbe116702839810508d50f";
        local_dir = "Qwen3.5-122B-A10B-AWQ-4bit";
        required = [
          "config.json"
          "model.safetensors.index.json"
          "tokenizer.json"
        ]
        ++ builtins.genList (
          i: "model-000${if i < 9 then "0" else ""}${toString (i + 1)}-of-00016.safetensors"
        ) 16;
        context = 65536;
        args = [
          "--tool-call-parser=qwen3_coder"
          "--reasoning-parser=qwen3"
          "--enforce-eager"
        ];
      };
    };
    model = "qwen36-35b";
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
      # Tag rocm10.2.0-torch2.14.0-vllm0.36.0.
      image = "docker.io/kyuz0/vllm-therock-gfx1151@sha256:e6976527e3541b8d837111d3c14c0107cd2a359726d33930380b07006f68e04c";
      containerEnv = {
        HF_HUB_OFFLINE = "1";
        VLLM_NO_USAGE_STATS = "1";
        VLLM_ROCM_USE_AITER = "0";
        VLLM_ROCM_USE_AITER_LINEAR = "0";
        XDG_CACHE_HOME = "/cache";
        VLLM_CACHE_ROOT = "/cache/vllm";
        TRITON_CACHE_DIR = "/cache/triton";
        TIKTOKEN_RS_CACHE_DIR = "/cache/tiktoken";
      }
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
        + download selected
        + ''
          mkdir -p "$HOME/.cache/vllm"
          podman image exists ${image} || podman pull ${image}
        '';
      run = podman + ''
        exec podman run --rm --name vllm -p ${port}:8000 \
          --device /dev/kfd --device /dev/dri --group-add keep-groups --ipc=host --ulimit memlock=-1:-1 \
          --security-opt seccomp=unconfined \
          ${lib.escapeShellArgs (lib.mapAttrsToList (k: v: "--env=${k}=${v}") containerEnv)} \
          -v "$HOME/.cache/vllm:/cache" -v ${models}/vllm:/models:ro \
          ${image} vllm serve /models/${selected.local_dir} --host 0.0.0.0 --port 8000 --served-model-name ${model} \
          --max-model-len ${toString selected.context} --max-num-seqs 8 --gpu-memory-utilization 0.85 \
          --attention-backend TRITON_ATTN --enable-auto-tool-choice ${lib.escapeShellArgs selected.args}
      '';
      serviceConfig = {
        ExecStop = pkgs.writeShellScript "stop-vllm" (
          podman + "exec ${podmanPackage}/bin/podman stop -t 60 vllm"
        );
        SuccessExitStatus = [
          137
          143
        ];
        Delegate = true;
      };
    };
}
