# Qwenox release for Linux, with its own ROCm libraries. The files stay unchanged and run in an FHS env.
{ pkgs }:
let
  version = "0.1.9";
  files = pkgs.stdenvNoCC.mkDerivation {
    pname = "qwenox-files";
    inherit version;
    src = pkgs.fetchurl {
      url = "https://github.com/IIIIIllllIIIIIlllll/Qwenox/releases/download/v${version}/qwenox-${version}-linux-x64.tar.gz";
      sha256 = "f24e637a1dba7d2f6d646b18084ef809de9533d05081feaa17d2d31167dd9d2b";
    };
    installPhase = "cp -r . $out";
    dontFixup = true;
  };
in
# Usage: qwenox-env engine|api ARGS
pkgs.buildFHSEnv {
  pname = "qwenox-env";
  inherit version;
  targetPkgs = p: [ p.stdenv.cc.cc.lib ];
  # These are the library paths that the upstream start script sets.
  profile = ''
    export LD_LIBRARY_PATH=${files}/build/lib
    export ROCBLAS_TENSILE_LIBPATH=${files}/build/lib/rocblas/library/gfx1151
    export HIPBLASLT_TENSILE_LIBPATH=${files}/build/lib/hipblaslt/library/gfx1151
  '';
  runScript = pkgs.writeShellScript "qwenox-run" ''
    program=$1
    shift
    exec ${files}/build/qwenox-"$program" "$@"
  '';
  passthru = { inherit files; };
  meta.license = pkgs.lib.licenses.agpl3Only;
}
