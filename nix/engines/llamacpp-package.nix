# llama.cpp with the ROCm options of Lychee-Technology/llama-cpp-for-strix-halo, built from source.
{ pkgs }:
let
  rocm = pkgs.rocmPackages;
in
import ./llama-cpp-package.nix {
  inherit pkgs;
  pname = "llama-cpp-strix-halo";
  version = "b13792";
  owner = "ggml-org";
  rev = "4ce0974e706b419540b3b3e94d08210963761654";
  hash = "sha256-hRKd/+X4+rb5Ezz96eTdxJMqbiGs2Y5FhyWTwjlBzh8=";
  buildInputs = [
    rocm.clr
    rocm.rocblas
    rocm.hipblas
  ];
  # Lychee also sets GGML_HIP_UMA and GGML_HIP_ROCWMMA_FATTN. This llama.cpp version has neither option.
  cmakeFlags = [
    "-DGGML_HIP=ON"
    "-DGGML_CUDA_FA_ALL_QUANTS=ON"
    "-DCMAKE_HIP_COMPILER=${rocm.clr.hipClangPath}/clang++"
    "-DCMAKE_HIP_ARCHITECTURES=gfx1151"
    # https://github.com/ggml-org/llama.cpp/issues/19984
    "-DCMAKE_HIP_FLAGS=-mllvm --amdgpu-unroll-threshold-local=600"
  ];
}
