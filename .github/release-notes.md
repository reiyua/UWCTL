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

**Fedora** (download both RPMs)

```sh
sudo dnf install ./uwctl-*.noarch.rpm ./acpi_call-dkms-*.noarch.rpm
sudo systemctl enable --now uwctld
```

`acpi_call-dkms` builds the kernel module uwctl needs, so have `kernel-devel`
for your running kernel (update and reboot first). With Secure Boot on, enrol
the DKMS key once: `sudo mokutil --import /var/lib/dkms/mok.pub`, then reboot.

**Anything else, or from source:** extract `uwctl-*.tar.gz` and run `./install.sh`.

Then run `uwctl doctor` and open **Uniwill Control Center** from your app menu.
On a model not listed in the README? Please
[send a hardware report](https://github.com/reiyua/UWCTL/issues/new/choose),
whether it works or not.
