# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

PYTHON_COMPAT=( python3_{11..15} )
RUST_MIN_VER="1.98.0"

inherit cmake multiprocessing python-any-r1 rust toolchain-funcs xdg

DESCRIPTION="Truly independent web browser"
HOMEPAGE="https://ladybird.org https://github.com/LadybirdBrowser/ladybird"
# vcpkg "builtin-baseline" from vcpkg.json, and the vcpkg-tool release that
# its scripts/vcpkg-tool-metadata.txt names.
VCPKG_COMMIT="8f363bdc11359ede4bc51e5eb32a2617538049c8"
VCPKG_TOOL_TAG="2026-10-29"
# Overrides in vcpkg.json pinned below the baseline, as
# <port>:<git-tree from versions/>:<vcpkg commit that has that tree>.
VCPKG_OLD_PORTS=(
	freetype:8a2c633dcc14eaabdb31cf4637242f4e3c2f3fa2:fd4c30b55e0991ce2f71e4bde02b30a986e2c0e8
	harfbuzz:3d1a67e6f25f5a73ebcb436e7b78710a29d40072:186d3a85ba0251f2690ede1c5512a40c082b0896
	libpng:49b90a0bb7a74b5d9ff7cf3c494492855c65c375:5ee006c0f6b08462a0b1fe6005939b4ec57100a5
	md4c:8688206cd03a6c3a66a626208187cb605f770359:42f37e46d37baf7b218966434b91116bddf73461
	openssl:e4315229b7682bd886132fa1b1d68217db887098:a49354a70d4f05a673bc9cd864b9b86f68dd92d3
	vcpkg-tool-meson:86a0d388e3e72719eadc392e359ee80f2f8d8a16:76d4fc36abac31c9e9b1c548a4415823b2ea4b3c
)

SRC_URI="
	https://download.ladybird.org/linux/${PV}/${P}-source.tar.xz
	https://github.com/microsoft/vcpkg/archive/${VCPKG_COMMIT}.tar.gz
		-> vcpkg-${VCPKG_COMMIT}.tar.gz
	https://github.com/microsoft/vcpkg-tool/releases/download/${VCPKG_TOOL_TAG}/vcpkg-glibc
		-> vcpkg-tool-${VCPKG_TOOL_TAG}-glibc
"
for _p in "${VCPKG_OLD_PORTS[@]}"; do
	SRC_URI+=" https://github.com/microsoft/vcpkg/archive/${_p##*:}.tar.gz -> vcpkg-${_p##*:}.tar.gz"
done
unset _p

# Ladybird itself is BSD-2; the rest covers the libraries vcpkg bundles
# (Skia, ANGLE, FFmpeg, ICU, curl, OpenSSL, pdf.js, ...) and Rust crates.
LICENSE="BSD-2 Apache-2.0 BSD FTL LGPL-2.1+ MIT Unicode-3.0 ZLIB curl libpng2 public-domain"
SLOT="0"
KEYWORDS="~amd64"

# vcpkg still downloads its ports' sources and tools, and cargo its crates.
RESTRICT="mirror network-sandbox test"

# Qt is built by vcpkg (LADYBIRD_BUILD_QT) so that it shares ICU, harfbuzz,
# OpenSSL etc. with Ladybird; system Qt would pull in the system copies
# under the same sonames. vcpkg's Qt links these system libraries.
RDEPEND="
	!www-client/ladybird-bin
	dev-libs/wayland
	media-fonts/liberation-fonts
	media-libs/libglvnd[X]
	media-libs/libpulse
	media-libs/vulkan-loader
	sys-libs/ncurses:=
	x11-libs/libdrm
	x11-libs/libX11
	x11-libs/libXi
	x11-libs/libXrender
	x11-libs/libxcb:=
	x11-libs/libxkbcommon[X,wayland]
	x11-libs/xcb-util-cursor
	x11-libs/xcb-util-image
	x11-libs/xcb-util-keysyms
	x11-libs/xcb-util-renderutil
	x11-libs/xcb-util-wm
"
DEPEND="
	${RDEPEND}
	dev-libs/wayland-protocols
"
BDEPEND="
	${PYTHON_DEPS}
	dev-util/wayland-scanner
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

