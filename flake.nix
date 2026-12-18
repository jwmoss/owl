{
  description = "Owl inference services for AMD Strix Halo";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  inputs.gufo.url = "github:gufo-org/gufo/v0.42.0";

  inputs.maya.url = "github:mw00/project-maya/v1.2.21";
  inputs.maya.flake = false;

  outputs =
    {
      self,
      nixpkgs,
      gufo,
      maya,
    }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      gufoPackage = gufo.packages.${system}.default;
    in
    {
      nixosModules.default = import ./nix/module.nix { inherit gufoPackage maya; };
      nixosConfigurations.owl = nixpkgs.lib.nixosSystem {
        inherit system;
        modules = [
          self.nixosModules.default
          ./nix/host.nix
          { system.configurationRevision = self.rev or null; }
        ];
      };
      packages.${system} = {
        image = self.nixosConfigurations.owl.config.system.build.image;
        gufo = gufoPackage;
      };
      checks.${system} = import ./nix/checks.nix {
        inherit pkgs;
        module = self.nixosModules.default;
        inherit (nixpkgs.lib) nixosSystem;
      };
    };
}
