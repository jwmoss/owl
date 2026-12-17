# Owl

Read README.md. The NixOS module in nix/module.nix owns the user, GPU settings and systemd units.
Keep engine commands in nix/engines.nix and model pins in nix/catalog.nix. Maya uses nix/runtime.nix.

- Pin sources and verify checksums. Check the model license before running it.
- Keep only one model active. Switch with systemctl. Never delete model files.
- Keep credentials, host addresses and local settings out of the repository and Nix store.
- Run nix flake check. Test inference on a Strix Halo when available. Record which tests ran.
- Keep historical benchmark data intact. Use bench/shared.py for new API tests.
- Use conventional commits. CI publishes patch releases after runtime changes on main.
