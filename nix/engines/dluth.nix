# Dlúth: a Rust engine with ahead-of-time HIP kernels for gfx1151. It serves NemoChonk Nano 95B.
{
  spec = {
    port = 8149;
    version = "0.1.13";
    models = {
      nemochonk-nano = {
        # The Mistral license limits large commercial use.
        repo = "mistralai/NemoChonk-Nano-95B-A7B-Preview";
        revision = "001e8a39c5a0559a4da5683056bcc5547f0a2a18";
        local_dir = "NemoChonk-Nano-95B-A7B-Preview";
        minFreeGiB = 75;
        required = [
          "params.json"
          "tekken.json"
          "consolidated.safetensors.index.json"
          "consolidated-00001-of-00004.safetensors"
          "consolidated-00002-of-00004.safetensors"
          "consolidated-00003-of-00004.safetensors"
          "consolidated-00004-of-00004.safetensors"
        ];
        context = 65536;
      };
    };
    model = "nemochonk-nano";
  };
  engine =
    {
      pkgs,
      lib,
      spec,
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
      package = import ./dluth-package.nix {
        inherit pkgs;
        inherit (spec) version;
      };
      dir = "${models}/dluth/${selected.local_dir}";
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = env;
      prepare = needSpace selected + download selected + ''
        mkdir -p "$HOME/.cache/dluth/${model}"
      '';
      run = ''
        export XDG_CACHE_HOME="$HOME/.cache/dluth"
        exec ${package}/bin/dluth-hip serve --model ${dir} \
          --listen 0.0.0.0:${port} --context ${toString selected.context} \
          ${lib.escapeShellArgs (selected.args or [ ])}
      '';
    };
}
