# strix-halo-engine-lab: Qwen3.8 Flash Next on one GPU with a distilled MTP drafter.
{
  spec = {
    port = 8117;
    version = "0-unstable-2026-12-29";
    models.qwen38-flash-next = {
      repo = "hyukudan/Qwen3.8-Flash-Next-GGUF-mirror";
      revision = "b056e49fcdf2f3251f956c8a89512397e2d2470d";
      local_dir = "Qwen3.8-Flash-Next-shards";
      # The four files are 104 GiB. The engine reads one merged file, so the first start needs the space two times.
      minFreeGiB = 225;
      context = 36864;
      include = builtins.genList (
        i: "UD-Q4_K_XL/Qwen3.8-Flash-Next-UD-Q4_K_XL-0000${toString (i + 1)}-of-00004.gguf"
      ) 4;
      drafter = {
        repo = "hyukudan/Qwen3.8-Flash-Next-MTP-distillG-Q8_0";
        revision = "1233b2ca95ed5d6f927a3573c3ce5838e52a33c7";
        local_dir = "Qwen3.8-Flash-Next";
        include = [ "mtp-Qwen3.8-Flash-Next-shared-distillG-Q8_0.gguf" ];
      };
    };
    model = "qwen38-flash-next";
  };
  engine =
    {
      pkgs,
      spec,
      selected,
      models,
      port,
      env,
      download,
      needSpace,
      ...
    }:
    let
      package = import ./enginelab-package.nix {
        inherit pkgs;
        inherit (spec) version;
      };
      shards = "${models}/enginelab/${selected.local_dir}";
      dir = "${models}/enginelab/${selected.drafter.local_dir}";
      merged = "${dir}/Qwen3.8-Flash-Next-UD-Q4_K_XL.gguf";
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = env;
      # The engine finds the drafter and draft-vocab next to the model.
      prepare = ''
        if [[ ! -s ${merged} ]]; then
          ${needSpace selected}
          ${download selected}
          mkdir -p ${dir}
          rm -f ${merged}.new
          ${pkgs.llama-cpp}/bin/llama-gguf-split --merge ${shards}/${builtins.head selected.include} ${merged}.new
          echo "8003d03db822cb089ab55caa5fff0f82f6f4199fe6ac58368bc9989365b6f8c2  "${merged}.new | sha256sum --check
          mv ${merged}.new ${merged}
          rm -r ${shards}
        fi
        ${download selected.drafter}
        ln -sfn ${package}/share/strix/draft-vocab ${dir}/draft-vocab
      '';
      run = ''
        export XDG_CACHE_HOME="$HOME/.cache/enginelab"
        exec ${package}/bin/strix-serve --model qwen3.8-flash-next --backend hip --profile fast \
          --asset ${merged} --bind 0.0.0.0 --port ${port} \
          -- --context ${toString selected.context}
      '';
    };
}
