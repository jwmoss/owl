# DwarfStar (antirez/ds4), ROCm build for gfx1151. The build steps come from paolino/dwarfstar-nix.
{
  pkgs,
  version ? "0-unstable-2026-12-27",
}:
let
  inherit (pkgs) lib stdenv;
  rocm = pkgs.rocmPackages;
  gcc = stdenv.cc.cc;
  headers = [
    rocm.clr
    rocm.hipblas
    rocm.hipblas-common
    rocm.hipblaslt
    rocm.rocblas
    rocm.hipcub
    rocm.rocwmma
    rocm.rocprim
  ];
  libraries = [
    rocm.clr
    rocm.hipblas
    rocm.hipblaslt
    rocm.rocblas
  ];
in
stdenv.mkDerivation {
  pname = "ds4";
  inherit version;
  src = pkgs.fetchFromGitHub {
    owner = "antirez";
    repo = "ds4";
    rev = "f2593ef876c0bdbd4456b4fcf98004f261edec6b"; # Upstream has no releases.
    hash = "sha256-8rrljZIuqP1BbCwvc1P6knERAIzl3BdDst7vBe8xigU=";
  };
  nativeBuildInputs = [
    rocm.hipcc
    rocm.llvm.clang
    rocm.llvm.lld
    rocm.llvm.llvm
  ];
  buildInputs = headers;
  env = {
    # Nix removes -mcpu=native. owl has a Zen 5 CPU.
    NATIVE_CPU_FLAG = "-march=znver5";
    ROCM_PATH = "${rocm.clr}";
    HIP_PATH = "${rocm.clr}";
    HIP_CLANG_PATH = "${rocm.llvm.clang}/bin";
  };
  dontConfigure = true;
  # The upstream strix-halo target links with hipcc, and that does not work in Nix. Link with g++ instead.
  buildPhase = ''
    runHook preBuild
    make -j$NIX_BUILD_CORES ds4 ds4-server \
      CORE_OBJS='ds4.o ds4_image.o ds4_distributed.o ds4_tp.o ds4_ssd.o ds4_rocm.o ds4_rocm_compat.o ds4_rocm_unavailable.o ds4_layer_pack.o ds4_engram.o $(ROCM_MMQ_OBJS)' \
      CC=cc HIPCC=hipcc \
      CFLAGS="-O3 -ffast-math -g -march=znver5 -Wall -Wextra -std=c99 -D_GNU_SOURCE -fno-finite-math-only -fPIC -DDS4_ROCM_BUILD" \
      ROCM_CFLAGS="-O3 -ffast-math -g -fno-finite-math-only -pthread -D__HIP_PLATFORM_AMD__ -Wno-unused-command-line-argument --offload-arch=gfx1151 --rocm-device-lib-path=${rocm.rocm-device-libs}/amdgcn/bitcode --gcc-install-dir=${gcc}/lib/gcc/${stdenv.hostPlatform.config}/${gcc.version} -idirafter ${pkgs.glibc.dev}/include ${
        lib.concatMapStringsSep " " (p: "-I${p}/include") headers
      }" \
      DS4_LINK=g++ \
      DS4_LINK_LIBS="-lm -pthread -lhipblas -lhipblaslt -lrocblas -lamdhip64 ${
        lib.concatMapStringsSep " " (p: "-L${p}/lib -Wl,-rpath,${p}/lib") libraries
      }"
    runHook postBuild
  '';
  installPhase = "install -Dm755 ds4 ds4-server -t $out/bin";
  doInstallCheck = true;
  installCheckPhase = "$out/bin/ds4-server --help | grep -- --ssd-streaming";
  meta.license = lib.licenses.mit;
}
