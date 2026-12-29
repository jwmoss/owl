# strix-halo-engine-lab from source: the launcher, the HTTP front end and the Qwen HIP engine.
{
  pkgs,
  version ? "0-unstable-2026-12-29",
}:
let
  rocm = import ./rocm10-package.nix { inherit pkgs; };
  rev = "d34f3598fde49c32abd2e54dd8b152ad7b6507d2";
in
pkgs.stdenv.mkDerivation {
  pname = "strix-halo-engine-lab";
  inherit version;
  src = pkgs.fetchFromGitHub {
    owner = "hyukudan";
    repo = "strix-halo-engine-lab";
    inherit rev;
    hash = "sha256-l7oxVO8w6+Z9OnW+Z70iRAEBAHiBjZdlNWDB1A7+u7o=";
  };
  nativeBuildInputs = [
    pkgs.cmake
    pkgs.ninja
    pkgs.python3
  ];
  buildInputs = [
    pkgs.openssl
    rocm.rocm.clr
    rocm.rocm.hipblas
    rocm.rocm.rocblas
  ];
  env.ROCM_PATH = "${rocm}";
  cmakeFlags = [
    "-DCMAKE_HIP_ARCHITECTURES=gfx1151"
    "-DCMAKE_HIP_COMPILER=${rocm}/lib/llvm/bin/clang++"
    "-DCMAKE_HIP_COMPILER_ROCM_ROOT=${rocm}"
    "-DSTRIX_ENABLE_HIP_RUNTIME=ON"
    "-DSTRIX_ENABLE_EXPERIMENTAL_Q4K_A8_RUNTIME=ON"
    "-DSTRIX_USE_OPENSSL_SHA256=ON"
    "-DSTRIX_SOURCE_GIT_SHA=${rev}"
    "-DSTRIX_WARNINGS_AS_ERRORS=OFF"
    "-DBUILD_TESTING=OFF"
  ];
  ninjaFlags = [
    "strix"
    "strix-serve"
    "strix-tokenize"
    "strix-hip-decode-token"
  ];
  # Keep the GPU code unchanged.
  dontStrip = true;
  # The launcher finds its model registry in share/strix, next to bin.
  installPhase = ''
    runHook preInstall
    install -Dm755 -t $out/bin strix strix-serve strix-tokenize strix-hip-decode-token
    mkdir -p $out/share
    cp -r share/strix $out/share/strix
    cp -r ../data/draft-vocab $out/share/strix/draft-vocab
    runHook postInstall
  '';
  doInstallCheck = true;
  installCheckPhase = ''
    $out/bin/strix models list
    $out/bin/strix-serve --help > /dev/null
  '';
  meta.license = pkgs.lib.licenses.asl20;
}
