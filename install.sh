#!/usr/bin/env bash
# One-step installer for Debian/Ubuntu/Mint, Arch/Manjaro/EndeavourOS and Fedora.
#   ./install.sh            install dependencies + uwctl, start the service
#   ./install.sh --no-deps  skip the package manager step
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    exec sudo --preserve-env=PATH "$0" "$@"
fi
cd "$(dirname "$(readlink -f "$0")")"

NODEPS=0
[[ ${1:-} == --no-deps ]] && NODEPS=1
USER_NAME=${SUDO_USER:-}
KERNEL=$(uname -r)

say()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m==> warning:\033[0m %s\n' "$*" >&2; }

# shellcheck disable=SC1091
. /etc/os-release
FAMILY="$ID ${ID_LIKE:-}"

install_deps_debian() {
    say "Installing dependencies with apt"
    apt-get update -qq
    apt-get install -y python3 python3-gi gir1.2-gtk-4.0 gir1.2-adw-1 make dkms
    if ! apt-get install -y "linux-headers-${KERNEL}"; then
        warn "no linux-headers-${KERNEL} package; trying the generic headers meta-package"
        apt-get install -y linux-headers-amd64 2>/dev/null || apt-get install -y linux-headers-generic || \
            warn "install the kernel headers for ${KERNEL} yourself, then: sudo apt install acpi-call-dkms"
    fi
    apt-get install -y acpi-call-dkms || warn "acpi-call-dkms failed to build - EC features will be unavailable"
}

install_deps_arch() {
    say "Installing dependencies with pacman"
    local pkgs=(python python-gobject gtk4 libadwaita make)
    local kpkg=""
    for k in linux-zen linux-hardened linux-lts linux-rt linux; do
        if pacman -Qq "$k" &>/dev/null && [[ -d /usr/lib/modules/${KERNEL} ]] && \
           grep -qx "$k" < <(pacman -Qqo "/usr/lib/modules/${KERNEL}" 2>/dev/null); then
            kpkg=$k; break
        fi
    done
    case "$kpkg" in
        linux)     pkgs+=(acpi_call) ;;
        linux-lts) pkgs+=(acpi_call-lts) ;;
        "")        warn "couldn't tell which kernel package owns ${KERNEL}; using acpi_call-dkms"
                   pkgs+=(dkms acpi_call-dkms) ;;
        *)         pkgs+=(dkms acpi_call-dkms "${kpkg}-headers") ;;
    esac
    pacman -S --needed --noconfirm "${pkgs[@]}"
}

# Fedora doesn't package acpi_call, so build it with DKMS from a pinned
# upstream commit - the same source as the acpi_call-dkms RPM in each release.
ACPI_CALL_VERSION=1.2.2
ACPI_CALL_URL=https://raw.githubusercontent.com/nix-community/acpi_call/6ad1e676dbfb5dcb1ec1f973c10ef5c57ffb4069
ACPI_CALL_FILES=(
    "0431f9d127f727898b31b71b6372641c9c80a994b1588cef0de60a4d6d4c1794 acpi_call.c"
    "847f7cab621e118f65c0c71975a8849454d8fc318def2d6e5790538c69d1b88c Makefile"
    "3972dc9744f6499f0f9b2dbf76696f2ae7ad8af9b23dde66d6af86c9dfb36986 LICENSE"
)

