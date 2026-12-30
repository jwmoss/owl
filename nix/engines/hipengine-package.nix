# hipEngine. It compiles its HIP and Loom kernels at the first model load, so hipcc is a run-time tool.
{ pkgs }:
let
  inherit (pkgs) lib python3;
  rocm = pkgs.rocmPackages;
  version = "0.13.1";
  regex = python3.pkgs.regex.overridePythonAttrs rec {
    version = "2026.12.31"; # hipEngine needs 2026.12.10 or newer.
    src = pkgs.fetchPypi {
      pname = "regex";
      inherit version;
      sha256 = "b6ff5c559a38a51b30680c00c267e80c79ab358ab81efb012ed6f58d4ae6e8a4";
    };
  };
  hipengine = python3.pkgs.buildPythonPackage {
    pname = "hipengine";
    inherit version;
    pyproject = true;
    src = pkgs.fetchPypi {
      pname = "hipengine";
      inherit version;
      sha256 = "295121f5ae4af57aae3ad08f3671820060ea93f216f9c1ce6d8ea08896be2df4";
    };
    build-system = [ python3.pkgs.hatchling ];
    dependencies =
      with python3.pkgs;
      [
        fastapi
        httptools
        jinja2
        llguidance
        numpy
        pillow
        safetensors
        tokenizers
        uvicorn
      ]
      ++ [ regex ]
      ++ uvicorn.optional-dependencies.standard;
    # The Loom compiler is a program on PATH here, not a Python package.
    pythonRemoveDeps = [ "hrx-loom" ];
    # The release has a prebuilt AOTriton library with GPU code objects.
    dontStrip = true;
  };
  # The server starts its workers with sys.executable, so the dependencies must be in one Python environment.
  python = python3.withPackages (_: [ hipengine ]);
  tools = lib.makeBinPath [
    rocm.clr
    (import ./hrx-loom-package.nix { inherit pkgs; })
  ];
  libraries = lib.makeLibraryPath [
    rocm.clr
    pkgs.stdenv.cc.cc.lib
    pkgs.xz
  ];
in
pkgs.runCommand "hipengine-${version}"
  {
    nativeBuildInputs = [ pkgs.makeWrapper ];
    meta.license = lib.licenses.agpl3Plus;
  }
  ''
    for name in hipengine python3; do
      makeWrapper ${python}/bin/$name $out/bin/$name \
        --prefix PATH : ${tools} --prefix LD_LIBRARY_PATH : ${libraries} \
        --set-default HIP_DEVICE_LIB_PATH ${rocm.rocm-device-libs}/amdgcn/bitcode \
        --set-default HIPCC_COMPILE_FLAGS_APPEND "-I${rocm.rocm-runtime}/include -L${rocm.rocm-runtime}/lib"
    done
    # Compile one HIP and one Loom kernel for Strix Halo. This needs no GPU.
    export HOME=$TMPDIR HIPENGINE_HIP_ARCH=gfx1151
    $out/bin/hipengine serve --help > /dev/null
    $out/bin/python3 -P -m hipengine.server --help > /dev/null
    $out/bin/python3 ${pkgs.writeText "check.py" ''
      import ctypes
      from pathlib import Path
      import hipengine
      from hipengine.core.loom import compile_loom
      from hipengine.kernels.hip_gfx1100.smoke.smoke_add import build_smoke_add

      root = Path(hipengine.__file__).parent
      ctypes.CDLL(str(next(root.rglob("libaotriton_v2.so"))))
      ctypes.CDLL(str(build_smoke_add(load=False).output_path))
      source = (root / "kernels/hip_gfx1100/convert/bf16_to_f32.loom").read_text()
      print(compile_loom(source, arch="gfx1151", root="hipengine_bf16_to_f32"))
    ''}
  ''
