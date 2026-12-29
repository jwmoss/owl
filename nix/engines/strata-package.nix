# Strata Terminal (the headless server) and its engines for Strix Halo, from the upstream release.
# The files stay unchanged, because Strata checks the hash of each engine file. They run in an FHS env.
{ pkgs }:
let
  release = "0.2.45";
  version = "0.1.97";
  unpack =
    name: sha256:
    pkgs.stdenvNoCC.mkDerivation {
      pname = name;
      inherit version;
      src = pkgs.fetchurl {
        url = "https://github.com/Niko1221/Strata/releases/download/v${release}/${name}.tar.gz";
        inherit sha256;
      };
      sourceRoot = ".";
      installPhase = "cp -r . $out";
      dontFixup = true;
    };
  control = unpack "strata-control-${version}-linux-x86_64" "1d7a1268dcecb5e429fdf8ff60f84880e22624a0a5afdb222dee8a56fc4ad836";
  halo = "linux-x86_64-hip-halo";
  # Qwen3.8-Flash-Next uses the main engine. Qwen4-35B-A3B has its own build.
  components = pkgs.runCommand "strata-components-${version}" { } ''
    mkdir -p $out/engine $out/shapes/q4_lite/engine
    ln -s ${unpack "strata-engine-${version}-${halo}" "ab7d1d12c4f1d2edb558862a206826f86cd13fc51eeda09a08c1d9ca5742e673"} \
      $out/engine/${version}-${halo}
    ln -s ${unpack "strata-q4-lite-${version}-${halo}" "514b5f1f2ef7cb632bd5278ed1eac63aa9ee49591188c10a29423a3c0e7dcc8a"} \
      $out/shapes/q4_lite/engine/${version}-${halo}
  '';
in
pkgs.buildFHSEnv {
  pname = "strata-env";
  inherit version;
  # The same system libraries as in the upstream AMD image.
  targetPkgs = p: [
    p.stdenv.cc.cc.lib
    p.numactl
    p.zlib
    p.libdrm
    p.elfutils
    p.ncurses
    p.pciutils
    p.procps
  ];
  profile = ''
    export STRATA_NO_AUTO_UPDATE=1 PYTHONNOUSERSITE=1 PYTHONDONTWRITEBYTECODE=1
    export PATH=${control}/bin:$PATH
  '';
  runScript = "bash";
  passthru = { inherit control components; };
  meta.license = pkgs.lib.licenses.mit;
}
