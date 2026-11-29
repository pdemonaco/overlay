# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

RPM_COMPRESS_TYPE="xz"

inherit rpm xdg

MY_PN="${PN%-bin}"
# Release of upstream's Fedora package.
MY_RPM_REL="1.fc44"

DESCRIPTION="Truly independent web browser (upstream binary package)"
HOMEPAGE="https://ladybird.org https://github.com/LadybirdBrowser/ladybird"
SRC_URI="https://rpm.ladybird.org/packages/${MY_PN}-${PV}-${MY_RPM_REL}.x86_64.rpm"
S="${WORKDIR}"

# Ladybird is BSD-2; the package also bundles FFmpeg, ICU, D-Bus, libidn2,
# libunistring and libdwarf.
LICENSE="BSD-2 AFL-2.1 GPL-2+ GPL-3+ LGPL-2.1+ LGPL-3+ Unicode-3.0"
SLOT="0"
KEYWORDS="-* ~amd64"
RESTRICT="mirror strip"

RDEPEND="
	!www-client/ladybird
	>=dev-qt/qtbase-6.11:6[dbus,gui,opengl,widgets]
	>=dev-qt/qtpositioning-6.11:6
	dev-qt/qtwayland:6
	dev-libs/glib:2
	dev-libs/wayland
	media-fonts/liberation-fonts
	media-libs/libglvnd[X]
	media-libs/libpulse
	media-libs/vulkan-loader
	>=sys-libs/glibc-2.43
	x11-libs/libdrm
	x11-libs/libxcb
	x11-libs/xcb-util-wm
"
BDEPEND="dev-lang/perl"

QA_PREBUILT="opt/${MY_PN}/*"

src_prepare() {
	default

	# The bundled ICU 78 exports versioned names (ucnv_*_78, icu_78::), while
	# ::gentoo's ICU 78 is built without renaming, and system Qt links that
	# one under the same sonames. One process can load only one of them, so
	# give the bundled copy its own sonames. The names keep their length, as
	# patchelf --set-soname corrupts these libraries.
	local dir="opt/${MY_PN}" l f
	for l in icudata icuuc icui18n; do
		rm "${dir}/lib64/lib${l}.so.78" || die
		mv "${dir}/lib64/lib${l}.so.78.3" "${dir}/lib64/lib${l}.so.lb" || die
	done
	while IFS= read -r -d '' f; do
		perl -0777 -pi -e 's/libicu(uc|i18n|data)\.so\.78\0/libicu$1.so.lb\0/g' "${f}" || die
	done < <(grep -rlaZE 'libicu(uc|i18n|data)\.so\.78' "${dir}")

	if grep -rlaE 'libicu(uc|i18n|data)\.so\.78' "${dir}"; then
		die "bundled ICU sonames left unchanged in the files above"
	fi
	grep -qa 'libicuuc.so.lb' "${dir}/bin/Ladybird" || die "renaming the bundled ICU failed"
}

src_install() {
	insinto /opt
	doins -r "opt/${MY_PN}"
	fperms -R 0755 "/opt/${MY_PN}/bin" "/opt/${MY_PN}/libexec"

	insinto /usr/share
	doins -r usr/share/{applications,dbus-1,icons,metainfo}

	dosym "../../opt/${MY_PN}/bin/Ladybird" /usr/bin/ladybird
}
