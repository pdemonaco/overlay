# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

PYTHON_COMPAT=( python3_{11..15} )
RUST_MIN_VER="1.98.0"

inherit cmake multiprocessing python-any-r1 rust toolchain-funcs xdg

DESCRIPTION="Truly independent web browser"
HOMEPAGE="https://ladybird.org https://github.com/LadybirdBrowser/ladybird"
SRC_URI="https://download.ladybird.org/linux/${PV}/${P}-source.tar.xz"

# Ladybird itself is BSD-2; the rest covers the libraries vcpkg bundles
# (Skia, ANGLE, FFmpeg, ICU, curl, OpenSSL, pdf.js, ...) and Rust crates.
LICENSE="BSD-2 Apache-2.0 BSD FTL LGPL-2.1+ MIT Unicode-3.0 ZLIB curl libpng2 public-domain"
SLOT="0"
KEYWORDS="~amd64"

# Upstream's build fetches vcpkg, its ports and the Rust crates at build time.
RESTRICT="mirror network-sandbox test"

RDEPEND="
	dev-qt/qtbase:6[dbus,gui,network,opengl,widgets]
	dev-qt/qtpositioning:6
	dev-qt/qtwayland:6
	dev-libs/wayland
	media-fonts/liberation-fonts
	media-libs/libglvnd
	media-libs/libpulse
	sys-libs/ncurses:=
	x11-libs/libdrm
	x11-libs/xcb-util-wm
"
DEPEND="${RDEPEND}"
BDEPEND="
	${PYTHON_DEPS}
	>=dev-build/cmake-3.30
	app-arch/tar
	app-arch/unzip
	app-arch/zip
	dev-build/autoconf
	dev-build/autoconf-archive
	dev-build/automake
	dev-build/libtool
	dev-build/ninja
	dev-lang/nasm
	dev-lang/perl
	dev-util/glslang
	dev-vcs/git
	net-misc/curl
	virtual/pkgconfig
"

pkg_pretend() {
	if [[ ${MERGE_TYPE} != binary ]]; then
		if tc-is-gcc && [[ $(gcc-major-version) -lt 14 ]]; then
			die "${PN} requires GCC 14 or newer"
		fi
		if tc-is-clang && [[ $(clang-major-version) -lt 19 ]]; then
			die "${PN} requires Clang 19 or newer"
		fi
	fi
}

pkg_setup() {
	python-any-r1_pkg_setup
	rust_pkg_setup
}

src_configure() {
	# ladybird.py stages the vcpkg dependencies into Build/release/vcpkg_installed,
	# which the vcpkg toolchain file looks up relative to the build dir.
	BUILD_DIR="${S}/Build/release"

	export CARGO_HOME="${T}/cargo"
	export LADYBIRD_SOURCE_DIR="${S}"
	export VCPKG_DISABLE_METRICS=1
	export VCPKG_DOWNLOADS="${T}/vcpkg-downloads"

	"${EPYTHON}" Meta/ladybird.py deps \
		--preset Release \
		--cc "$(tc-getCC)" \
		--cxx "$(tc-getCXX)" \
		--jobs "$(makeopts_jobs)" || die "building vcpkg dependencies failed"

	local mycmakeargs=(
		-DCMAKE_INSTALL_PREFIX="${EPREFIX}/opt/${PN}"
		-DLADYBIRD_VCPKG_TYPE=release
		-DVCPKG_MANIFEST_INSTALL=OFF
		-DVCPKG_TARGET_TRIPLET=x64-linux-dynamic
		-DVCPKG_HOST_TRIPLET=x64-linux-dynamic
		-DVCPKG_ROOT="${S}/Build/vcpkg-release"
		-DBUILD_TESTING=OFF
		-DENABLE_INSTALL_HEADERS=OFF
		-DENABLE_INSTALL_FREEDESKTOP_FILES=ON
		-DLADYBIRD_ENABLE_CCACHE=OFF
		-DLADYBIRD_ENABLE_UPDATE_CHECK=OFF
		-DLADYBIRD_VERSION="${PV}"
	)
	cmake_src_configure
}

src_install() {
	cmake_src_install

	# Freedesktop files belong in /usr/share, not under the /opt prefix.
	local d
	for d in applications icons metainfo dbus-1; do
		if [[ -d ${ED}/opt/${PN}/share/${d} ]]; then
			dodir /usr/share
			mv "${ED}/opt/${PN}/share/${d}" "${ED}/usr/share/" || die
		fi
	done

	# The .desktop file runs "Ladybird".
	dosym "../../opt/${PN}/bin/Ladybird" /usr/bin/Ladybird
	dosym "../../opt/${PN}/bin/Ladybird" /usr/bin/ladybird
}
