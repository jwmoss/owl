# Kyojin. ExLlamaV3 fork with ROCm kernels for EXL3 packs. It compiles some GPU kernels at the first start.
{
  spec = {
    port = 8101;
    version = "1.9.3";
    models = {
      # MIT.
      glm = {
        repo = "yamz-labs/GLM-5.3-Flash-EXL3-Yamz";
        revision = "e1c5c9752c4e35e5a06d6b32fef8025a4b3fd8c2";
        local_dir = "glm";
        exclude = [
          "assets/*"
          "uncensor-preset/*"
        ];
        required = [
          "config.json"
          "tokenizer.json"
          "model.safetensors.index.json"
          "mtp_eh_proj.st"
          "draft2s.st"
        ]
        ++ builtins.genList (
          i: "model-000${if i < 9 then "0" else ""}${toString (i + 1)}-of-00012.safetensors"
        ) 12;
        server = "glm";
        args = [
          "--num-draft"
          "2"
        ];
        context = 131072;
      };
      # Qwen Community License 1.0. Not a gated repository. The n-gram table streams from the SSD.
      qwen38 = {
        repo = "yamz-labs/Qwen3.8-Flash-Next-EXL3-Yamz";
        revision = "247ef39b06ff0b0fcba76026429e191b44e0e1f8";
        local_dir = "qwen38";
        exclude = [
          "assets/*"
          "uncensor-preset/*"
          "uncensor-think/*"
        ];
        required = [
          "config.json"
          "tokenizer.json"
          "model.safetensors.index.json"
          "ngram_embedding.safetensors"
          "hc_gs_sidecar.safetensors"
          "draft2s.st"
        ]
        ++ builtins.genList (i: "model-0000${toString (i + 1)}-of-00009.safetensors") 9;
        server = "qwen";
        context = 131072;
      };
    };
    model = "glm";
  };
  engine =
    {
      pkgs,
      lib,
      spec,
      selected,
      models,
      port,
      env,
      download,
      ...
    }:
    let
      package = import ./kyojin-package.nix {
        inherit pkgs;
        inherit (spec) version;
      };
    in
    {
      # The server compiles small C helpers with gcc and GPU kernels with the hipcc in the package.
      path = [
        pkgs.huggingface-cli
        pkgs.gcc
        pkgs.ninja
      ];
      environment = env;
      prepare = download selected;
      # Kyojin writes compiled kernels, tuning results and saved chats below $HOME.
      run = ''
        export HOME="$HOME/.cache/kyojin"
        exec ${package}/bin/kyojin-serve-${selected.server} --host 0.0.0.0 --port ${port} \
          --model ${models}/kyojin/${selected.local_dir} -c ${toString selected.context} \
          ${lib.escapeShellArgs (selected.args or [ ])}
      '';
    };
}
