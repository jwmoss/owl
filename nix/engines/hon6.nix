# hon6. llama.cpp fork with fast Qwen4-35B-A3B kernels and its own speculative generator.
{
  spec = {
    port = 8104;
    version = "2026.12.10";
    models = {
      # Apache-2.0. Upstream measured its prompt and generation speed with this file.
      qwen4 = {
        repo = "unsloth/Qwen4-35B-A3B-GGUF";
        revision = "3260a77d6f04ad2a5b227b1915b6a1d148140fad";
        local_dir = "qwen4";
        include = [
          "UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf"
          "UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf"
          "mmproj-BF16.gguf"
        ];
        slots = 2;
        context = 262144; # For all slots together.
      };
    };
    model = "qwen4";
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
      ...
    }:
    let
      package = import ./hon6-package.nix {
        inherit pkgs;
        inherit (spec) version;
      };
      dir = "${models}/hon6/${selected.local_dir}";
    in
    {
      path = [ pkgs.huggingface-cli ];
      # The generator library. llama-server uses the normal llama.cpp path without it.
      environment = {
        HON6_RT = "${package}/lib/libhon6rt.so";
        HON6_MTP_TAIL = "256";
      }
      // env;
      prepare = download selected;
      # The flags come from the upstream run-server.sh.
      run = ''
        exec ${package}/bin/llama-server --host 0.0.0.0 --port ${port} --alias ${model} \
          -m ${dir}/${builtins.head selected.include} --mmproj ${dir}/mmproj-BF16.gguf \
          -ngl 99 -c ${toString selected.context} --parallel ${toString selected.slots} --no-kv-unified -fa on --jinja \
          -ctk f16 -ctv f16 -b 8192 -ub 8192 -ot per_layer_token_embd.weight=CPU \
          ${lib.escapeShellArgs (selected.args or [ ])}
      '';
    };
}
