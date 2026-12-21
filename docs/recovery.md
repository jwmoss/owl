# Rebuild a dedicated Owl host

Use this configuration on a 128 GB Strix Halo with UEFI, Ethernet and a dedicated SSD.
Set UMA to the minimum. Disable Secure Boot for this unsigned image.
Back up the model directory and private data separately. Use a spare disk for the first restore.

## Build from a clean checkout

Use x86_64 Linux with Nix flakes and KVM. Select a release that includes the host configuration.
Keep the exact Git revision with the image. The lockfile selects Nixpkgs, Maya and gufo.

```sh
git clone https://github.com/jwmoss/owl
cd owl
git checkout --detach v1.0.1
git rev-parse HEAD > ../owl-revision.txt
nix flake check --no-update-lock-file
nix build .#image --no-update-lock-file --print-build-logs \
  --option extra-substituters https://gufo.cachix.org \
  --option extra-trusted-public-keys 'gufo.cachix.org-1:rfZe3n4lHINgyoACKzs5EthIZmBNvEyCCtufUpth0PE='
cp --sparse=always result/*.img ../owl.img
(cd .. && sha256sum owl.img > owl.img.sha256)
```

The last two Nix options trust [gufo's signed binary cache](https://github.com/gufo-org/gufo/blob/v0.44.0/docs/install.md).
Omit them to build missing packages locally. The dedicated host uses this cache for future rebuilds.
The standalone module leaves your host's cache settings alone.

## Restore

1. Check the saved file with `sha256sum -c owl.img.sha256` in its directory.
2. Use a disk image writer such as GNOME Disks to restore `owl.img` to the target SSD.
   **This erases the target disk.** Verify its serial number and disconnect the backup disk first.
3. Before boot, mount the new ext4 root partition (label `nixos`) at `/mnt` from a Linux system.
   Check the device with `findmnt /mnt`. The image has no default password or authorized key.
   Install your SSH **public** key. Keep the private key on your computer.

   ```sh
   sudo install -d -m 0700 /mnt/root/.ssh
   sudo install -m 0600 ~/.ssh/id_ed25519.pub /mnt/root/.ssh/authorized_keys
   sudo umount /mnt
   ```

4. Boot the SSD in UEFI mode. The root partition grows automatically. Find the address
   in your DHCP leases. Connect with `ssh root@<address>`. Only public key login is enabled.
5. Check `systemctl status halogen` and `journalctl -fu halogen`. The first start downloads
   the stock model. To restore weights instead, stop Halogen, restore as the `owl` account
   using the [model backup procedure](../README.md#migrate-from-ubuntu), then start Halogen.
   Keep the firewall closed and use an SSH tunnel for remote API access.

The image includes the OS and engine configuration. Models, the Halogen container and Maya's
first-run build require network access or a separate cache. Keep a verified image for offline OS recovery.

## Update or roll back

Use a tested release or the saved commit from `owl-revision.txt` in place of `REV`.
Run these commands on the dedicated host. Use your own host flake if you imported only the module.

```sh
nixos-rebuild boot --flake github:jwmoss/owl/REV#owl
```

Reboot when ready. The previous generation remains in the boot menu. To undo a switch from the
running host, use `nixos-rebuild switch --rollback`. NixOS rollback does not restore mutable model data.
