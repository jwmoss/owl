# The pinned Gufo release with community extensions. Gufo builds each one as a module with its own SDK.
{ pkgs, gufoPackage }:
let
  extensions = [
    (pkgs.fetchFromGitHub {
      owner = "franzmoca";
      repo = "hy4-gufo-extension";
      rev = "e0e0f66645094a0ddbebb16e2116afaf01d502db"; # v0.6.0
      hash = "sha256-+c2BlR39rwUXG1TLqJqeJmnrSQyFbocFmqTAewNJ/P4=";
    })
  ];
  modules = pkgs.runCommand "gufo-extension-modules" { } ''
    export HOME=$TMPDIR GUFO_EXTENSIONS_DIR=$out
    export GUFO_SDK_DIR=${gufoPackage.sdk}/lib/gufo/sdk
    for ext in ${toString extensions}; do
      ${gufoPackage}/bin/gufo extension install $ext --yes
    done
    rm -f $out/.lock
    ${gufoPackage}/bin/gufo extension list
  '';
in
pkgs.runCommand "gufo-with-extensions" { nativeBuildInputs = [ pkgs.makeWrapper ]; } ''
  makeWrapper ${gufoPackage}/bin/gufo $out/bin/gufo --set GUFO_EXTENSIONS_DIR ${modules}
''
