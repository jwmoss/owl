# ExLlamaV3 fork with HIP kernels for Strix Halo. TabbyAPI is its OpenAI server.
{
  spec = {
    port = 8135;
    models = {
      qwen38-flash-next = {
        repo = "turboderp/Qwen3.8-Flash-Next-exl3";
        revision = "69e33439ae950f17bcbe95c98f117d80f759ab6d"; # Branch 3.05bpw_h5_ng5.
        # TabbyAPI uses the folder name as the model name.
        local_dir = "qwen38-flash-next";
        exclude = [ "qbench_*" ];
        required = [
          "config.json"
          "quantization_config.json"
          "tokenizer.json"
          "chat_template.jinja"
          "model.safetensors.index.json"
          "ngram_embedding.safetensors"
          "mtp_hyper_connection_mixer_patch.safetensors"
        ]
        ++ builtins.genList (i: "model-0000${toString (i + 1)}-of-00007.safetensors") 7;
        context = 131072;
        args = [
          "--cache-mode"
          "Q4"
          "--chunk-size"
          "512"
          "--draft-mode"
          "mtp"
          "--draft-num-tokens"
          "3"
          "--dynamic-draft"
          "true"
        ];
      };
    };
    model = "qwen38-flash-next";
  };
  engine =
    {
      pkgs,
      lib,
      selected,
      models,
      port,
      env,
      download,
      ...
    }:
    let
      package = import ./exllamav3-package.nix { inherit pkgs; };
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = {
        # Upstream measured these on Strix Halo. EXL3_HIP_SKINNY_GEMM and EXL3_HIP_GR_MIX_Q8 default to 1 on ROCm.
        EXL3_MOE_CFG = "2";
        EXL3_HIP_PREFILL_MIN_ROWS = "2";
      }
      // env;
      prepare = download selected;
      # The working folder has no config.yml, so only these arguments apply. With no login, only local web pages can call the API.
      run = ''
        export HF_HUB_OFFLINE=1 TRITON_HOME="$HOME/.cache/exllamav3/triton" TRITON_CACHE_DIR="$HOME/.cache/exllamav3/triton"
        cd "$HOME/.cache/exllamav3"
        ln -sfn ${package}/share/tabbyapi/sampler_overrides sampler_overrides
        exec ${package}/bin/tabbyapi --host 0.0.0.0 --port ${port} --disable-auth true \
          --allowed-origins http://localhost:${port} --disable-fetch-requests true \
          --model-dir ${models}/exllamav3 --model-name ${selected.local_dir} \
          --max-seq-len ${toString selected.context} --cache-size ${toString selected.context} \
          ${lib.escapeShellArgs selected.args}
      '';
    };
}
