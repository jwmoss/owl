# Official DeepSeek V4.1 Flash checkpoint. Experts stream from NVMe to the GPU and the NPU.
{
  spec = {
    npu = true; # Load the amdxdna driver.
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
      needSpace,
      ...
    }:
    let
      package = import ./deepstrix-package.nix {
        inherit pkgs;
        inherit (spec) version;
      };
      dir = "${models}/deepstrix/${selected.local_dir}";
      meta = "$HOME/.cache/deepstrix/engram_meta-${selected.revision}.bin";
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = env;
      prepare = needSpace selected + download selected + ''
        if [[ ! -s "${meta}" ]]; then
          ${package}/bin/deepstrix-engram-meta --tokenizer ${dir}/tokenizer.json --output "${meta}.new"
          mv "${meta}.new" "${meta}"
        fi
      '';
      run = ''
        exec ${package}/bin/deepstrix-serve --host 0.0.0.0 --port ${port} \
          --model ${dir} --engram-meta "${meta}" \
          --cache-gib 0 --headroom-gib 12 --engram-cache-mb 512 \
          --max-seq ${toString selected.context} ${lib.escapeShellArgs (selected.args or [ ])}
      '';
    };
}
