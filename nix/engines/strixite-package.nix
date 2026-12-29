# strixite server from source. Its CMake build needs one ROCm tree and the clang from that tree.
{
  pkgs,
  version ? "0.8.0",
}:
let
  rocm = import ./rocm10-package.nix { inherit pkgs; };
in
pkgs.stdenv.mkDerivation {
  pname = "strixite";
  inherit version;
  src = pkgs.fetchFromGitHub {
    owner = "shawnshekari";
    repo = "strixite";
    tag = "v${version}";
    hash = "sha256-t3v4ymuPpKd4SdKUR+82A2TXNYDbPchG5lPwILtn4lQ=";
  };
  nativeBuildInputs = [
    pkgs.cmake
    pkgs.ninja
    pkgs.python3
  ];
  cmakeFlags = [
    "-DSTRIX_ROCM_ROOT=${rocm}"
    "-DCMAKE_C_COMPILER=${rocm}/lib/llvm/bin/clang"
    "-DCMAKE_CXX_COMPILER=${rocm}/lib/llvm/bin/clang++"
    "-DCMAKE_AR=${rocm}/lib/llvm/bin/llvm-ar"
    "-DCMAKE_RANLIB=${rocm}/lib/llvm/bin/llvm-ranlib"
  ];
  ninjaFlags = [ "strix_server" ];
  # Keep the GPU code unchanged.
  dontStrip = true;
  installPhase = ''
    runHook preInstall
    install -Dm755 strix_server $out/bin/strix_server
    install -Dm644 -t $out/share/strixite ../deploy/*.conf
    runHook postInstall
  '';
  doInstallCheck = true;
  installCheckPhase = "$out/bin/strix_server --help > /dev/null";
  meta.license = pkgs.lib.licenses.agpl3Only;
}
