# spule from source: a C++ and HIP library, then a Rust server that links it. No USB4 RDMA: this is one machine.
{
  pkgs,
  version ? "0.1.0-unstable-2026-12-26",
}:
let
  rocm = import ./rocm10-package.nix { inherit pkgs; };
  rev = "bc31b7ee7560c773957a6eec6ca3f72386ef38ee";
  src = pkgs.fetchFromGitHub {
    owner = "spule-dev";
    repo = "spule";
    inherit rev;
    hash = "sha256-x4/Cq9KsVool1yaZWyqt0Wg2B43FJaJnOrxAf11ZOLo=";
  };
  core = pkgs.stdenv.mkDerivation {
    pname = "spule-core";
    inherit version src;
    nativeBuildInputs = [
      pkgs.cmake
      pkgs.ninja
    ];
    env.ROCM_PATH = rocm;
    cmakeFlags = [
      "-DCMAKE_HIP_ARCHITECTURES=gfx1151"
      "-DCMAKE_HIP_COMPILER=${rocm}/lib/llvm/bin/clang++"
      "-DCMAKE_HIP_COMPILER_ROCM_ROOT=${rocm}"
      "-DCMAKE_PREFIX_PATH=${rocm}"
      "-DSPULE_ENABLE_RDMA=OFF"
      "-DSPULE_BUILD_BENCH=OFF"
      "-DSPULE_BUILD_TESTS=OFF"
    ];
    dontStrip = true;
    installPhase = ''
      runHook preInstall
      install -Dm644 -t $out libspule_core.a spule_link_info.txt
      substituteInPlace $out/spule_link_info.txt --replace-quiet "$PWD" "$out"
      runHook postInstall
    '';
  };
in
pkgs.rustPlatform.buildRustPackage {
  pname = "spule";
  inherit version src;
  sourceRoot = "source/app";
  cargoLock.lockFile = src + "/app/Cargo.lock";
  nativeBuildInputs = [ pkgs.pkg-config ];
  buildInputs = [ pkgs.oniguruma ];
  env.SPULE_CORE_BUILD_DIR = core;
  dontStrip = true;
  doInstallCheck = true;
  installCheckPhase = "$out/bin/spule serve --help > /dev/null";
  meta.license = pkgs.lib.licenses.asl20;
}
