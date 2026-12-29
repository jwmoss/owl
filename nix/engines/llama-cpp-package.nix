# The llama.cpp server for a Zen 5 CPU. Three engines use this build with different sources and GPU backends.
{
  pkgs,
  pname,
  version,
  owner,
  rev,
  hash,
  buildInputs,
  nativeBuildInputs ? [ ],
  cmakeFlags,
  wrapperArgs ? [ ],
}:
let
  inherit (pkgs) lib;
in
pkgs.stdenv.mkDerivation {
  inherit pname version;
  src = pkgs.fetchFromGitHub {
    inherit owner rev hash;
    repo = "llama.cpp";
  };
  nativeBuildInputs = [
    pkgs.cmake
    pkgs.ninja
    pkgs.pkg-config
    pkgs.makeWrapper
  ]
  ++ nativeBuildInputs;
  buildInputs = [ pkgs.openssl ] ++ buildInputs;
  __structuredAttrs = true; # Some CMake options contain spaces.
  cmakeFlags = [
    "-DCMAKE_C_FLAGS=-march=znver5 -mtune=znver5"
    "-DCMAKE_CXX_FLAGS=-march=znver5 -mtune=znver5"
    "-DGGML_NATIVE=OFF"
    "-DGGML_AVX=ON"
    "-DGGML_AVX2=ON"
    "-DGGML_AVX512=ON"
    "-DGGML_AVX512_VBMI=ON"
    "-DGGML_AVX512_VNNI=ON"
    "-DGGML_BMI2=ON"
    "-DGGML_FMA=ON"
    "-DGGML_F16C=ON"
    "-DBUILD_SHARED_LIBS=ON"
    "-DLLAMA_BUILD_TESTS=OFF"
    "-DLLAMA_BUILD_EXAMPLES=OFF"
    "-DLLAMA_BUILD_IS_DEV=OFF"
    # The prebuilt web page comes from the network. Owl serves only the API.
    "-DLLAMA_USE_PREBUILT_UI=OFF"
    "-DLLAMA_BUILD_NUMBER=${lib.head (builtins.match "[^0-9]*([0-9]*).*" version)}"
    "-DLLAMA_BUILD_COMMIT=${builtins.substring 0 9 rev}"
  ]
  ++ cmakeFlags;
  postFixup = lib.optionalString (wrapperArgs != [ ]) ''
    for bin in llama-server llama-bench; do
      wrapProgram $out/bin/$bin ${lib.escapeShellArgs wrapperArgs}
    done
  '';
  doInstallCheck = true;
  installCheckPhase = ''
    $out/bin/llama-server --version
    $out/bin/llama-server --help > help.txt
    test -s help.txt
  '';
  meta = {
    license = lib.licenses.mit;
    mainProgram = "llama-server";
  };
}
