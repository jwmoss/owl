# CIRU runtime for Qwen3.8 Flash. The upstream gfx1151 release files, with the ROCm libraries that upstream pins.
{
  pkgs,
  version ? "6.1.0",
}:
let
  inherit (pkgs) lib;
  # The files from upstream's install-rocm.py step.
  rocm = pkgs.fetchurl {
    url = "https://github.com/halo-box/strix-llama.cpp/releases/download/b1064/llama-b1064-ubuntu-rocm-gfx1151-x64.zip";
    sha256 = "53f93341b360099cf8ea9018ae0cdce6af2386741ed2436e51197eebedd07d01";
  };
  # The loader and the C and C++ libraries. The launcher starts the server through this loader.
  loader = pkgs.symlinkJoin {
    name = "ciru-loader";
    paths = [
      pkgs.glibc
      pkgs.stdenv.cc.cc.lib
    ];
  };
  python = pkgs.python3;
in
pkgs.stdenv.mkDerivation {
  pname = "ciru";
  inherit version;
  src = pkgs.fetchurl {
    url = "https://github.com/ciru-ai/Qwen3.8-Flash-CIRU-STRIX-IU4/releases/download/v${version}/flash-v${version}-gfx1151-linux-runtime.tar.gz";
    sha256 = "3551c138a943a077459b023230253d54d6a209b8a02cda64ad79fff7bfaa7534";
  };
  sourceRoot = ".";
  nativeBuildInputs = [ pkgs.makeWrapper ];
  dontConfigure = true;
  dontBuild = true;
  # The launcher checks the SHA-256 of every file. Keep all files unchanged.
  dontFixup = true;
  installPhase = ''
    mkdir -p $out/bin $out/lib/ciru
    cp -a bin licenses LICENSE NOTICE.md runtime.json run-server.py install-rocm.py $out/lib/ciru/
    ${python}/bin/python3 $out/lib/ciru/install-rocm.py --archive ${rocm}
    makeWrapper ${python}/bin/python3 $out/bin/ciru-server \
      --add-flags "$out/lib/ciru/run-server.py --compat-lib-dir ${loader}/lib"
  '';
  doInstallCheck = true;
  installCheckPhase = ''
    $out/bin/ciru-server --check > libraries.txt
    if grep "not found" libraries.txt; then exit 1; fi
  '';
  meta.license = lib.licenses.mit;
}
