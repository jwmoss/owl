# Strata, through its headless Terminal. The setup of Strata prepares the model files at the first start.
{
  spec = {
    port = 8125;
    version = "0.2.45";
    models = {
      qwen38 = {
        # Strata checks the files, so this must be the revision that it pins.
        repo = "unsloth/Qwen3.8-Flash-Next-GGUF";
        revision = "38bb39ee97821de2c9009abb7e93950eec396e66";
        local_dir = "Qwen3.8-Flash-Next-GGUF";
        minFreeGiB = 120;
        include = [
          "UD-IQ4_XS/Qwen3.8-Flash-Next-UD-IQ4_XS-00001-of-00003.gguf"
          "UD-IQ4_XS/Qwen3.8-Flash-Next-UD-IQ4_XS-00002-of-00003.gguf"
          "UD-IQ4_XS/Qwen3.8-Flash-Next-UD-IQ4_XS-00003-of-00003.gguf"
        ];
        family = "unsloth";
        build = "UD-IQ4_XS";
        context = 131072;
      };
      qwen4 = {
        repo = "unsloth/Qwen4-35B-A3B-GGUF";
        revision = "252c8a4e6592fd0e6e9a603f0230eb55eddcbe5c";
        local_dir = "Qwen4-35B-A3B-GGUF";
        minFreeGiB = 85; # The setup writes about 27 GB more for this model.
        include = [
          "UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf"
          "UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf"
        ];
        family = "qwen4-35b-a3b";
        build = "UD-Q4_K_XL";
        context = 131072;
      };
    };
    model = "qwen38";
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
      needSpace,
      ...
    }:
    let
      package = import ./strata-package.nix { inherit pkgs; };
      dir = "${models}/strata";
      # `launch` starts the server in the background and returns. The loop then stops the unit if the server ends.
      start = pkgs.writeShellScript "strata-start" ''
        set -euo pipefail
        strata launch --no-tui --yes --restart --access lan --no-api-key --port ${port} \
          --family ${selected.family} --model ${selected.build} \
          --model-path ${dir}/${selected.local_dir}/${selected.build} --data-dir ${dir}/data \
          --context ${toString selected.context} --vision on \
          --save-preset owl ${lib.escapeShellArgs (selected.args or [ ])}
        bad=0
        while (( bad < 3 )); do
          sleep 10
          if strata launch --status --output json | grep -q '"state": *"ready"'; then bad=0; else bad=$((bad + 1)); fi
        done
        echo "The Strata server stopped" >&2
        exit 1
      '';
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = env;
      # The saved run settings hold paths of the engine, so a new engine needs new settings.
      prepare =
        needSpace selected
        + download selected
        + ''
          state="$HOME/.cache/strata"
          mkdir -p "$state/install" "$state/home" ${dir}/data
          if [[ "$(readlink "$state/components")" != ${package.components} ]]; then
            rm -f "$state"/install/strata-*.json
            ln -sfn ${package.components} "$state/components"
          fi
        '';
      run = ''
        state="$HOME/.cache/strata"
        export HOME="$state/home" XDG_STATE_HOME="$state/state" XDG_CONFIG_HOME="$state/config"
        export XDG_CACHE_HOME="$state/cache" XDG_DATA_HOME="$state/share"
        export STRATA_INSTALL_DIR="$state/install" STRATA_COMPONENTS_DIR="$state/components"
        export STRATA_UPDATE_CHECK=0
        exec ${package}/bin/strata-env ${start}
      '';
    };
}
