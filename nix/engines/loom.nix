# loom-serve from ROCm/hrx-system. It compiles a published model card and serves its GGUF weights on the GPU.
{
  spec = {
    port = 8121;
    version = "0.3.0";
    # Each repo is a small card. Its lock file pins the weights by revision, size and SHA-256.
    models = {
      qwen4 = {
        repo = "loom-fun/Qwen-Qwen4-35B-A3B-loom";
        revision = "b3db17de10560f6b5001dbe9f8297e15a4773de3";
        local_dir = "Qwen4-35B-A3B-Q4_K_M";
        preset = "chat"; # 1M context. Greedy decoding only.
        minFreeGiB = 52;
        args = [ "--memory_bytes=83000000000" ];
      };
      nemochonk = {
        repo = "loom-fun/NemoChonk-Nano-95B-A7B-Preview-loom";
        revision = "511734afafb9d92a3eac6d004f02a11179a0d79b";
        local_dir = "NemoChonk-Nano-95B-UD-Q4_K_XL";
        preset = "chat-256k";
        minFreeGiB = 72;
      };
      qwen38 = {
        repo = "loom-fun/unsloth-Qwen3.8-Flash-Next-loom";
        revision = "400d4b0f9bd1b8b0a00ca8c9f0c38386de68b8c6";
        local_dir = "Qwen3.8-Flash-Next-UD-Q4_K_XL";
        preset = "vision-mtp"; # 256K context
        minFreeGiB = 125;
        args = [ "--pool_backing=fixed" ];
      };
    };
    model = "qwen4";
  };
  engine =
    {
      pkgs,
      lib,
      selected,
      models,
      port,
      env,
      needSpace,
      ...
    }:
    let
      package = import ./loom-package.nix { inherit pkgs; };
      dir = "${models}/loom/${selected.local_dir}";
      stamp = "${dir}/.owl-${selected.revision}";
    in
    {
      environment = env;
      # loom-fetch makes hard links from this cache. The backup skips the cache because of its name (.*.??????).
      prepare = needSpace selected + ''
        if [[ ! -f ${stamp} ]]; then
          HF_HOME=${models}/loom/.hf.shared ${package}/bin/loom-fetch --no-input \
            huggingface:${selected.repo}:${selected.preset}@${selected.revision} --output ${dir}
          test -s ${dir}/model.json
          touch ${stamp}
        fi
      '';
      run = ''
        exec ${package}/bin/loom-serve --listen=0.0.0.0:${port} --model=${dir} \
          '--device=amdgpu://?completion_spin_ns=4294967295' ${lib.escapeShellArgs (selected.args or [ ])}
      '';
    };
}
