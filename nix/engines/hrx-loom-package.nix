# AMD Loom kernel compiler, from the upstream wheel.
{ pkgs }:
pkgs.stdenv.mkDerivation rec {
  pname = "hrx-loom";
  version = "0.3.0";
  src = pkgs.fetchPypi {
    pname = "hrx_loom";
    inherit version;
    format = "wheel";
    python = "py3";
    dist = "py3";
    abi = "none";
    platform = "manylinux_2_39_x86_64";
    sha256 = "6252bb0df262351175bdb2c4aaca22ffa63d80d791659aa4d2fa5c92a0af426f";
  };
  nativeBuildInputs = [
    pkgs.unzip
    pkgs.autoPatchelfHook
  ];
  buildInputs = [ pkgs.stdenv.cc.cc.lib ];
  unpackPhase = "unzip -q $src";
  installPhase = ''
    mkdir -p $out/bin
    cp hrx_loom-*.data/scripts/{libiree.so,libloomc.so,loom-compile} $out/bin/
    chmod +x $out/bin/*
  '';
}
