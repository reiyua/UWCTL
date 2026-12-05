# AUR package

These files are what lives in the AUR repository
(`ssh://aur@aur.archlinux.org/uwctl.git`). Unlike `packaging/arch/`, this
PKGBUILD downloads the source tarball attached to the GitHub release.

## Updating after a new release

```sh
cd path/to/aur-uwctl                    # your clone of the AUR repo
cp ~/UWCTL/packaging/aur/{PKGBUILD,uwctl.install} .
# edit pkgver (and reset pkgrel=1), then:
updpkgsums                              # from pacman-contrib: refreshes sha256sums
makepkg --printsrcinfo > .SRCINFO
makepkg -fc                             # optional: test build
git add PKGBUILD .SRCINFO uwctl.install
git commit -m "Update to <version>"
git push origin HEAD:master
```

Copy the updated files back into this folder so the repository stays in sync.
