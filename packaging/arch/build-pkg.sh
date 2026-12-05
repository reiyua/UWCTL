#!/bin/bash
# Build the Arch Linux package (dist/uwctl-<ver>-<rel>-any.pkg.tar.zst).
#
# Run on Arch (or in an archlinux container).  Extra arguments go to makepkg,
# e.g.  packaging/arch/build-pkg.sh -s   to let makepkg install dependencies.
# makepkg refuses to run as root, so as root (CI containers) the build runs as
# a temporary 'builder' user.
set -euo pipefail
cd "$(dirname "$0")/../.."

VERSION=$(sed -n 's/^__version__ = "\(.*\)"/\1/p' src/uwctl/__init__.py)
PKGVER=$(sed -n 's/^pkgver=//p' packaging/arch/PKGBUILD)
if [[ "$VERSION" != "$PKGVER" ]]; then
    echo "PKGBUILD pkgver ($PKGVER) does not match __version__ ($VERSION)" >&2
    exit 1
fi

BUILD=$(mktemp -d)
trap 'rm -rf "$BUILD"' EXIT
mkdir -p dist

# Source tarball with the name and top-level folder the PKGBUILD expects.
tar --transform "s,^\.,uwctl-${VERSION}," \
    --exclude=./dist --exclude=./build --exclude=./.git \
    --exclude='__pycache__' --exclude=.pytest_cache \
    -czf "$BUILD/uwctl-${VERSION}.tar.gz" .
cp packaging/arch/PKGBUILD packaging/arch/uwctl.install "$BUILD/"

if [[ $(id -u) -eq 0 ]]; then
    id builder &>/dev/null || useradd --create-home builder
    chown -R builder: "$BUILD"
    (cd "$BUILD" && runuser -u builder -- makepkg --cleanbuild --noconfirm "$@")
else
    (cd "$BUILD" && makepkg --cleanbuild --noconfirm "$@")
fi

cp "$BUILD"/*.pkg.tar.zst dist/
ls -l dist/*.pkg.tar.zst
