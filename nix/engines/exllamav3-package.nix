# TabbyAPI (an OpenAI server) with the ExLlamaV3 fork that has kernels for Strix Halo.
{ pkgs }:
let
  inherit (pkgs) lib;
  python3Packages = pkgs.python3Packages.overrideScope (
    _final: prev: {
      exllamav3 = (prev.exllamav3.override { torch = prev.torchWithRocm; }).overridePythonAttrs (old: {
        version = "1.5.0-unstable-2026-12-16";
        src = pkgs.fetchFromGitHub {
          owner = "vcruz305";
          repo = "exllamav3-amd";
          rev = "e00ee9e2a819871fa5c1a2979f6c674faf27665e";
          hash = "sha256-cfrG8RZIQeRipttrV0R5aU0TSdQdscB1459yMKnR7cs=";
        };
        # setup.py imports two helpers. Load them without the package, because the package needs the built extension.
        postPatch = ''
          substituteInPlace setup.py \
            --replace-fail "import importlib.util" "import importlib.util, sys; sys.path[:0] = ['exllamav3/exllamav3_ext', 'exllamav3/util']" \
            --replace-fail "exllamav3.exllamav3_ext.build_config" build_config \
            --replace-fail "exllamav3.util.arch_list" arch_list
          # The two arguments have different integer types.
          substituteInPlace exllamav3/exllamav3_ext/quant/exl3_gemv.cu \
            --replace-fail "chunk_slots = std::min(" "chunk_slots = std::min<int64_t>("
        '';
        env = old.env // {
          PYTORCH_ROCM_ARCH = "gfx1151";
          EXL3_HIP_DEFINES = "EXL3_HIP_STG_PAD"; # Upstream builds with this for Strix Halo.
        };
        # Keep compiled HIP GPU code objects intact.
        dontStrip = true;
        dontPatchELF = true;
      });
    }
  );
in
(pkgs.tabbyapi.override { inherit python3Packages; }).overridePythonAttrs (old: {
  # The last TabbyAPI commit that uses ExLlamaV3 1.5.0, the version of the fork.
  version = "0-unstable-2026-09-21";
  src = pkgs.fetchFromGitHub {
    owner = "theroyallab";
    repo = "tabbyAPI";
    rev = "4f7f7e9bde515e99ed2cb0ea6af2ccfce9fe37cf";
    hash = "sha256-8X3t40qWa9b8+ZRik0t4y/vXF2uu+HIsyaZJFW0WEAM=";
  };
  postPatch = old.postPatch + ''
    # TabbyAPI upstream rejects ROCm. This ExLlamaV3 fork adds the HIP kernels.
    substituteInPlace common/hardware.py \
      --replace-fail "if torch.version.hip or min_compute_capability < 8:" \
      "if not torch.version.hip and min_compute_capability < 8:"
  '';
  # Check the arguments and load the compiled extension. This needs no GPU.
  postFixup = old.postFixup + ''
    $out/bin/tabbyapi --help > $TMPDIR/help
    for flag in --host --port --disable-auth --allowed-origins --disable-fetch-requests \
      --model-dir --model-name --max-seq-len --cache-size --cache-mode --chunk-size \
      --draft-mode --draft-num-tokens --dynamic-draft; do
      grep -q -e "$flag " $TMPDIR/help
    done
    PYTHONPATH="$out/${python3Packages.python.sitePackages}:$PYTHONPATH" ${python3Packages.python.interpreter} - <<'EOF'
    import unittest.mock, torch, triton, exllamav3, exllamav3_ext
    from common.hardware import hardware_supports_exllamav3

    assert torch.version.hip and exllamav3_ext.exl3_gemv_supported
    with unittest.mock.patch("torch.cuda.get_device_capability", return_value=(11, 5)):
        assert hardware_supports_exllamav3([0])
    EOF
  '';
  meta.license = with lib.licenses; [
    agpl3Only
    mit
  ];
})