install_acpi_call_dkms() {
    if modinfo -k "$KERNEL" acpi_call &>/dev/null; then
        say "acpi_call is already built for ${KERNEL}"
        return
    fi
    if rpm -q acpi_call-dkms &>/dev/null; then     # the RPM from a uwctl release
        dkms install -m acpi_call -v "$(rpm -q --qf '%{VERSION}' acpi_call-dkms)" -k "$KERNEL" || \
            warn "acpi_call failed to build for ${KERNEL} - EC features will be unavailable"
        return
    fi
    say "Building acpi_call ${ACPI_CALL_VERSION} with DKMS"
    local src=/usr/src/acpi_call-${ACPI_CALL_VERSION} tmp entry sum file
    tmp=$(mktemp -d)
    for entry in "${ACPI_CALL_FILES[@]}"; do
        read -r sum file <<<"$entry"
        if ! curl -fsSL --retry 3 -o "$tmp/$file" "$ACPI_CALL_URL/$file" ||
           ! echo "$sum  $tmp/$file" | sha256sum -c --quiet; then
            warn "couldn't download acpi_call ($file) - EC features will be unavailable"
            rm -rf "$tmp"
            return
        fi
    done
    dkms remove -m acpi_call -v "$ACPI_CALL_VERSION" --all &>/dev/null || true
    rm -rf "$src"
    install -d "$src"
    install -m644 "$tmp"/* "$src"/
    rm -rf "$tmp"
    echo "$ACPI_CALL_VERSION" > "$src/VERSION"
    cat > "$src/dkms.conf" <<EOF
PACKAGE_NAME="acpi_call"
PACKAGE_VERSION="${ACPI_CALL_VERSION}"
MAKE="KDIR=/lib/modules/\${kernelver}/build make"
BUILT_MODULE_NAME[0]="acpi_call"
DEST_MODULE_LOCATION[0]="/extra"
AUTOINSTALL="yes"
EOF
    dkms install -m acpi_call -v "$ACPI_CALL_VERSION" -k "$KERNEL" || \
        warn "acpi_call failed to build - EC features will be unavailable (see above)"
}

install_deps_fedora() {
    if [[ -e /run/ostree-booted ]]; then
        warn "this is an atomic Fedora (Silverblue, Kinoite, Bazzite...). acpi_call is a kernel"
        warn "module that has to be built on the machine, which atomic systems don't allow,"
        warn "so they aren't supported yet."
        exit 1
    fi
    say "Installing dependencies with dnf"
    dnf install -y python3 python3-gobject gtk4 libadwaita make curl dkms gcc
    if ! dnf install -y "kernel-devel-${KERNEL}"; then
        warn "no kernel-devel-${KERNEL} package - usually the kernel was updated but the laptop"
        warn "hasn't been restarted. Run 'sudo dnf upgrade --refresh', reboot, then ./install.sh again."
        return
    fi
    install_acpi_call_dkms
}

is_fedora() { [[ $(rpm -E '%{?fedora}' 2>/dev/null) =~ ^[0-9]+$ ]]; }

if [[ $NODEPS -eq 0 ]]; then
    case "$FAMILY" in
        *arch*)            install_deps_arch ;;
        *debian*|*ubuntu*) install_deps_debian ;;
        *) if is_fedora; then
               install_deps_fedora
           else
               warn "unsupported distribution '$ID' - install python3, PyGObject, GTK 4, libadwaita and acpi_call yourself"
           fi ;;
    esac
fi

say "Installing uwctl"
command -v make >/dev/null || { warn "'make' is missing"; exit 1; }
make --no-print-directory install PREFIX=/usr >/dev/null

if command -v systemd-sysusers >/dev/null; then
    systemd-sysusers uwctl.conf
else
    getent group uwctl >/dev/null || groupadd --system uwctl
fi
if [[ -n "$USER_NAME" && "$USER_NAME" != root ]]; then
    usermod -aG uwctl "$USER_NAME"
    say "Added $USER_NAME to the 'uwctl' group (only needed for use over SSH)"
fi

if ! modprobe acpi_call 2>/dev/null; then
    if [[ $(mokutil --sb-state 2>/dev/null) == *enabled* && -f /var/lib/dkms/mok.pub ]]; then
        warn "acpi_call is built but Secure Boot blocks it until you trust the DKMS signing key:"
        warn "  sudo mokutil --import /var/lib/dkms/mok.pub    (choose a one-time password)"
        warn "  reboot, pick 'Enroll MOK' on the blue screen, and enter that password"
    else
        warn "acpi_call module not loaded - fan/EC features unavailable until it is"
    fi
fi

if systemctl is-active --quiet tccd.service 2>/dev/null; then
    warn "TUXEDO Control Center (tccd) is running. uwctld will stop it - don't run both."
fi

systemctl daemon-reload
systemctl enable uwctld.service
systemctl restart uwctld.service
sleep 1
say "Done. Hardware report:"
echo
/usr/bin/uwctl doctor || true
echo
say "Open 'Uniwill Control Center' from your app menu, or use 'uwctl --help'."
