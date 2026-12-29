# vLLM-AMD: vLLM with the vllm-strix kernels, on one machine.
{
  spec = {
    podman = true;
    port = 8132;
    models = {
      inkling2-mini = {
        repo = "thinkingmachines/Inkling-2-Mini";
        revision = "5703cc202c340ac1bfcaa761345d5fd4cfc1d21c";
        local_dir = "Inkling-2-Mini";
        required = [
          "config.json"
          "model-00001-of-00001.safetensors"
          "model.safetensors.index.json"
          "mtp.safetensors"
          "tokenizer.json"
          "tiktoken/tokenizer.model"
        ];
        profile = "inkling2"; # Upstream flags: context 65536, DSpark with 7 draft tokens.
        args = "--enable-auto-tool-choice --tool-call-parser inkling --reasoning-parser inkling";
      };
    };
    model = "inkling2-mini";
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
      # The image of the author is not public. kyuz0 builds this one from commit 0d4018f of vLLM-AMD.
      image = "docker.io/kyuz0/vllm-therock-gfx1151@sha256:bdcaff8709a8f83f18cc26f639aa82d1970389f692e2401a5e3a8569f61a1278";
      containerEnv = {
        ROLE = "single";
        PROFILE = selected.profile;
        MODEL_PATH = "/models/${selected.local_dir}";
        SERVED_NAME = model;
        KV_CACHE_GB = "16";
        EXTRA_ARGS = selected.args;
        HF_HUB_OFFLINE = "1";
        XDG_CACHE_HOME = "/cache";
        VLLM_CACHE_ROOT = "/cache/vllm";
        TRITON_CACHE_DIR = "/cache/triton";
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
          mkdir -p "$HOME/.cache/vllmamd"
          podman image exists ${image} || podman pull ${image}
        '';
      run = podman + ''
        exec podman run --rm --name vllmamd -p ${port}:8080 \
          --device /dev/kfd --device /dev/dri --group-add keep-groups --ipc=host --ulimit memlock=-1:-1 \
          --security-opt seccomp=unconfined \
          ${lib.escapeShellArgs (lib.mapAttrsToList (k: v: "--env=${k}=${v}") containerEnv)} \
          -v "$HOME/.cache/vllmamd:/cache" -v ${models}/vllmamd:/models:ro \
          ${image}
      '';
      serviceConfig = {
        ExecStop = pkgs.writeShellScript "stop-vllmamd" (
          podman + "exec ${podmanPackage}/bin/podman stop -t 60 vllmamd"
        );
        SuccessExitStatus = [
          137
          143
        ];
        Delegate = true;
      };
    };
}
