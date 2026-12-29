# Kyojin. The upstream flake has the full recipe (AMD ROCm wheels, the ExLlamaV3 extension, one server per model
# family). This file calls its output function with pinned inputs and the Owl nixpkgs. No new flake inputs are needed.
{
  pkgs,
  version ? "1.9.3",
}:
let
  inherit (pkgs) lib;
  fetch =
    repo: rev: sha256:
    builtins.fetchTarball {
      url = "https://github.com/${repo}/archive/${rev}.tar.gz";
      inherit sha256;
    };
  src = fetch "Yamz-Labs/kyojin" "v${version}" "sha256-ZMSJDjQzfE8ZEv/U20+BffYmwefCRu2Jp68jldPavzk=";
  # The same revisions as in the upstream flake.lock.
  pyproject-nix = import (fetch "pyproject-nix/pyproject.nix"
    "6a8a7881d75b6f98967e7b8069f4ead331384301"
    "sha256-xYOP0Xym1eVGUaHFx+eJEaycFGoiCbst3fZf0xFHP78="
  ) { inherit lib; };
  uv2nix = import (fetch "pyproject-nix/uv2nix" "a24323e9e6ecbbf305c238845ff6c612d50467c0"
    "sha256-wFnDm/o/4OebDlpGFyVXP8DLUx0/gR/jUFuGqmTwsQg="
  ) { inherit lib pyproject-nix; };
  pyproject-build-systems = import (fetch "pyproject-nix/build-system-pkgs"
    "953d35d03a51dbecaf3feb3fb679eb63e90ebeb4"
    "sha256-pyru9MpuXRiyq0Bd4q0nHpL4T6HCuZT4B+alcgAYE4A="
  ) { inherit lib pyproject-nix uv2nix; };
in
((import "${src}/flake.nix").outputs {
  inherit pyproject-nix uv2nix pyproject-build-systems;
  git-hooks-nix.flakeModule = { };
  # Only the packages of one system are needed, so flake-parts itself is not.
  flake-parts.lib.mkFlake =
    _: module:
    (module.perSystem {
      inherit pkgs;
      config = { };
    }).packages;
}).kyojin
