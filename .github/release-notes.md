## Install

**Arch Linux, Manjaro, EndeavourOS, CachyOS…**

```sh
yay -S uwctl                      # from the AUR - or: sudo pacman -U ./uwctl-*-any.pkg.tar.zst
sudo pacman -S acpi_call          # stock kernel; use acpi_call-lts or acpi_call-dkms for others
sudo systemctl enable --now uwctld
```

**Debian, Ubuntu, Mint, Pop!_OS…**

```sh
sudo apt install ./uwctl_*_all.deb
```

**Anything else, or from source:** extract `uwctl-*.tar.gz` and run `./install.sh`.

Then run `uwctl doctor` and open **Uniwill Control Center** from your app menu.
On a model not listed in the README? Please
[send a hardware report](https://github.com/reiyua/UWCTL/issues/new/choose),
whether it works or not.
