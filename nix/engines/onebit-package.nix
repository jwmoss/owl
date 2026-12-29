# 1bit engine release for Linux. The source is Apache-2.0, but some parts are closed (see LICENSE-BINARY).
# That license allows free use but no changed binaries, so they run as they are in an FHS env.
{ pkgs }:
let
  version = "2026.52";
  engine = pkgs.stdenvNoCC.mkDerivation {
    pname = "1bit-engine-files";
    inherit version;
    src = pkgs.fetchurl {
      url = "https://github.com/1bit-MONSTER/engine/releases/download/v${version}/1bit-engine-${version}-linux-x86_64.tar.zst";
      sha256 = "6e633f982053d670322e288570c1cef57ef48e12345ff09a4603ca2704aeb81c";
    };
    nativeBuildInputs = [ pkgs.zstd ];
    sourceRoot = ".";
    installPhase = "cp -r opt/1bit/engine $out";
    dontFixup = true;
  };
  # The GGUF route needs the HSA runtime from AMD. This is the same archive as in runtime.nix.
  hsa =
    pkgs.runCommand "rocm-hsa-7.14.1"
      {
        src = pkgs.fetchurl {
          url = "https://repo.amd.com/rocm/tarball-multi-arch/therock-dist-linux-gfx1151-7.14.1.tar.gz";
          sha256 = "c40e8f2bd6630a7d11557c762b99c6fa8afb04c9bd0e51ed1675ee1ca24afb00";
        };
      }
      ''
        mkdir $out
        tar -xzf $src -C $out --wildcards '*lib/libhsa-runtime64.so*' \
          '*lib/librocprofiler-register.so*' '*lib/rocm_sysdeps/lib/*.so*'
        test -s $out/lib/libhsa-runtime64.so.1
      '';
in
pkgs.buildFHSEnv {
  pname = "1bit";
  inherit version;
  targetPkgs = p: [
    p.python3
    p.openssl
    p.pcre2
    p.zlib
    p.stdenv.cc.cc.lib
  ];
  extraBwrapArgs = [ "--ro-bind ${hsa} /opt/rocm-therock" ];
  runScript = "${engine}/1bit";
  passthru = { inherit engine hsa; };
}
