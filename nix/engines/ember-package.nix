# Ember server from source. The build makes GPU code for gfx1151 only.
{
  pkgs,
  version ? "2026.9.11",
}:
let
  rocm = import ./rocm10-package.nix { inherit pkgs; };
  rev = "b9287bd31a9ed5c601b796ee8dedbb0290cf5557";
in
pkgs.stdenv.mkDerivation {
  pname = "ember";
  inherit version;
  src = pkgs.fetchFromGitHub {
    owner = "otheru-ai";
    repo = "ember";
    inherit rev;
    hash = "sha256-DBjimAaI4aFLNDu0nC1ZdzED1UmzOjeNmRik1m6xdwg=";
  };
  nativeBuildInputs = [
    pkgs.cmake
    pkgs.ninja
    pkgs.pkg-config
    pkgs.python3
  ];
  buildInputs = [
    pkgs.zlib
    pkgs.libjpeg_turbo
    rocm.rocm.clr
    rocm.rocm.hipblas
    rocm.rocm.hipcub
    rocm.rocm.rocblas
    rocm.rocm.rocprim
    rocm.rocm.rocwmma
  ];
  env = {
    ROCM_PATH = "${rocm}";
    # The HIP compiler does not see header-only ROCm packages from buildInputs.
    HIPFLAGS = pkgs.lib.concatMapStringsSep " " (p: "-isystem ${p}/include") [
      rocm.rocm.hipcub
      rocm.rocm.rocprim
      rocm.rocm.rocwmma
    ];
  };
  # Nix strips -march=native. owl has a Zen 5 CPU.
  postPatch = "substituteInPlace engine/ggml/src/ggml-cpu/CMakeLists.txt --replace-fail -march=native -march=znver5";
  cmakeFlags = [
    "-DEMBER_ENGINE=ON"
    "-DBUILD_SHARED_LIBS=OFF"
    "-DEMBER_CONFIGURED_GIT_HEAD=${rev}"
    "-DCMAKE_HIP_COMPILER=${rocm}/lib/llvm/bin/clang++"
    "-DCMAKE_HIP_COMPILER_ROCM_ROOT=${rocm}"
  ];
  ninjaFlags = [ "ember-dflash" ];
  # Keep the GPU code unchanged.
  dontStrip = true;
  installPhase = ''
    runHook preInstall
    install -Dm755 ember-dflash $out/bin/ember-dflash
    runHook postInstall
  '';
  doInstallCheck = true;
  installCheckPhase = "$out/bin/ember-dflash --help > /dev/null";
  meta.license = pkgs.lib.licenses.mit;
}