src_unpack() {
	unpack "${P}-source.tar.xz" "vcpkg-${VCPKG_COMMIT}.tar.gz"

	# ladybird.py expects the vcpkg root for the Release preset here.
	mkdir -p "${S}/Build" || die
	mv "${WORKDIR}/vcpkg-${VCPKG_COMMIT}" "${S}/Build/vcpkg-release" || die
	cp "${DISTDIR}/vcpkg-tool-${VCPKG_TOOL_TAG}-glibc" "${S}/Build/vcpkg-release/vcpkg" || die
	chmod +x "${S}/Build/vcpkg-release/vcpkg" || die

	local p name commit
	mkdir -p "${WORKDIR}/vcpkg-old" || die
	for p in "${VCPKG_OLD_PORTS[@]}"; do
		IFS=: read -r name _ commit <<<"${p}"
		tar -xzf "${DISTDIR}/vcpkg-${commit}.tar.gz" -C "${WORKDIR}/vcpkg-old" \
			"vcpkg-${commit}/ports/${name}" || die
	done
}

src_prepare() {
	cmake_src_prepare

	# vcpkg resolves versioned ports by git tree from its root's repository,
	# so turn the snapshot into one. Tree hashes depend only on content, so
	# they match upstream's.
	local vcpkg_root="${S}/Build/vcpkg-release"
	local -x GIT_AUTHOR_NAME=portage GIT_AUTHOR_EMAIL=portage@localhost
	local -x GIT_COMMITTER_NAME=portage GIT_COMMITTER_EMAIL=portage@localhost
	local -x GIT_AUTHOR_DATE="@0 +0000" GIT_COMMITTER_DATE="@0 +0000"
	git -C "${vcpkg_root}" init -q || die
	git -C "${vcpkg_root}" add -A || die
	git -C "${vcpkg_root}" commit -q -m "vcpkg ${VCPKG_COMMIT}" || die

	# Add the trees of the ports that vcpkg.json pins below the baseline.
	local p name tree commit got
	for p in "${VCPKG_OLD_PORTS[@]}"; do
		IFS=: read -r name tree commit <<<"${p}"
		got=$(
			export GIT_INDEX_FILE="${T}/index-${name}"
			git --git-dir="${vcpkg_root}/.git" \
				--work-tree="${WORKDIR}/vcpkg-old/vcpkg-${commit}" add "ports/${name}" &&
			git --git-dir="${vcpkg_root}/.git" write-tree --prefix="ports/${name}/"
		) || die "adding port ${name} failed"
		[[ ${got} == "${tree}" ]] || die "port ${name}: tree ${got}, expected ${tree}"
	done

	# Point the baseline at the local commit. Its versions/ is upstream's, and
	# a matching HEAD makes ladybird.py skip cloning and bootstrapping vcpkg.
	local head
	head=$(git -C "${vcpkg_root}" rev-parse HEAD) || die
	sed -i "s/\"builtin-baseline\": \"${VCPKG_COMMIT}\"/\"builtin-baseline\": \"${head}\"/" \
		vcpkg.json || die
	grep -q "\"builtin-baseline\": \"${head}\"" vcpkg.json || die "rewriting builtin-baseline failed"
}

src_configure() {
	# ladybird.py stages the vcpkg dependencies into Build/release/vcpkg_installed,
	# which the vcpkg toolchain file looks up relative to the build dir.
	BUILD_DIR="${S}/Build/release"

	export CARGO_HOME="${T}/cargo"
	export LADYBIRD_SOURCE_DIR="${S}"
	export VCPKG_DISABLE_METRICS=1
	export VCPKG_DOWNLOADS="${T}/vcpkg-downloads"
	mkdir -p "${VCPKG_DOWNLOADS}" || die

	# ladybird.py picks the vcpkg features from the CMake cache, which does not
	# exist yet; seed it so the "qt" feature is built.
	mkdir -p "${BUILD_DIR}" || die
	cat > "${BUILD_DIR}/CMakeCache.txt" <<-EOF || die
		LADYBIRD_BUILD_QT:BOOL=ON
		LADYBIRD_ENABLE_UPDATE_CHECK:BOOL=OFF
	EOF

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
		-DLADYBIRD_BUILD_QT=ON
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
