# hon6. A llama.cpp fork for Qwen4 on gfx1151. libhon6rt.so is its own token generator, loaded by llama-server.
{
  pkgs,
  version ? "2026.12.10",
}:
let
  inherit (pkgs) lib;
  rocm = pkgs.rocmPackages;
in
pkgs.stdenv.mkDerivation {
  pname = "hon6";
  inherit version;
  src = pkgs.fetchFromGitHub {
    owner = "hon6";
    repo = "hon6-qwen4-inference";
    tag = "v${version}";
    hash = "sha256-1G3fsAWjgbl1lmgyhGF+MjbGP4i1CRXS/J/JN7+mPQw=";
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
    # The HIP compiler does not see the include folders of buildInputs.
    HIPFLAGS = "-DGGML_HIP_NO_KPRO ${
      lib.concatMapStringsSep " " (p: "-I${p}/include") [
        rocm.hipcub
        rocm.rocprim
        rocm.hipblaslt
        rocm.hipblas-common
      ]
    }";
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
    "-DGGML_HIP_GRAPHS=ON"
    "-DGGML_HIP_NO_VMM=ON"
    "-DLLAMA_BUILD_TESTS=OFF"
    "-DLLAMA_BUILD_EXAMPLES=OFF"
    "-DLLAMA_USE_PREBUILT_UI=OFF"
  ];
  # Upstream has no install rule for the generator library.
  postInstall = ''
    cp bin/libhon6rt.so $out/lib/
    rpath=$(patchelf --print-rpath $out/lib/libhon6rt.so)
    rpath=$(printf '%s\n' "$rpath" | tr ':' '\n' | grep -v '^/build/' | paste -sd:)
    patchelf --set-rpath "$out/lib''${rpath:+:$rpath}" $out/lib/libhon6rt.so
  '';
  doInstallCheck = true;
  installCheckPhase = ''
    ${pkgs.glibc.bin}/bin/ldd $out/lib/libhon6rt.so $out/bin/llama-server > ldd.txt
    if grep "not found" ldd.txt; then exit 1; fi
    if patchelf --print-rpath $out/lib/libhon6rt.so | grep "/build/"; then exit 1; fi
    $out/bin/llama-server --version
    $out/bin/llama-server --help > help.txt
  '';
  meta.license = lib.licenses.mit;
}
