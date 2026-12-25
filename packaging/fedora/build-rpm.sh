#!/bin/bash
# Build the Fedora RPMs into dist/:
#   uwctl-<ver>-1.noarch.rpm
#   acpi_call-dkms-<ver>-1.git<commit>.noarch.rpm
#
# Run on Fedora with rpm-build, rpmdevtools, python3-devel, python3-pytest and
# systemd-rpm-macros installed. The acpi_call source is downloaded from GitHub
# unless it is already in the build tree's SOURCES.
#
# Both packages are noarch with no version-specific dependencies, so they are
# built without a ".fcNN" dist tag and work on any current Fedora. Set
# RPM_DIST=.fc45 (for example) to add one.
set -euo pipefail
cd "$(dirname "$0")/../.."

VERSION=$(sed -n 's/^__version__ = "\(.*\)"/\1/p' src/uwctl/__init__.py)
SPECVER=$(sed -n 's/^Version: *//p' packaging/fedora/uwctl.spec)
if [[ "$VERSION" != "$SPECVER" ]]; then
    echo "uwctl.spec Version ($SPECVER) does not match __version__ ($VERSION)" >&2
    exit 1
fi

TOP=${RPM_TOPDIR:-$(mktemp -d)}
mkdir -p "$TOP"/{BUILD,RPMS,SOURCES,SPECS,SRPMS} dist

tar --transform "s,^\.,uwctl-${VERSION}," \
    --exclude=./dist --exclude=./build --exclude=./.git \
    --exclude='__pycache__' --exclude=.pytest_cache \
    -czf "$TOP/SOURCES/uwctl-${VERSION}.tar.gz" .
cp packaging/fedora/*.spec "$TOP/SPECS/"

spectool -g -C "$TOP/SOURCES" "$TOP/SPECS/acpi_call-dkms.spec"

NIL='%{nil}'
for spec in uwctl acpi_call-dkms; do
    rpmbuild --define "_topdir $TOP" --define "dist ${RPM_DIST:-$NIL}" \
        -ba "$TOP/SPECS/$spec.spec"
done

cp "$TOP"/RPMS/noarch/*.rpm dist/
ls -l dist/*.rpm
