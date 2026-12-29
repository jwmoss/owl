# Strigid from source, through the Nix files in its own repository. Only the NemoChonk Nano extension is built.
{
  pkgs,
  version ? "0.7.1",
}:
let
  inherit (import ./rocm10-package.nix { inherit pkgs; }) rocm;
  src = builtins.fetchTarball {
    url = "https://github.com/strigid-ai/strigid/archive/0b53ee14bd9c4ad267a63612e15ef25d2fcac96d.tar.gz";
    sha256 = "sha256-CTgLx7AkmboamVO/GgKLJf1KY9b78rGyTPdgtzOagUY=";
  };
  # Strigid pins its Rust version. This is the rust-overlay commit from its flake.lock.
  rustPkgs = pkgs.extend (
    import (
      builtins.fetchTarball {
        url = "https://github.com/oxalica/rust-overlay/archive/3634862b2b099c01fad1fad1be7896458f22a279.tar.gz";
        sha256 = "sha256-6bXEjVZ9ZLtXiCQEyTBYIllCpCq3DokJT1bHLCYoWbw=";
      }
    )
  );
  scope = rustPkgs.callPackage "${src}/engine/.devops/nix/scope.nix" {
    revision = "0b53ee1";
    rocmPackages = rocm;
    rustToolchain = rustPkgs.rust-bin.fromRustupToolchainFile "${src}/engine/rust-toolchain.toml";
  };
in
(scope.gufo.override {
  releaseVersion = "strigid-${version}";
  gpuTargets = [ "gfx1151" ];
  iron = null;
  loomRuntime = null;
}).overrideAttrs
  (old: {
    buildInputs = old.buildInputs ++ [ pkgs.openssl ];
    cmakeFlags = old.cmakeFlags ++ [ "-DGUFO_EXTENSIONS=nemochonk_nano" ];
    installCheckPhase = ''
      $out/bin/gufo --version
      $out/bin/gufo --help > /dev/null
      ln -s gufo $out/bin/strigid
    '';
  })
