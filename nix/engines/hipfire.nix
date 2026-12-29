# Hipfire. Rust engine with hand-written RDNA kernels and its own MQ model files.
{
  spec = {
    port = 8102;
    version = "0.4.8";
    models = {
      # Qwen Community License 1.0. Not a gated repository. 93 GiB with the 4-bit embedding rows.
      flash-next = {
        repo = "hipfire-models/qwen3.8-flash-next";
        revision = "21381aa3f159cf8567aa180126d71b9349ae8b1b";
        local_dir = "flash-next";
        include = [
          "qwen3.8-flash-next-base.mq4-xts"
          "qwen3.8-flash-next.ple-q4"
        ];
        tag = "qwen3.8:flash-next";
        context = 32768;
      };
      # Apache-2.0.
      "27b" = {
        repo = "hipfire-models/qwen3.8-27b";
        revision = "f83b9e3c77f7694ac2b4bb9bafab6b3eeb1d74e2";
        local_dir = "27b";
        include = [
          "qwen3.8-27b.mq4-xts"
          "qwen3.8-27b.mtp"
          "qwen3.8-27b-vision.hfq"
          "qwen38-27b-dflash-mq4.hfq"
        ];
        tag = "qwen3.8:27b-mq4-xts";
        context = 131072;
      };
    };
    model = "27b";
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
      package = import ./hipfire-package.nix {
        inherit pkgs;
        inherit (spec) version;
      };
    in
    {
      path = [ pkgs.huggingface-cli ];
      # Use the model list in the package. By default Hipfire downloads a new list from GitHub each day.
      environment = {
        HIPFIRE_NO_REGISTRY_FETCH = "1";
      }
      // env;
      # Hipfire finds a model and its extra files by tag in $HIPFIRE_HOME/models.
      prepare = download selected + ''
        ln -sfn ${models}/hipfire/${selected.local_dir} "$HOME/.cache/hipfire/models"
      '';
      run = ''
        export HIPFIRE_HOME="$HOME/.cache/hipfire"
        exec ${package}/bin/hipfire serve 0.0.0.0:${port} --model ${selected.tag} \
          --max-seq ${toString selected.context} --idle-timeout 0 ${
            lib.escapeShellArgs (selected.args or [ ])
          }
      '';
    };
}
