# Gufo 0.43.0 with the DeepRiver patches. It uses the toolchain of the pinned Gufo package.
# deepspire-package.nix gives its own patches to this build.
{
  pkgs,
  gufoPackage,
  pname ? "deepriver",
  patchSrc ? pkgs.fetchFromGitHub {
    owner = "BlackRiver-AI";
    repo = "DeepRiver-Flash-Server";
    rev = "676434f0408f6884801fff1b2837087697d6b4e0"; # v0.5.0 and one more patch
    hash = "sha256-ez0ui2LqNTjhb4o6GzqZy9jLdPOF1Z7I5yTMuGSdKUQ=";
  },
}:
let
  rev = "b4ffa663343bc76d565d554a91a4985e8fe005e7"; # Both projects pin this commit.
  # Gufo's Nix code reads this tree during evaluation, so it is fetched then too.
  gufoSrc = builtins.fetchTree {
    type = "github";
    owner = "gufo-org";
    repo = "gufo";
    inherit rev;
    narHash = "sha256-Q2RdGx7azf6MHACjP6mOCi6RnQLXN5aGKzrNrjts8rE=";
  };
  # The same steps as upstream's prepare-source.sh. The checksums cover the complete patched tree.
  patched = pkgs.runCommand "source" { } ''
    cp -r ${gufoSrc} $out
    chmod -R u+w $out
    cd $out
    export LC_ALL=C
    for p in ${patchSrc}/patches/*.patch; do
      patch --batch --forward --silent -p1 < $p
    done
    sha256sum --check --quiet ${patchSrc}/patches/patched-tree.sha256
  '';
in
(gufoPackage.override {
  sourceRoot = gufoSrc;
  revision = rev;
  releaseVersion = "0.43.0-${pname}";
  extensionsFromLock = false;
  gpuTargets = [ "gfx1151" ];
  # The DeepSeek extension uses neither NPU designs nor Loom.
  iron = null;
  loomRuntime = null;
}).overrideAttrs
  (old: {
    inherit pname;
    src = patched;
    cmakeFlags = old.cmakeFlags ++ [ "-DGUFO_EXTENSIONS=deepseek41flash" ];
    # Gufo reports "explicit" for a build with an extension list.
    installCheckPhase =
      builtins.replaceStrings [ "Extension selection: discovery" ] [ "Extension selection: explicit" ]
        old.installCheckPhase;
  })
