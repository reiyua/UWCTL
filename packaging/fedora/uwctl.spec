Name:           uwctl
Version:        0.2.1
Release:        1%{?dist}
Summary:        Keyboard lighting, fan curves and power modes for Uniwill/Tongfang laptops

License:        GPL-2.0-or-later
URL:            https://github.com/reiyua/UWCTL
Source0:        uwctl-%{version}.tar.gz

BuildArch:      noarch
BuildRequires:  make
BuildRequires:  python3-devel
BuildRequires:  python3-pytest
BuildRequires:  systemd-rpm-macros

Requires:       python3 >= 3.10
Requires:       python3-gobject
Requires:       gtk4
Requires:       libadwaita
Requires:       systemd
# EC access needs the acpi_call kernel module; packaged next to this RPM in
# every uwctl release.
Recommends:     acpi_call-dkms

%description
uwctl is a Linux replacement for the Windows "GamingCenterU" / Control Center
app of Uniwill and Tongfang gaming laptops (sold under many brand names). It
controls keyboard lighting, fan modes and custom fan curves, Office / Gaming /
Turbo performance profiles and the lightbar. It provides the uwctld system
service, the uwctl command line tool and the uwctl-gui GTK 4 application.

%prep
%autosetup -n uwctl-%{version}

%build
# Pure Python - nothing to build.

%install
%make_install PREFIX=%{_prefix}
%py_byte_compile %{python3} %{buildroot}%{_prefix}/lib/uwctl

%check
%{python3} -m pytest -q tests

%post
%systemd_post uwctld.service

%preun
%systemd_preun uwctld.service

%postun
%systemd_postun_with_restart uwctld.service

%files
%license LICENSE
%{_docdir}/uwctl/README.md
%{_bindir}/uwctl
%{_bindir}/uwctld
%{_bindir}/uwctl-gui
%{_prefix}/lib/uwctl/
%{_unitdir}/uwctld.service
%{_prefix}/lib/systemd/system-sleep/uwctl
%{_sysusersdir}/uwctl.conf
%{_modulesloaddir}/uwctl.conf
%{_datadir}/applications/io.github.uwctl.ControlCenter.desktop
%{_datadir}/icons/hicolor/scalable/apps/io.github.uwctl.ControlCenter.svg

%changelog
* Fri Dec 25 2026 reiyua <rei@reiyua.lol> - 0.2.1-1
- Only use the EC keyboard when the EC reports one and no USB keyboard
  controller is present
- Change nothing on the hardware until the user sets something
- First Fedora release

* Thu Dec 24 2026 reiyua <rei@reiyua.lol> - 0.2.0-1
- First Fedora package
