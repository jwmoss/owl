# Dlúth (defilantech/dluth), HIP backend for gfx1151. Rust, with kernels compiled ahead of time by hipcc.
{
  pkgs,
  version ? "0.1.13",
}:
let
  inherit (pkgs) lib;
  rocm = pkgs.rocmPackages;
  # crates/dluth-hip/build.rs looks for the toolkit under ROCM_PATH:
  # bin/hipcc, include/hip/hip_runtime.h, lib/libamdhip64.so, lib/llvm/bin/clang-offload-bundler.
  rocmRoot = pkgs.runCommand "dluth-rocm-root" { } ''
    mkdir -p $out/bin $out/lib/llvm/bin
    ln -s ${rocm.clr}/bin/hipcc $out/bin/hipcc
    ln -s ${rocm.clr}/include $out/include
    for f in ${rocm.clr}/lib/libamdhip64.so*; do ln -s "$f" $out/lib/; done
    ln -s ${rocm.llvm.clang}/bin/clang-offload-bundler $out/lib/llvm/bin/clang-offload-bundler
  '';
  src = pkgs.fetchFromGitHub {
    owner = "defilantech";
    repo = "dluth";
    rev = "7f7260e61f4ca447d3817af173e9e4b3be88965b";
    hash = "sha256-Fhh7LFWup0tCdY2qxFoSK+zU+67T0X0Zjgr3l2kO3qQ=";
  };
in
pkgs.rustPlatform.buildRustPackage {
  pname = "dluth";
  inherit version src;
  cargoLock.lockFile = "${src}/Cargo.lock";
  nativeBuildInputs = [
    pkgs.rustPlatform.bindgenHook
    rocm.hipcc
    rocm.llvm.clang
    pkgs.autoPatchelfHook
  ];
  buildInputs = [ rocm.clr ];
  env = {
    ROCM_PATH = "${rocmRoot}";
    HIP_DEVICE_LIB_PATH = "${rocm.rocm-device-libs}/amdgcn/bitcode";
  };
  cargoBuildFlags = [
    "-p"
    "dluth-hip"
    "--bin"
    "dluth-hip"
  ];
  doCheck = false;
  installPhase = ''
    runHook preInstall
    bin=$(find target -type f -name dluth-hip -perm -u+x | head -1)
    install -Dm755 "$bin" $out/bin/dluth-hip
    runHook postInstall
  '';
  meta.license = lib.licenses.asl20;
}
