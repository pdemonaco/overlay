# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit acct-user

DESCRIPTION="A user for the scan2paperless scan button watcher"
ACCT_USER_ID="-1"
ACCT_USER_GROUPS=( scan2paperless scanner )

acct-user_add_deps
