# HaloFPX engine: the ROCmFPX fork of llama.cpp (Vulkan), from the upstream release.
{ pkgs }:
pkgs.stdenv.mkDerivation rec {
  pname = "halofpx";
  version = "1.7.0";
  src = pkgs.fetchurl {
    url = "https://github.com/julianmb/halofpx/releases/download/v${version}/strix-halo-vulkan-engine-v${version}-linux-x86_64.tar.gz";
    sha256 = "839f3398181d4df0fee61eb266a0ae923b1f6c86b61f89933895a2855399b3df";
  };
  nativeBuildInputs = [ pkgs.autoPatchelfHook ];
  buildInputs = [
    pkgs.openssl
    pkgs.stdenv.cc.cc.lib
    pkgs.vulkan-loader
  ];
  installPhase = ''
    install -Dm755 -t $out/bin bin/*
  '';
  doInstallCheck = true;
  installCheckPhase = ''
    $out/bin/llama-server --version
    $out/bin/llama-server --help > $TMPDIR/help
    for flag in -ngl -fa -ctk -ctv -mm --alias --jinja draft-mtp --spec-draft-n-max --spec-draft-p-min; do
      grep -q -e "$flag" $TMPDIR/help
    done
  '';
  meta.license = with pkgs.lib.licenses; [
    asl20
    mit
  ];
}
