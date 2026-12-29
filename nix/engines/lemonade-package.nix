# AMD's Lemonade server. It is a router: it starts the llama-server programs that Owl gives to it.
{ pkgs }:
let
  inherit (pkgs) lib;
  version = "2026.52.0";
in
pkgs.stdenv.mkDerivation {
  pname = "lemonade";
  inherit version;
  src = pkgs.fetchFromGitHub {
    owner = "lemonade-sdk";
    repo = "lemonade";
    rev = "de8703659375807591ec8e4ec0cee7c421f988a9"; # v2026.52.0
    hash = "sha256-WEY0wARrZGIR6adCEDTuyZuoxB2ouv/LjKCWAECGexs=";
  };
  nativeBuildInputs = with pkgs; [
    cmake
    ninja
    pkg-config
    python3
  ];
  buildInputs = with pkgs; [
    brotli
    cli11
    curl
    httplib
    libcap
    libdrm
    libwebsockets
    nlohmann_json
    openssl
    systemd
    zstd
  ];
  # The version script reads this file when there is no Git repository.
  postPatch = ''
    echo ${version} > .version
  '';
  cmakeFlags = [
    "-DBUILD_TESTING=OFF"
    "-DBUILD_WEB_APP=OFF" # The web page needs packages from npm. Owl serves only the API.
  ];
  # Upstream's install step also writes to /etc and /usr. The server finds its resources next to its program.
  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin $out/lib/lemonade
    cp -r lemond lemonade resources $out/lib/lemonade/
    ln -s $out/lib/lemonade/{lemond,lemonade} $out/bin/
    runHook postInstall
  '';
  doInstallCheck = true;
  installCheckPhase = ''
    $out/bin/lemond --version
    $out/bin/lemond --help > /dev/null
    $out/bin/lemonade --help > /dev/null
  '';
  meta = {
    license = lib.licenses.asl20;
    mainProgram = "lemond";
  };
}
