# CIRU. llama.cpp fork with compact experts for Qwen3.8 Flash. The n-gram table stays on the SSD.
{
  spec = {
    port = 8106;
    version = "6.1.0";
    models = {
      # Qwen Community License 1.0. The repositories are not gated.
      hybrid = {
        repo = "ciruai/Qwen3.8-Flash-CIRU-STRIX-IU4-Hybrid";
        revision = "e8b7743a982ac19fd6c40df3274bc59be1ba8272"; # Tag v6.1.0
        local_dir = "hybrid";
        include = [ "halo-c1.gguf" ];
        # The draft model and the original file that holds the n-gram table.
        donor = {
          repo = "unsloth/Qwen3.8-Flash-Next-GGUF";
          revision = "38bb39ee97821de2c9009abb7e93950eec396e66";
          local_dir = "donor";
          include = [
            "MTP/mtp-Qwen3.8-Flash-Next-shared-Q8_0.gguf"
            "UD-Q4_K_XL/Qwen3.8-Flash-Next-UD-Q4_K_XL-00002-of-00004.gguf"
          ];
        };
        minFreeGiB = 160; # 145 GiB for the three files.
        context = 262144; # The upstream launcher sets this value. It has no option for it.
      };
    };
    model = "hybrid";
  };
  engine =
    {
      pkgs,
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
      package = import ./ciru-package.nix {
        inherit pkgs;
        inherit (spec) version;
      };
      inherit (selected) donor;
      dir = "${models}/ciru";
      donorFile = i: "${dir}/${donor.local_dir}/${builtins.elemAt donor.include i}";
    in
    {
      path = [ pkgs.huggingface-cli ];
      # The launcher removes variables that start with CIRU_, GGML_, LLAMA_ or HSA_.
      environment = env;
      prepare = needSpace selected + download selected + download donor;
      run = ''
        exec ${package}/bin/ciru-server --host 0.0.0.0 --port ${port} --slot-dir "$HOME/.cache/ciru/${model}" \
          ${dir}/${selected.local_dir}/${builtins.head selected.include} ${donorFile 0} ${donorFile 1}
      '';
    };
}
