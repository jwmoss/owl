# Taranis: a tuned llama.cpp for Qwen3.8-Flash-Next.
{
  spec = {
    port = 8127;
    version = "2026-11-02";
    models.qwen38 = {
      # The files and the revision that upstream measured on Strix Halo.
      repo = "unsloth/Qwen3.8-Flash-Next-GGUF";
      revision = "766911a6b7369840a91dbcd95f9f997acaab6cd6";
      local_dir = "Qwen3.8-Flash-Next-GGUF";
      minFreeGiB = 105;
      include = [
        "UD-IQ4_XS/Qwen3.8-Flash-Next-UD-IQ4_XS-00001-of-00003.gguf"
        "UD-IQ4_XS/Qwen3.8-Flash-Next-UD-IQ4_XS-00002-of-00003.gguf"
        "UD-IQ4_XS/Qwen3.8-Flash-Next-UD-IQ4_XS-00003-of-00003.gguf"
        "MTP/mtp-Qwen3.8-Flash-Next-shared-Q8_0.gguf"
      ];
      draft = "MTP/mtp-Qwen3.8-Flash-Next-shared-Q8_0.gguf";
      context = 131072;
    };
    model = "qwen38";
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
      package = import ./taranis-package.nix { inherit pkgs; };
      dir = "${models}/taranis/${selected.local_dir}";
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = env;
      prepare = needSpace selected + download selected;
      # The flags are from the upstream benchmark setup, but with a longer context and the prompt cache on.
      run = ''
        export XDG_CACHE_HOME="$HOME/.cache/taranis" LLAMA_CACHE="$HOME/.cache/taranis"
        exec ${package}/bin/llama-server -m ${dir}/${builtins.head selected.include} --alias ${model} \
          --host 0.0.0.0 --port ${port} -c ${toString selected.context} --parallel 1 --jinja \
          --threads 8 --threads-batch 8 -b 8192 -ub 8192 -ctk f16 -ctv f16 \
          -dev ROCm0 -ngl all -fa on -fit off --load-mode none --lazy-mode on-direct \
          --spec-type draft-mtp --spec-draft-model ${dir}/${selected.draft} \
          --spec-draft-device ROCm0 --spec-draft-ngl all --spec-draft-n-max 3 \
          --spec-draft-mtp-vocab 65536 --spec-draft-sampling probabilistic \
          ${lib.escapeShellArgs (selected.args or [ ])}
      '';
    };
}
