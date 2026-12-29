# Spule: NemoChonk Nano 95B in EXL3 format on one GPU.
{
  spec = {
    port = 8114;
    version = "0.1.0-unstable-2026-12-26";
    models.nemochonk-nano = {
      repo = "turboderp/NemoChonk-Nano-95B-A7B-Preview-exl3";
      revision = "d979fdbff7f5be7d3fad4bab645626d6274166d5"; # The 4.12 bpw branch, 49 GiB.
      local_dir = "NemoChonk-Nano-95B-A7B-Preview-exl3-4.12bpw";
      context = 1048576;
      exclude = [ "README.md" ];
      required = [
        "config.json"
        "quantization_config.json"
        "tokenizer.json"
        "tokenizer_config.json"
        "tekken.json"
        "chat_template.jinja"
        "model.safetensors.index.json"
      ]
      ++ builtins.genList (i: "model-0000${toString (i + 1)}-of-00007.safetensors") 7;
    };
    model = "nemochonk-nano";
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
      ...
    }:
    let
      package = import ./spule-package.nix {
        inherit pkgs;
        inherit (spec) version;
      };
    in
    {
      path = [ pkgs.huggingface-cli ];
      environment = env;
      prepare = download selected;
      # Spule deletes the snapshots of other models, so each model has its own cache folder.
      run = ''
        exec ${package}/bin/spule serve --model ${models}/spule/${selected.local_dir} \
          --host 0.0.0.0 --port ${port} --served-model-name nemochonk-nano \
          --max-context ${toString selected.context} --mtp-drafts 3 --prefix-cache-slots 12 \
          --disk-cache-dir "$HOME/.cache/spule/${selected.local_dir}" --disk-cache-max-gb 32
      '';
    };
}
