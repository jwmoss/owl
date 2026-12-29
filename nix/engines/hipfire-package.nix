# Hipfire. A Rust server and GPU daemon with its own model files. The build follows the upstream nix/ folder.
{
  pkgs,
  version ? "0.4.8",
}:
let
  inherit (pkgs) lib;
  rocm = pkgs.rocmPackages;
  src = pkgs.fetchFromGitHub {
    owner = "warpfront";
    repo = "hipfire";
    tag = "v${version}";
    hash = "sha256-hkRRbLHGcnSeHT84JBVuAOD2YLod9IFb2hKAxa2ijnE=";
  };
  common = {
    inherit version src;
    cargoHash = "sha256-VylPkTMDB9ygLajwvn72fV1sLsfDkZgjR8ucqmCiJOY=";
    doCheck = false; # The tests need a GPU.
    dontCargoInstall = true;
    meta.license = [
      lib.licenses.asl20
      lib.licenses.mit
    ];
  };
  # Hipfire wants one ROCm folder with the headers, the libraries, hipcc and the device bitcode.
  rocmRoot = pkgs.symlinkJoin {
    name = "hipfire-rocm-root";
    paths = [
      rocm.clr
      rocm.rocm-runtime
      rocm.rocm-device-libs
    ];
  };
  # The GPU kernels, compiled for gfx1151 only. Without them the daemon compiles each kernel at run time.
  kernels = pkgs.rustPlatform.buildRustPackage (
    common
    // {
      pname = "hipfire-kernels";
      nativeBuildInputs = [
        rocm.clr
        rocm.llvm.clang
      ];
      buildPhase = ''
        export HOME=$TMPDIR HIPFIRE_ROCM_PATH=${rocmRoot}
        bash scripts/compile-kernels.sh gfx1151
      '';
      installPhase = ''
        test -f kernels/compiled/gfx1151/rmsnorm.index.json
        mkdir -p $out/compiled
        cp -r kernels/compiled/gfx1151 $out/compiled/
      '';
      # Keep the GPU code objects unchanged.
      dontStrip = true;
      dontPatchELF = true;
    }
  );
  wrap = "--set-default HIPFIRE_ROCM_PATH ${rocmRoot} --prefix LD_LIBRARY_PATH : ${
    lib.makeLibraryPath [
      rocm.clr
      rocm.rocm-runtime
      rocm.rocm-comgr
      rocm.rocprofiler-register
    ]
  }";
in
pkgs.rustPlatform.buildRustPackage (
  common
  // {
    pname = "hipfire";
    nativeBuildInputs = [ pkgs.makeWrapper ];
    buildPhase = ''
      cargo build --release --offline -j $NIX_BUILD_CORES -p hipfire-daemon -p hipfire-cli
    '';
    # The daemon looks for the kernels folder next to its own binary.
    installPhase = ''
      mkdir -p $out/bin
      ln -s ${kernels} $out/bin/kernels
      cp target/release/daemon $out/bin/hipfire-daemon-unwrapped
      cp target/release/hipfire $out/bin/hipfire-unwrapped
      makeWrapper $out/bin/hipfire-daemon-unwrapped $out/bin/hipfire-daemon ${wrap}
      makeWrapper $out/bin/hipfire-unwrapped $out/bin/hipfire --set HIPFIRE_DAEMON_BIN $out/bin/hipfire-daemon ${wrap}
    '';
    doInstallCheck = true;
    installCheckPhase = ''
      HOME=$TMPDIR $out/bin/hipfire --version | grep -F ${version}
    '';
  }
)
