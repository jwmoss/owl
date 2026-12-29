# NAPKIN: GPU and NPU engine with prebuilt native parts. They need ROCm 10.3, so they run in an FHS env.
{ pkgs }:
let
  inherit (pkgs) lib;
  version = "2.9.0";
  src = pkgs.fetchFromGitHub {
    owner = "mavizao";
    repo = "napkin";
    tag = "v${version}";
    hash = "sha256-XCNY81rLXextoFMB2xn0TklHR5kZkzhSHLNuZ6A1z2w=";
  };
  # The engine files that `napkin pull` gets from the releases. `napkin pull` checks and installs them.
  engines =
    lib.mapAttrs'
      (
        id: sha256:
        let
          name = "napkin-${id}-engine-linux.tar.001";
        in
        lib.nameValuePair id (
          pkgs.fetchurl {
            inherit name sha256;
            url = "https://github.com/mavizao/napkin/releases/download/engine-${id}-v9/${name}";
          }
        )
      )
      {
        "qwen4-35b-a3b" = "145e0c71d04416adc9aee9c86fc8718f6591c219efe06ff1367130150e07d930";
        "mistral-5-nano" = "a3d5a54e2a2721ab54b0cf67e7b408f595a7ea9e7b9a9b7f7ca0e98e4ca81d69";
        "qwen3.8-flash-next" = "bb03b8bc45f33500475a90c4f8f7e745f595fb856af9f4b24ef3b65958490fce";
      };
  rocm = pkgs.runCommand "rocm-sdk-core-10.3.0rc1" { nativeBuildInputs = [ pkgs.unzip ]; } ''
    unzip -q ${
      pkgs.fetchurl {
        url = "https://rc.repo.amd.com/rocm/core/whl-next/rocm-sdk-core/rocm_sdk_core-10.3.0rc1-py3-none-linux_x86_64.whl";
        sha256 = "63eaa5e8132df517593697e0dc88a5a68771b3e4c887ea3a99c4616715c02a3e";
      }
    } '_rocm_sdk_core/*'
    mv _rocm_sdk_core $out
    test -e $out/lib/libamdhip64.so.7
  '';
  server = pkgs.python3Packages.buildPythonPackage rec {
    pname = "llm-http-server";
    version = "1.3.0";
    format = "wheel";
    src = pkgs.fetchPypi {
      pname = "llm_http_server";
      inherit version format;
      python = "py3";
      dist = "py3";
      sha256 = "1e4a969190290190693c8585093f256881b9e51a25935b0464e9953ebee4aed4";
    };
  };
  python = pkgs.python3.withPackages (p: [
    server
    p.numpy
    p.huggingface-hub
    p.pillow
    p.pypdf
    p.pypdfium2
    p.tokenizers
    p.regex
    p.jinja2
    p.gguf
  ]);
in
# Usage: napkin-env SCRIPT. NAPKIN keeps its state beside its source, so the caller runs a writable copy of `src`.
pkgs.buildFHSEnv {
  name = "napkin-env";
  targetPkgs = p: [
    python
    p.stdenv.cc.cc.lib
    p.zlib
    p.iproute2
  ];
  extraBwrapArgs = [ "--ro-bind ${rocm} /opt/rocm" ];
  profile = "export ROCM_PATH=/opt/rocm";
  runScript = "bash";
  passthru = { inherit src engines rocm; };
  meta.license = lib.licenses.asl20;
}
