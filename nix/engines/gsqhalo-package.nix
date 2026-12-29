# GSQHalo.cpp. A llama.cpp fork for the GSQ-RCO files of Qwen3.8-Flash-Next on gfx1151.
{
  pkgs,
  version ? "0-unstable-2026-10-11",
}:
let
  inherit (pkgs) lib;
  rocm = pkgs.rocmPackages;
in
pkgs.stdenv.mkDerivation {
  pname = "gsqhalo";
  inherit version;
  src = pkgs.fetchFromGitHub {
    owner = "Aristo94";
    repo = "GSQHalo.cpp";
    rev = "16f0929d1da1001fd856c2443cdd31de8d470b73"; # Upstream has no releases.
    hash = "sha256-3xbmFaNoaOKubD6XftAHPt6M7FZrGnyFiFGD2idEi24=";
  };
  nativeBuildInputs = [
    pkgs.cmake
    pkgs.ninja
    pkgs.pkg-config
    pkgs.python3
    rocm.clr
  ];
  buildInputs = [
    rocm.clr
    rocm.hipblas
    rocm.hipblaslt
    rocm.rocblas
    pkgs.openssl
  ];
  env = {
    ROCM_PATH = "${rocm.clr}";
    HIP_DEVICE_LIB_PATH = "${rocm.rocm-device-libs}/amdgcn/bitcode";
  };
  cmakeFlags = [
    "-DCMAKE_BUILD_TYPE=Release"
    # Nix removes -march=native. owl has a Zen 5 CPU.
    "-DCMAKE_C_FLAGS=-march=znver5"
    "-DCMAKE_CXX_FLAGS=-march=znver5"
    "-DCMAKE_HIP_COMPILER=${rocm.llvm.clang}/bin/clang++"
    "-DGGML_NATIVE=OFF"
    "-DGGML_HIP=ON"
    "-DGPU_TARGETS=gfx1151"
    "-DLLAMA_BUILD_TESTS=OFF"
    "-DLLAMA_BUILD_EXAMPLES=OFF"
    "-DLLAMA_USE_PREBUILT_UI=OFF"
  ];
  doInstallCheck = true;
  installCheckPhase = ''
    $out/bin/llama-server --version
    $out/bin/llama-server --help > help.txt
  '';
  meta.license = lib.licenses.mit;
}
