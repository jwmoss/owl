{
  description = "Owl inference services for AMD Strix Halo";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/0e38b80e89954d74990f056730ca713b6d95cdd6";
  # gufo v0.42.0, with its own ROCm toolchain
  inputs.gufo.url = "github:gufo-org/gufo/4c07096a292d2ae55860fab8996bac94c3f8f513";

  outputs =
    {
      self,
      nixpkgs,
      gufo,
    }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      gufoPackage = gufo.packages.${system}.release;
    in
    {
      nixosModules.default = import ./nix/module.nix { inherit gufoPackage; };
      packages.${system}.gufo = gufoPackage;
      checks.${system} = import ./nix/checks.nix {
        inherit pkgs;
        module = self.nixosModules.default;
        inherit (nixpkgs.lib) nixosSystem;
      };
    };
}
