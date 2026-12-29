# The Vulkan fork of llama.cpp from Nathanw1014/strix-halo-llamacpp, with the RADV driver from nixpkgs.
{ pkgs }:
import ./llama-cpp-package.nix {
  inherit pkgs;
  pname = "strix-halo-llamacpp";
  version = "0.8.0";
  owner = "Nathanw1014";
  rev = "629d2f7b45285e3f7556648c50c167159c532476"; # tag v0.8.0
  hash = "sha256-cgLtynfLR52JhPXfD9eXk/tQ2ovnQhUuYRy6Vq57Meg=";
  nativeBuildInputs = [ pkgs.shaderc ];
  buildInputs = [
    pkgs.vulkan-headers
    pkgs.vulkan-loader
    pkgs.spirv-headers
  ];
  cmakeFlags = [
    "-DGGML_VULKAN=ON"
    "-DGGML_TRELLIS=ON"
    "-DGGML_EXL3=ON"
  ];
  # Upstream ships its own Mesa 26.2.4. The Mesa in nixpkgs is newer.
  wrapperArgs = [
    "--set"
    "VK_DRIVER_FILES"
    "${pkgs.mesa}/share/vulkan/icd.d/radeon_icd.x86_64.json"
  ];
}
