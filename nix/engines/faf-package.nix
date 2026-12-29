# faf server from source. Its CMake build needs one ROCm tree and the clang from that tree.
{
  pkgs,
  version ? "2.3.1",
}:
let
  rocm = import ./rocm10-package.nix { inherit pkgs; };
in
pkgs.stdenv.mkDerivation {
  pname = "faf";
  inherit version;
  src = pkgs.fetchFromGitHub {
    owner = "Cheblan";
    repo = "faf";
    tag = version;
    hash = "sha256-Qo8sQN6EweNNAOqoCGQFAoFQHCVlkXaFbBlkTjJvokg=";
  };
  nativeBuildInputs = [
    pkgs.cmake
    pkgs.ninja
    pkgs.python3
  ];
  cmakeFlags = [
    "-DFAF_ROCM_ROOT=${rocm}"
    "-DCMAKE_C_COMPILER=${rocm}/lib/llvm/bin/clang"
    "-DCMAKE_CXX_COMPILER=${rocm}/lib/llvm/bin/clang++"
    "-DCMAKE_AR=${rocm}/lib/llvm/bin/llvm-ar"
    "-DCMAKE_RANLIB=${rocm}/lib/llvm/bin/llvm-ranlib"
  ];
  ninjaFlags = [ "faf-server" ];
  # Keep the GPU code unchanged.
  dontStrip = true;
  installPhase = ''
    runHook preInstall
    install -Dm755 faf-server $out/bin/faf-server
    install -Dm644 -t $out/share/faf ../deploy/*.conf
    runHook postInstall
  '';
  doInstallCheck = true;
  installCheckPhase = "$out/bin/faf-server --help > /dev/null";
  meta.license = pkgs.lib.licenses.agpl3Only;
}
