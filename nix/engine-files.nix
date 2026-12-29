# Each engine in ./engines has its own file. To add an engine, add a file: its name becomes the engine name.
# A file is { spec, engine }. `spec` is plain data (port, models, default model). `engine` is a function that returns
# the systemd parts: path, environment, prepare, run and serviceConfig. Files that end in -package.nix are builds.
let
  names = builtins.filter (n: builtins.match ".*-package[.]nix" n == null && builtins.match ".*[.]nix" n != null) (
    builtins.attrNames (builtins.readDir ./engines)
  );
in
builtins.listToAttrs (
  map (n: {
    name = builtins.substring 0 (builtins.stringLength n - 4) n;
    value = import (./engines + "/${n}");
  }) names
)
