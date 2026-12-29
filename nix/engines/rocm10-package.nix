# ROCm 10.1 for engine builds. Gufo publishes this nixpkgs fork and its binary cache. flake.lock pins the same commit.
{ pkgs }:
let
  inherit
    (import
      (builtins.fetchTarball {
        url = "https://github.com/gufo-org/nixpkgs/archive/1a6ba8bc6f744f7a843d025e46bc9911b4b6c37d.tar.gz";
        sha256 = "sha256-yrZaTHidqCI3oJgXDAobDazn+qdeUD328pk22ZQ/YsI=";
      })
      {
        inherit (pkgs.stdenv.hostPlatform) system;
        config = { };
        overlays = [ ];
      }
    )
    rocmPackages_10
    ;
  # Gufo builds its libraries for these two GPUs, so this choice hits the binary cache.
  rocm = rocmPackages_10.overrideScope (
    _: prev: {
      clr = prev.clr.override {
        localGpuTargets = [
          "gfx1150"
          "gfx1151"
        ];
      };
    }
  );
in
# One tree with the layout of /opt/rocm. Most engines expect that layout.
pkgs.symlinkJoin {
  name = "rocm-10.1-root";
  paths = [
    rocm.clr
    rocm.rocm-runtime
    rocm.rocm-comgr
    rocm.rocm-device-libs
    rocm.rocm-core
  ];
  postBuild = ''
    rm -rf $out/llvm $out/lib/llvm $out/nix-support
    ln -s ${rocm.llvm.rocm-toolchain} $out/lib/llvm
    ln -s lib/llvm $out/llvm
  '';
  passthru = { inherit rocm; };
}
