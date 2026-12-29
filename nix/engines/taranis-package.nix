# Taranis: llama.cpp with 42 patches, and the tuned HIP and ROCr libraries that it needs at run time.
{ pkgs }:
let
  inherit (pkgs) lib;
  root = import ./rocm10-package.nix { inherit pkgs; };
  inherit (root) rocm;
  taranis = pkgs.fetchFromGitHub {
    owner = "VincentBailly";
    repo = "taranis";
    rev = "99a4f2c55a6e5f9f5b981b7fd71c064ba4732004";
    hash = "sha256-DoOyivsY9BDWrq4lGRSAbvu/E2bNb4otm3oB53MFVM0=";
  };
  # These two commits are the pins of the upstream image/Dockerfile.
  systems = pkgs.applyPatches {
    name = "rocm-systems-taranis";
    src = pkgs.fetchFromGitHub {
      owner = "pwilkin";
      repo = "rocm-systems";
      rev = "5bdc7e255d1a1a8b6319df3621380722485af8ec";
      hash = "sha256-63CFHEfTf3z00LnkkSJ8nXfTkwCcMD6M18YzfR6L/dI=";
    };
    patches = [ "${taranis}/image/rocm-graph-any-order.patch" ];
  };
  rocr = rocm.rocm-runtime.overrideAttrs (_: {
    version = "10.0-taranis";
    src = systems;
    sourceRoot = "${systems.name}/projects/rocr-runtime";
    patches = [ ];
  });
  hip =
    (rocm.clr.override {
      rocm-runtime = rocr;
      hip-common = {
        outPath = "${systems}/projects/hip";
      };
    }).overrideAttrs
      (_: {
        version = "10.0-taranis";
        src = systems;
        sourceRoot = "${systems.name}/projects/clr";
      });
in
pkgs.stdenv.mkDerivation {
  pname = "taranis";
  version = "0-unstable-2026-11-02";
  src = pkgs.fetchFromGitHub {
    owner = "halo-box";
    repo = "strix-llama.cpp";
    rev = "da731374077f2ad9bdffd4848f782b5694b9bb68";
    hash = "sha256-o+7+cpSrinmqyTJ6BNvdCQlhX2qznRIM1yXzz0p6Ruk=";
  };
  prePatch = ''
    while read -r patch; do
      echo "applying $patch"
      patch -p1 --no-backup-if-mismatch < ${taranis}/image/$patch
    done < ${taranis}/image/series
  '';
  nativeBuildInputs = with pkgs; [
    cmake
    ninja
    pkg-config
    makeWrapper
  ];
  buildInputs = [
    pkgs.openssl
    rocm.clr
    rocm.hipblas
    rocm.rocblas
  ];
  __structuredAttrs = true; # Some CMake options contain spaces.
  env.ROCM_PATH = "${root}";
  cmakeFlags = [
    "-DCMAKE_C_FLAGS=-march=znver5"
    "-DCMAKE_CXX_FLAGS=-march=znver5"
    "-DCMAKE_HIP_COMPILER=${rocm.clr.hipClangPath}/clang++"
    "-DCMAKE_HIP_ARCHITECTURES=gfx1151"
    "-DGPU_TARGETS=gfx1151"
    "-DGGML_NATIVE=OFF"
    "-DGGML_AVX2=ON"
    "-DGGML_AVX512=ON"
    "-DGGML_AVX512_VBMI=ON"
    "-DGGML_AVX512_VNNI=ON"
    "-DGGML_AVX512_BF16=ON"
    "-DGGML_BMI2=ON"
    "-DGGML_FMA=ON"
    "-DGGML_F16C=ON"
    "-DGGML_HIP=ON"
    "-DGGML_HIP_GRAPHS=ON"
    "-DGGML_HIP_NO_VMM=ON"
    "-DGGML_HIP_MMQ_MFMA=ON"
    "-DGGML_HIP_RCCL=OFF"
    "-DGGML_CUDA_FA=ON"
    "-DGGML_CUDA_FA_ALL_QUANTS=OFF"
    "-DGGML_VULKAN=OFF"
    "-DLLAMA_BUILD_TESTS=OFF"
    "-DLLAMA_BUILD_EXAMPLES=OFF"
    "-DLLAMA_USE_PREBUILT_UI=OFF" # The web page would come from the network.
  ];
  dontStrip = true;
  # The tuned libraries must win over the packaged ones, as in the upstream image.
  postFixup = ''
    wrapProgram $out/bin/llama-server \
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          hip
          rocr
        ]
      } \
      --set-default HSA_OVERRIDE_GFX_VERSION 11.5.1 \
      --set-default DEBUG_HIP_GRAPH_PM4 1
  '';
  doInstallCheck = true;
  installCheckPhase = ''
    $out/bin/llama-server --help > help.txt
    grep -q -e --spec-draft-mtp-vocab help.txt
  '';
  passthru = { inherit hip rocr; };
  meta = {
    license = lib.licenses.mit;
    mainProgram = "llama-server";
  };
}
