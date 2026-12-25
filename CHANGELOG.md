# Changelog

## 0.2.1: safer first start, Fedora packages

- **Safety: the EC keyboard is only used when it's really there.** uwctl used
  to treat brightness bits in the EC's keyboard register as proof of an
  EC-controlled keyboard. On laptops whose keyboard runs on a USB controller
  (for example the MEDION ERAZER Beast X10 / GM7Mx, #6) those bits are set
  too, so the service could write a colour to registers the keyboard doesn't
  use. Now the EC keyboard is picked automatically only when the EC reports
  an RGB keyboard (the same test as the kernel's `uniwill-laptop` driver)
  and no ITE USB keyboard controller is plugged in. Single-colour EC
  keyboards can be turned on with `uwctl kbd backend ec`; `uwctl doctor`
  says so when it applies.
- **Safety: uwctl changes nothing until you ask it to.** The service used to
  apply the default settings (cyan keyboard, fans on Auto) when it first
  started. Now it only applies settings you have chosen, section by section:
  set a keyboard colour and only the keyboard is restored at boot; the fans,
  profile and the rest stay under the firmware's control until you change
  them. Settings saved by 0.2.0 keep working: whatever differs from the
  defaults counts as chosen.
- **Fedora support.** Every release now has `uwctl-<ver>-1.noarch.rpm` and
  `acpi_call-dkms-<ver>.noarch.rpm`. Fedora doesn't package `acpi_call`, so the
  second RPM builds it with DKMS for each kernel. CI builds both on Fedora,
  installs them on a clean container and builds the module against Fedora's
  kernel. New `make rpm` target and `packaging/fedora/build-rpm.sh`.
- `install.sh` supports Fedora and Fedora-based distributions: it installs the
  dependencies with dnf and builds `acpi_call` with DKMS from a pinned,
  checksummed upstream commit. It refuses atomic editions (Silverblue,
  Kinoite, Bazzite), which can't build kernel modules.
- `install.sh` explains how to enrol the DKMS signing key when Secure Boot
  blocks `acpi_call`.

## 0.2.0: first public release

- **Software fan curves** for ECs without built-in fan tables (for example
  the 2020 Tongfang GK5): the service sets the fan speed every 2 s through the
  direct duty registers. Speeds rise fast and fall gently, both fans can run
  together, and the fans return to Auto whenever the service stops or crashes
  (`ExecStopPost=uwctld --release-fans`).
- **No re-login needed:** the logged-in local user gets access to the service
  automatically through a POSIX ACL on the socket, based on logind sessions.
- GUI fan page explains which kind of curve is running and adds a
  "Run both fans together" switch.
- `uwctl fan custom --separate`; `uwctl status` shows hardware or software curve.
- **Release packages:** GitHub Actions builds the `.deb` and an Arch package
  (`.pkg.tar.zst`). It installs each one on a clean Debian / Arch container to
  smoke-test it, and attaches both plus the source tarball to every tagged
  release. New `make arch` target and `packaging/arch/build-pkg.sh`.
- Fixed: the scripts (`install.sh`, `uninstall.sh`, the package builders) had
  lost their executable bit.

## 0.1.1

- **WMI support** for firmware without the `INOU0000` device: EC access
  through the vendor's `GetSetULong` WMI method, via acpi_call.
- `uwctl doctor` reports the WMI route and lists USB devices (no `lsusb` needed).
- `install.sh` restarts the service when upgrading.

## 0.1.0

- `uwctld` service, `uwctl` CLI and GTK 4 / libadwaita app.
- Keyboard backends: EC single-zone, ITE 829x per-key (hidraw) and kernel LED
  class, with hardware and software effects.
- Fan modes Auto / Max / custom hardware curve (EC fan tables), failsafe.
- Office / Gaming / Turbo profiles, lightbar, battery charge limit, Fn/Win lock.
- Debian package, Arch PKGBUILD, `install.sh`.
