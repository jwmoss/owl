# Deepspire: the DeepRiver build with more patches, and the tools that make its EXL3 expert file.
{ pkgs, gufoPackage }:
let
  src = pkgs.fetchFromGitHub {
    owner = "DravenRayne";
    repo = "Deepspire-strix-halo";
    rev = "4873bb70dbe6fc8a881adf8ea83d06ae66e44a5f"; # v0.8.0
    hash = "sha256-if0emZvqVw+OHSLv/sRRVmwvdrkIUz+j7iUqJCnIADY=";
  };
  server = import ./deepriver-package.nix {
    inherit pkgs gufoPackage;
    pname = "deepspire";
    patchSrc = src;
  };
  python = pkgs.python3.withPackages (p: [ p.numpy ]);
in
pkgs.runCommand "deepspire-with-tools" { nativeBuildInputs = [ pkgs.makeWrapper ]; } ''
  mkdir -p $out/bin $out/lib/deepspire
  ln -s ${server}/bin/gufo $out/bin/gufo
  cp ${src}/tools/{build_dsv41_expert_sidecar,verify_exl3_sidecar,exl3_ref}.py $out/lib/deepspire/
  makeWrapper ${python}/bin/python3 $out/bin/deepspire-build-sidecar \
    --add-flags $out/lib/deepspire/build_dsv41_expert_sidecar.py
  makeWrapper ${python}/bin/python3 $out/bin/deepspire-verify-sidecar \
    --add-flags $out/lib/deepspire/verify_exl3_sidecar.py
  $out/bin/deepspire-build-sidecar --help > /dev/null
  $out/bin/deepspire-verify-sidecar --help > /dev/null
''
