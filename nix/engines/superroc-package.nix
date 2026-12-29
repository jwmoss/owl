# Super Roc. A fork of Gufo with its own GGUF formats and kernels. The build copies the upstream .devops/nix recipe.
{
  pkgs,
  version ? "0.27.3",
}:
let
  inherit (pkgs) lib;
  rocm = pkgs.rocmPackages;
  revision = "4092f20";
  src = pkgs.fetchFromGitHub {
    owner = "kingjones30";
    repo = "superroc";
    tag = "v${version}";
    hash = "sha256-zyqxtbZW3zAq1WCS4UcEuPYLa9VGzylWssRRCVAIHfE=";
  };
  # Upstream patches the ROCm runtime. The patch stops memory compaction from pausing the GPU queues.
  runtime = rocm.rocm-runtime.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ "${src}/.devops/nix/patches/rocr-fixed-cwsr.patch" ];
  });
in
pkgs.stdenv.mkDerivation {
  pname = "superroc";
  inherit version src;
  nativeBuildInputs = [
    pkgs.cmake
    pkgs.ninja
    pkgs.pkg-config
    pkgs.makeWrapper
    rocm.clr
  ];
  buildInputs = [
    pkgs.icu
    pkgs.curl
    pkgs.libpng
    pkgs.libjpeg
    pkgs.libwebp
    pkgs.openssl
    pkgs.ffmpeg-headless
    rocm.clr
    rocm.rocm-runtime
    rocm.hipblas
    rocm.hipblaslt
    rocm.hipcub
    rocm.rocprim
    rocm.rocwmma
    rocm.rocblas
  ];
  cmakeFlags = [
    "-DCMAKE_BUILD_TYPE=RelWithDebInfo"
    "-DBUILD_TESTING=OFF"
    "-DSUPERROC_RELEASE_VERSION=${version}"
    "-DSUPERROC_REVISION=${revision}"
    "-DSUPERROC_FFMPEG_EXECUTABLE=${pkgs.ffmpeg-headless}/bin/ffmpeg"
    "-DSUPERROC_FFPROBE_EXECUTABLE=${pkgs.ffmpeg-headless}/bin/ffprobe"
    "-DCMAKE_HIP_COMPILER=${rocm.llvm.clang}/bin/clang"
    # The HIP compiler does not see the include folders of buildInputs.
    "-DCMAKE_HIP_FLAGS=-I${rocm.rocm-runtime}/include"
  ];
  postFixup = ''
    wrapProgram $out/bin/superroc --prefix LD_LIBRARY_PATH : ${runtime}/lib
  '';
  doInstallCheck = true;
  installCheckPhase = ''
    $out/bin/superroc --version | grep -F "Super Roc ${version} (${revision})"
    $out/bin/superroc --help > /dev/null
  '';
  meta.license = lib.licenses.mit;
}
