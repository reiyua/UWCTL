# acpi_call (https://github.com/nix-community/acpi_call) packaged for DKMS, so
# Fedora users get the module uwctl needs without a third-party repository.
# DKMS rebuilds it automatically for every new kernel.
%global commit      6ad1e676dbfb5dcb1ec1f973c10ef5c57ffb4069
%global shortcommit %(c=%{commit}; echo ${c:0:7})
%global module      acpi_call

Name:           acpi_call-dkms
Version:        1.2.2
Release:        1.git%{shortcommit}%{?dist}
Summary:        Kernel module to call ACPI methods through /proc/acpi/call (DKMS)

License:        GPL-3.0-or-later
URL:            https://github.com/nix-community/acpi_call
Source0:        %{url}/archive/%{commit}/acpi_call-%{commit}.tar.gz

BuildArch:      noarch
Requires:       dkms
Requires:       kernel-devel
Requires:       gcc
Requires:       make
Provides:       acpi_call-kmod = %{version}

%description
A Linux kernel module that enables calls to ACPI methods through
/proc/acpi/call. uwctl uses it to reach the embedded controller of Uniwill and
Tongfang laptops. Built and installed through DKMS for every kernel.

%prep
%autosetup -n acpi_call-%{commit}

%build
sed "s/@@VERSION@@/%{version}/" dkms.conf.in > dkms.conf

%install
mkdir -p %{buildroot}%{_usrsrc}/%{module}-%{version}
cp -p acpi_call.c Makefile VERSION dkms.conf %{buildroot}%{_usrsrc}/%{module}-%{version}/

# Same-version reinstalls and upgrades run the new post script before the old
# preun script, so a plain post/preun pair would unregister the module it just
# built. Removing in preun and (re)building in posttrans, which runs after
# the whole transaction, keeps installs, upgrades and reinstalls correct.
%preun
dkms remove -m %{module} -v %{version} --all >/dev/null 2>&1 || :

%posttrans
dkms add -m %{module} -v %{version} >/dev/null 2>&1 || :
if dkms install -m %{module} -v %{version} --force >/dev/null 2>&1; then
    modprobe %{module} 2>/dev/null || :
else
    echo "acpi_call-dkms: module not built for $(uname -r) yet." >&2
    echo "  Install the matching headers and retry:" >&2
    echo "  sudo dnf install kernel-devel-\$(uname -r) && sudo dkms autoinstall" >&2
fi

%files
%license LICENSE
%doc README.md
%{_usrsrc}/%{module}-%{version}/

%changelog
* Thu Dec 24 2026 reiyua <rei@reiyua.lol> - 1.2.2-1.git6ad1e67
- Packaged for uwctl releases (nix-community master, builds on Linux 7.x)
