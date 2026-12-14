# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

DISTUTILS_USE_PEP517=setuptools
PYTHON_COMPAT=( python3_{12..14} )

inherit distutils-r1 systemd udev

DESCRIPTION="Scan button on a Fujitsu ScanSnap iX500 to a paperless-ngx consume folder"
HOMEPAGE="https://github.com/pdemonaco-iac/scan2paperless"
SRC_URI="https://github.com/pdemonaco-iac/scan2paperless/archive/refs/tags/${PV}.tar.gz -> ${P}.tar.gz"

LICENSE="Apache-2.0"
SLOT="0"
KEYWORDS="~amd64"

RDEPEND="
	acct-group/scan2paperless
	acct-group/scanner
	acct-user/scan2paperless
	app-text/tesseract
	dev-python/pillow[${PYTHON_USEDEP}]
	media-gfx/img2pdf[${PYTHON_USEDEP}]
	media-gfx/sane-backends
"

distutils_enable_tests unittest

python_test() {
	eunittest -s tests -t .
}

python_install_all() {
	distutils-r1_python_install_all

	systemd_dounit contrib/scan2paperless.service
	udev_dorules contrib/70-scan2paperless.rules
	insinto /etc
	doins contrib/scan2paperless.conf
}

pkg_postinst() {
	udev_reload
}

pkg_postrm() {
	udev_reload
}
