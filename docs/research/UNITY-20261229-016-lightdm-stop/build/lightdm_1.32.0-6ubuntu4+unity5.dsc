Format: 3.0 (quilt)
Source: lightdm
Binary: lightdm, lightdm-vala, liblightdm-gobject-1-0, liblightdm-qt5-3-0, liblightdm-gobject-dev, liblightdm-qt5-3-dev, gir1.2-lightdm-1
Architecture: any
Version: 1.32.0-6ubuntu4+unity5
Maintainer: Ubuntu Developers <ubuntu-devel-discuss@lists.ubuntu.com>
Uploaders: Yves-Alexis Perez <corsac@debian.org>
Homepage: https://discourse.ubuntu.com/c/light-dm/107
Standards-Version: 4.6.1
Vcs-Browser: https://salsa.debian.org/xfce-extras-team/lightdm
Vcs-Git: https://salsa.debian.org/xfce-extras-team/lightdm.git
Build-Depends: debhelper-compat (= 13), gobject-introspection, gtk-doc-tools, intltool, itstool, libaudit-dev [linux-any], libgcrypt20-dev, libgirepository1.0-dev, libglib2.0-dev, libgtk-3-dev, libpam-dev, libxcb1-dev, libxdmcp-dev, libxklavier-dev, pkgconf, qtbase5-dev, valac, yelp-tools
Package-List:
 gir1.2-lightdm-1 deb introspection optional arch=any
 liblightdm-gobject-1-0 deb libs optional arch=any
 liblightdm-gobject-dev deb libdevel optional arch=any
 liblightdm-qt5-3-0 deb libs optional arch=any
 liblightdm-qt5-3-dev deb libdevel optional arch=any
 lightdm deb x11 optional arch=any
 lightdm-vala deb x11 optional arch=any
Checksums-Sha1:
 784fc32967e2f6ce98ade49f6998610d4f856e1a 518168 lightdm_1.32.0.orig.tar.xz
 37643fe571678a6770ab7fb89590ea5a033c6c3a 47764 lightdm_1.32.0-6ubuntu4+unity5.debian.tar.xz
Checksums-Sha256:
 12f5ab432748f0387c7cf8b94430495a558a035a4f8465e5181af6faff133e4b 518168 lightdm_1.32.0.orig.tar.xz
 826b8f0f7d0d67fb6d5b2103683492527f24581801a0d85d73cda97e9f5025a3 47764 lightdm_1.32.0-6ubuntu4+unity5.debian.tar.xz
Files:
 e62a5da6c35f612e4d9575eda5c8d467 518168 lightdm_1.32.0.orig.tar.xz
 63cd1aed6ab4f1ab2956e2a0fe050f90 47764 lightdm_1.32.0-6ubuntu4+unity5.debian.tar.xz
Original-Maintainer: Debian Xfce Maintainers <debian-xfce@lists.debian.org>
