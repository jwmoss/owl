# The pinned stack of pwilkin/strix-halo: its own ROCr and HIP libraries, and its llama.cpp branch.
{ pkgs }:
let
  inherit (pkgs) lib;
  # The fork is HIP 7.16 from ROCm 10.1. Only Gufo's nixpkgs has recipes for that version.
  rocmPkgs =
    import
      (builtins.fetchTree {
        type = "github";
        owner = "gufo-org";
        repo = "nixpkgs";
        rev = "1a6ba8bc6f744f7a843d025e46bc9911b4b6c37d";
        narHash = "sha256-yrZaTHidqCI3oJgXDAobDazn+qdeUD328pk22ZQ/YsI=";
      })
      {
        inherit (pkgs.stdenv.hostPlatform) system;
      };
  # The same GPU targets as Gufo, so that the large math libraries come from its cache.
  rocm = rocmPkgs.rocmPackages_10.overrideScope (
    _final: prev: {
      clr = prev.clr.override {
        localGpuTargets = [
          "gfx1150"
          "gfx1151"
        ];
      };
    }
  );
  src = pkgs.fetchFromGitHub {
    owner = "pwilkin";
    repo = "rocm-systems";
    rev = "7dda3ac6cfe6bbe0b7f08c23a67cfa118d8641a1"; # branch ilintar-experiments
    hash = "sha256-URmOwL8itq2lwzfkRD4QtRuoAcBRHva2sLJ+vl0wjbE=";
  };
  rocr = rocm.rocm-runtime.overrideAttrs {
    version = "10.1-pwilkin";
    inherit src;
  };
  hip =
    (rocm.clr.override {
      rocm-runtime = rocr;
      hip-common.outPath = "${src}/projects/hip";
    }).overrideAttrs
      {
        version = "10.1-pwilkin";
        inherit src;
      };
in
import ./llama-cpp-package.nix {
  pkgs = rocmPkgs;
  pname = "llama-cpp-pwilkin";
  version = "0-unstable-2026-09-16";
  owner = "pwilkin";
  rev = "b0f31f5876ef3856b55f5bb88072cc96e5effafe"; # branch strix-halo
  hash = "sha256-xZcqZroS3rUid6w7bVeilixJxUUFDq5S1EeypWCiZBM=";
  buildInputs = [
    rocm.clr
    rocm.rocblas
    rocm.hipblas
  ];
  cmakeFlags = [
    "-DGGML_HIP=ON"
    "-DGGML_HIP_GRAPHS=ON"
    "-DGGML_HIP_NO_VMM=ON"
    "-DGGML_HIP_MMQ_MFMA=ON"
    "-DGGML_HIP_RCCL=OFF"
    "-DGGML_CUDA_FA=ON"
    "-DGGML_CUDA_FA_ALL_QUANTS=OFF"
    "-DCMAKE_HIP_COMPILER=${rocm.clr.hipClangPath}/clang++"
    "-DCMAKE_HIP_ARCHITECTURES=gfx1151"
  ];
  # As in upstream's launcher: use the two libraries of the fork, and turn on its retained PM4 graphs.
  wrapperArgs = [
    "--prefix"
    "LD_LIBRARY_PATH"
    ":"
    (lib.makeLibraryPath [
      hip
      rocr
    ])
  ]
  ++ [
    "--set-default"
    "HSA_OVERRIDE_GFX_VERSION"
    "11.5.1"
    "--set-default"
    "DEBUG_HIP_GRAPH_PM4"
    "1"
  ];
}
