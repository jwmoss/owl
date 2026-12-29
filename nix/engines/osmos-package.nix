# libosmos from source: osmos-serve is the GPU worker and osmos-api is the HTTP server that starts it.
{
  pkgs,
  version ? "0.39.0",
}:
let
  rocm = import ./rocm10-package.nix { inherit pkgs; };
in
pkgs.stdenv.mkDerivation {
  pname = "libosmos";
  inherit version;
  src = pkgs.fetchFromGitHub {
    owner = "mrsirg97-rgb";
    repo = "libosmos";
    tag = "v${version}";
    fetchSubmodules = true;
    hash = "sha256-mruqENqIghJqbAyp5AgFMshQ11hwj9viGZ6o3uK1no8=";
  };
  # The hipcc wrapper does not know where the device libraries or ROCm libs are.
  env.HIPCC_COMPILE_FLAGS_APPEND = "--rocm-path=${rocm} --rocm-device-lib-path=${rocm}/amdgcn/bitcode";
  env.HIPCC_LINK_FLAGS_APPEND = "--rocm-path=${rocm} -L${rocm}/lib";
  buildFlags = [
    "serve"
    "api"
    "ROCM=${rocm}"
  ];
  enableParallelBuilding = true;
  # Keep the GPU code unchanged.
  dontStrip = true;
  installPhase = ''
    runHook preInstall
    install -Dm755 -t $out/bin bin/osmos-serve bin/osmos-api
    runHook postInstall
  '';
  doInstallCheck = true;
  installCheckPhase = ''
    $out/bin/osmos-api --version
    $out/bin/osmos-api --help > /dev/null
    $out/bin/osmos-serve --version
    $out/bin/osmos-serve --help > /dev/null
  '';
  meta.license = pkgs.lib.licenses.mit;
}
