# Standalone UEFI appliance. The reusable module does not set disk or SSH policy.
{ modulesPath, pkgs, ... }:
{
  imports = [ (modulesPath + "/virtualisation/disk-image.nix") ];
  image.format = "raw";
  networking.hostName = "owl";
  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "usb_storage"
    "usbhid"
    "sd_mod"
    "ahci"
  ];
  hardware.cpu.amd.updateMicrocode = true;
  system.stateVersion = "26.05";

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
  # Use the same signed binary cache as gufo CI for the GPU toolchain.
  nix.settings.extra-substituters = [ "https://gufo.cachix.org" ];
  nix.settings.extra-trusted-public-keys = [
    "gufo.cachix.org-1:rfZe3n4lHINgyoACKzs5EthIZmBNvEyCCtufUpth0PE="
  ];
  environment.systemPackages = [
    pkgs.git
    pkgs.rsync
  ];
  services.openssh = {
    enable = true;
    settings = {
      PermitRootLogin = "prohibit-password";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
  };

  services.owl = {
    enable = true;
    maya.enable = true;
    gufo.enable = true;
  };
}
