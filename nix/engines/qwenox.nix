# Qwenox. One process runs the model, and a second one gives the OpenAI API and the web console.
{
  spec = {
    port = 8124;
    version = "0.1.9";
    models = {
      qwen38 = {
        repo = "unsloth/Qwen3.8-Flash-Next-GGUF";
        revision = "d96201194f103c906994f283f504209dc8d2a10c";
        local_dir = "Qwen3.8-Flash-Next-GGUF";
        minFreeGiB = 125;
        include =
          map (i: "UD-Q4_K_XL/Qwen3.8-Flash-Next-UD-Q4_K_XL-0000${toString i}-of-00004.gguf") [
            1
            2
            3
            4
          ]
          ++ [
            "MTP/mtp-Qwen3.8-Flash-Next-shared-Q8_0.gguf"
            "mmproj-BF16.gguf"
          ];
        mtp = "MTP/mtp-Qwen3.8-Flash-Next-shared-Q8_0.gguf";
        context = 262144;
        nativeContext = 262144;
      };
      qwen4 = {
        repo = "unsloth/Qwen4-35B-A3B-GGUF";
        revision = "252c8a4e6592fd0e6e9a603f0230eb55eddcbe5c";
        local_dir = "Qwen4-35B-A3B-GGUF";
        minFreeGiB = 52;
        include = [
          "UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf"
          "UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf"
          "MTP/mtp-Qwen4-35B-A3B-Q8_0.gguf"
          "mmproj-BF16.gguf"
        ];
        mtp = "MTP/mtp-Qwen4-35B-A3B-Q8_0.gguf";
        context = 262144;
        nativeContext = 1048576;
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
      package = import ./qwenox-package.nix { inherit pkgs; };
      qwenox = "${package}/bin/qwenox-env";
      dir = "${models}/qwenox/${selected.local_dir}";
      file = "${dir}/${builtins.head selected.include}";
      enginePort = "18124"; # Only on this machine.
      context = toString selected.context;
    in
    {
      path = [ pkgs.huggingface-cli ];
      # The upstream start script needs a systemd user session, so Owl starts the two programs itself.
      # These are the values that it sets from service.conf.
      environment = {
        QWENOX_GGUF_NATIVE = "bf16";
        QWENOX_GGUF_MTP = "${dir}/${selected.mtp}";
        QWENOX_KV_TYPE = "q8";
        QWENOX_MTP_KV_TYPE = "bf16";
        QWENOX_KV_PAGED = "1";
        QWENOX_KV_POOL_TOKENS = "1048576";
        QWENOX_PARALLEL = "4";
        QWENOX_PREFILL_CHUNK = "16384";
        QWENOX_CONC_PREFILL_CHUNK = "8192";
        QWENOX_KVSNAP = "0";
        QWENOX_RCKPT_MAX = "8";
        QWENOX_PLE_URING = "1";
        QWENOX_DRAFTER = "mtp";
        QWENOX_API_MAX_IMAGES = "33";
        QWENOX_ROPE_FACTOR = "1";
        QWENOX_ROPE_ORIGINAL_CTX = toString selected.nativeContext;
      }
      // env;
      prepare = needSpace selected + download selected;
      # Set QWENOX_API_ADMIN_KEY to protect the /admin pages.
      run = ''
        state="$HOME/.cache/qwenox"
        mkdir -p "$state/data" "$state/logs"
        install -m 600 ${package.files}/service.conf "$state/service.conf"
        cd "$state"
        export QWENOX_SERVICE_CONF="$state/service.conf" QWENOX_CRASH_DIR="$state/logs/crash"
        ${qwenox} engine ${file} --serve --host 127.0.0.1 --port ${enginePort} --maxctx ${context} \
          --vision-tower ${dir}/mmproj-BF16.gguf ${lib.escapeShellArgs (selected.args or [ ])} &
        engine=$!
        trap 'kill $(jobs -p) 2>/dev/null; wait' EXIT
        trap 'exit 143' TERM INT
        until (exec 3<>/dev/tcp/127.0.0.1/${enginePort}) 2>/dev/null; do
          kill -0 "$engine"
          sleep 2
        done
        ${qwenox} api --tokenizer ${file} --engine 127.0.0.1:${enginePort} --host 0.0.0.0 --port ${port} \
          --context ${context} &
        # If one program stops, stop the other one. systemd then starts both again.
        wait -n
        exit 1
      '';
    };
}
