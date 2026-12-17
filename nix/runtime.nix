# Maya builds its HIP extensions in a writable venv. Keep /opt/rocm local to its namespace.
{ pkgs }:
let
  archive = pkgs.fetchurl {
    url = "https://repo.amd.com/rocm/tarball-multi-arch/therock-dist-linux-gfx1151-7.14.1.tar.gz";
    sha256 = "c40e8f2bd6630a7d11557c762b99c6fa8afb04c9bd0e51ed1675ee1ca24afb00";
  };
  rocm = pkgs.runCommand "rocm-gfx1151-7.14.1" { } ''
    mkdir "$out"
    tar -xzf ${archive} -C "$out"
    test -x "$out/bin/hipcc"
  '';
in
pkgs.buildFHSEnv {
  name = "owl-hip";
  targetPkgs =
    p: with p; [
      python312
      # gcc.cc below also has unwrapped compilers. Keep the wrapped ones in /usr/bin:
      # the unwrapped c++ cannot find crti.o and Scrt1.o.
      (lib.hiPrio gcc)
      # The HIP clang finds the C++ and C headers through /usr/include and /usr/lib/gcc.
      # Without these, its compiler check fails: 'cstdlib' file not found.
      gcc.cc
      glibc.dev
      gnumake
      cmake
      ninja
      git
      curl
      gnutar
      gzip
      which
      pciutils
      numactl
      elfutils
      libdrm
      zlib
      openssl
      libxml2
      ncurses
      libffi
    ];
  extraBwrapArgs = [ "--ro-bind ${rocm} /opt/rocm" ];
  profile = ''
    export ROCM_PATH=/opt/rocm HIP_PATH=/opt/rocm HIP_PLATFORM=amd
    export PATH=/opt/rocm/bin:/opt/rocm/lib/llvm/bin:$PATH
    export LD_LIBRARY_PATH=/opt/rocm/lib:/opt/rocm/lib/rocm_sysdeps/lib:/opt/rocm/lib/llvm/lib:$LD_LIBRARY_PATH
  '';
}
