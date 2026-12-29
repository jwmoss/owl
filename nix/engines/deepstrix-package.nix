# DeepStrix. ROCm is a build tool only. At run time the engine uses libiree.so from the hrx-loom wheel.
{
  pkgs,
  version ? "0.0.1",
}:
let
  inherit (pkgs) lib;
  hrxVersion = "0.3.0";
  src = pkgs.fetchFromGitHub {
    owner = "HawgAuto";
    repo = "DeepStrix";
    tag = "v${version}";
    hash =
      {
        "0.0.1" = "sha256-umjRYXFO2qgXpQKmbPKCptq9QtY1Qe8LLbR88rt2k6Y=";
        "0.0.2" = "sha256-y6uUFThpTvFrz9jRMchd+uKUmV7h+z9OavIFzTLqxDY=";
      }
      .${version};
  };
  hrxHeaders = pkgs.fetchFromGitHub {
    owner = "ROCm";
    repo = "hrx-system";
    tag = "v${hrxVersion}";
    hash = "sha256-x2eu2g3QopK3OOX4SmeiTGgUhRE4llkC+HvyMny7fQc=";
  };
  hrxLoom = pkgs.stdenv.mkDerivation {
    pname = "hrx-loom";
    version = hrxVersion;
    src = pkgs.fetchPypi {
      pname = "hrx_loom";
      version = hrxVersion;
      format = "wheel";
      python = "py3";
      dist = "py3";
      abi = "none";
      platform = "manylinux_2_39_x86_64";
      sha256 = "6252bb0df262351175bdb2c4aaca22ffa63d80d791659aa4d2fa5c92a0af426f";
    };
    nativeBuildInputs = [
      pkgs.unzip
      pkgs.autoPatchelfHook
    ];
    buildInputs = [ pkgs.stdenv.cc.cc.lib ];
    unpackPhase = "unzip -q $src";
    installPhase = ''
      mkdir -p $out/bin
      cp hrx_loom-*.data/scripts/{libiree.so,libloomc.so,loom-compile} $out/bin/
      chmod +x $out/bin/*
    '';
  };
  rocm = pkgs.rocmPackages;
  python = pkgs.python3.withPackages (p: [
    p.numpy
    p.tokenizers
    p.pillow
  ]);
  # One derivation per file, so that the three slow GPU compiles run in parallel.
  hsaco =
    name:
    pkgs.runCommand "deepstrix-${name}-${version}.hsaco"
      { nativeBuildInputs = [ rocm.clr rocm.llvm.llvm pkgs.python3 ]; }
      ''
        hipcc --genco --offload-arch=gfx1151 -O3 -std=c++20 -I${src}/src \
          ${src}/src/dsv41_kernels_${name}.hip -o k.co
        ${rocm.llvm.clang-unwrapped}/bin/clang-offload-bundler -type=o \
          -targets=hipv4-amdgcn-amd-amdhsa--gfx1151 -input=k.co -output=$out -unbundle
        # The upstream audit has a fixed ROCm path.
        sed 's|^llvm = .*|llvm = "${rocm.llvm.llvm}/bin"|' ${src}/audit_isa.py > audit.py
        python3 audit.py $out | tee audit.txt | grep AUDIT_SUMMARY || tail -20 audit.txt
        grep -Eq "w64=0 spills=0 (priv=0 )?scratch_ops=0 v_div_ops=0" audit.txt
      '';
in
pkgs.stdenv.mkDerivation {
  pname = "deepstrix";
  inherit version src;
  nativeBuildInputs = [
    python
    pkgs.makeWrapper
  ];
  # Nix removes -march=native. owl has a Zen 5 CPU.
  postPatch = "substituteInPlace Makefile --replace-fail -march=native -march=znver5";
  buildPhase = ''
    runHook preBuild
    make -j$NIX_BUILD_CORES build/dsv41-fullbox build/dsv41-repack xdna \
      IREE_INC_SRC=${hrxHeaders}/runtime/src IREE_INC_BUILD=${hrxHeaders}/runtime/src \
      IREE_LIB_DIR=${hrxLoom}/bin LOOM_COMPILE=${hrxLoom}/bin/loom-compile
    make check-ldd
    runHook postBuild
  '';
  # Keep the audited GPU and NPU files unchanged.
  dontStrip = true;
  dontPatchELF = true;
  installPhase = ''
    mkdir -p $out/bin $out/lib/deepstrix/xdna
    cp build/xdna/*.xdna $out/lib/deepstrix/xdna/
    ${lib.concatMapStrings (n: "cp ${hsaco n} $out/lib/deepstrix/${n}.hsaco\n") [
      "fp8"
      "ops"
      "mxfp4"
    ]}
    cp build/dsv41-fullbox build/dsv41-repack $out/bin/
    cp serve_dsv41.py gen_engram_meta.py $out/lib/deepstrix/
    makeWrapper ${python}/bin/python3 $out/bin/deepstrix-serve \
      --add-flags "$out/lib/deepstrix/serve_dsv41.py --bin $out/bin/dsv41-fullbox --build-dir $out/lib/deepstrix"
    makeWrapper ${python}/bin/python3 $out/bin/deepstrix-engram-meta \
      --add-flags $out/lib/deepstrix/gen_engram_meta.py
  '';
  meta.license = lib.licenses.mit;
}
