# Loom from ROCm/hrx-system. The wheel holds loom-serve, its libraries and the loom-fetch download tool.
{ pkgs }:
pkgs.python3Packages.buildPythonApplication rec {
  pname = "hrx-loom";
  version = "0.3.0";
  format = "wheel";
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
  nativeBuildInputs = [ pkgs.autoPatchelfHook ];
  buildInputs = [ pkgs.stdenv.cc.cc.lib ];
  dependencies = [ pkgs.python3Packages.huggingface-hub ];
  dontStrip = true;
  doInstallCheck = true;
  installCheckPhase = ''
    $out/bin/loom-serve --help | grep -q memory_bytes
    $out/bin/loom-fetch --help | grep -q materialize
  '';
  meta.license = pkgs.lib.licenses.asl20;
}
