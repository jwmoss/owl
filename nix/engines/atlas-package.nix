# Atlas: a Rust server with its own GPU kernels, built for native HIP on gfx1151 (upstream build-amd.sh).
{ pkgs }:
let
  inherit (pkgs) lib;
  root = import ./rocm10-package.nix { inherit pkgs; };
  inherit (root) rocm;
in
pkgs.rustPlatform.buildRustPackage {
  pname = "atlas";
  version = "1.0.0-beta-unstable-2026-12-29";
  src = pkgs.fetchFromGitHub {
    owner = "Atlas-Inf";
    repo = "atlas";
    rev = "6c9df5a6d5e422a6212e4e194bf60506abddf28d";
    hash = "sha256-tTS9noy3gpQBbxTPEG+XkLjig87GbViCBMBaHYbQnuA=";
  };
  cargoHash = "sha256-5uwHoVAKQs5pkbTn61xAMpSKcP4D44JfsaTpmSRjevg=";
  nativeBuildInputs = [
    pkgs.makeWrapper
    pkgs.pkg-config
    pkgs.cmake
  ];
  buildInputs = [ pkgs.oniguruma ];
  dontUseCmakeConfigure = true;
  hardeningDisable = [ "all" ]; # The GPU compiler does not accept these flags.
  env = {
    ATLAS_TARGET_HW = "strix-hip";
    ATLAS_TARGET_MODEL = "*";
    ATLAS_TARGET_QUANT = "nvfp4";
    ATLAS_NO_RDMA = "1";
    ATLAS_HIPCC = "${root}/bin/hipcc";
    ROCM_PATH = "${root}";
    # The hipcc wrapper in clr does not pass the device library path to clang++ under --genco.
    HIPCC_COMPILE_FLAGS_APPEND = "--rocm-path=${root} --rocm-device-lib-path=${root}/amdgcn/bitcode";
    # Upstream pins rustc 1.93.1 with #![deny(warnings)]; newer nixpkgs rustc deprecates Atomic::fetch_update.
    RUSTFLAGS = "--cap-lints=warn";
    CUDARC_CUDA_VERSION = "12080";
  };
  preBuild = ''
    export ATLAS_HIPCC_WORKERS=$NIX_BUILD_CORES
    export ATLAS_HIP_COMPAT_INCLUDE=$PWD/crates/atlas-kernels/hip/compat
  '';
  buildNoDefaultFeatures = true;
  buildFeatures = [ "cuda" ]; # The HIP build gives its own libcuda, libcudart and libcublasLt.
  cargoBuildFlags = [
    "-p"
    "spark-server"
  ];
  doCheck = false; # The tests need a GPU.
  dontStrip = true;
  dontPatchELF = true;
  postInstall = ''
    mkdir -p $out/lib
    cp -P target/*/release/build/atlas-kernels-*/out/lib*.so* $out/lib/
    wrapProgram $out/bin/spark --prefix PATH : ${root}/bin --prefix LD_LIBRARY_PATH : $out/lib:${
      lib.makeLibraryPath [
        rocm.clr
        rocm.rocm-runtime
        rocm.hipblaslt
      ]
    }
    # The upstream start script holds the tested settings for each model.
    install -Dm755 serve-amd.sh $out/libexec/serve-amd.sh
    # rocminfo is not in rocm10-package.nix; keep set -euo pipefail from exiting on the banner probe.
    substituteInPlace $out/libexec/serve-amd.sh \
      --replace-fail '| head -1)' '| head -1) || true'
    patchShebangs $out/libexec
    makeWrapper $out/libexec/serve-amd.sh $out/bin/atlas-serve \
      --prefix PATH : ${
        lib.makeBinPath [
          pkgs.bash
          pkgs.coreutils
          pkgs.gawk
          pkgs.gnused
        ]
      } \
      --set ATLAS_BIN $out/bin/spark --set ATLAS_ROCM_HOME ${root} --set ATLAS_TARGET_HW strix-hip
  '';
  doInstallCheck = true;
  installCheckPhase = "$out/bin/spark serve --help > /dev/null";
  passthru = { inherit rocm; };
  meta = {
    license = lib.licenses.agpl3Only;
    mainProgram = "spark";
  };
}
