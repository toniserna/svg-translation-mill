#!/bin/bash
#
# Builds the Debian/Ubuntu package of SVG Translation Mill.
#
# Usage:
#     packaging/build-deb.sh [OUTPUT_DIR]
#
# Writes OUTPUT_DIR/svg-translation-mill_VERSION_all.deb (default OUTPUT_DIR: dist) and prints
# its path. The version is read from svgtm-common.sh (SVGTM_VERSION). Needs make, dpkg-deb and
# gzip; no root needed (dpkg-deb --root-owner-group makes root the owner of every file).
#
# Installed layout:
#     /usr/share/svg-translation-mill/        svg2po.sh, po2svg.sh, svgtm-common.sh
#     /usr/bin/svg2po.sh, /usr/bin/po2svg.sh  symbolic links to the scripts above
#     /usr/share/man/man1/                    svg2po.sh.1.gz, po2svg.sh.1.gz
#     /usr/share/doc/svg-translation-mill/    README.md, changelog.gz, copyright

set -euo pipefail

TOP=$(cd "$(dirname "$0")/.." && pwd)
OUT=${1:-dist}
case $OUT in /*) ;; *) OUT="$PWD/$OUT" ;; esac

NAME=svg-translation-mill
VERSION=$(sed -n 's/^SVGTM_VERSION=//p' "$TOP/svgtm-common.sh")
[ -n "$VERSION" ] || { echo "SVGTM_VERSION not found in svgtm-common.sh" >&2; exit 1; }
EPOCH=${SOURCE_DATE_EPOCH:-$(git -C "$TOP" log -1 --format=%ct 2>/dev/null || date +%s)}
DATE=$(date -u -R -d "@$EPOCH")
YEAR=$(date -u +%Y -d "@$EPOCH")

STAGE=$(mktemp -d)
trap 'rm -r -- "$STAGE"' EXIT
ROOT="$STAGE/$NAME"

# Program files and man pages
make -s -C "$TOP" install DESTDIR="$ROOT" PREFIX=/usr

# Documentation
DOC="$ROOT/usr/share/doc/$NAME"
install -d "$DOC"
install -m 644 "$TOP/README.md" "$DOC/README.md"
tr -d '\r' < "$TOP/CHANGELOG.md" | gzip -9n > "$DOC/changelog.gz"
gzip -9n > "$DOC/changelog.Debian.gz" <<CHANGELOG
$NAME ($VERSION) unstable; urgency=medium

  * Release $VERSION: see changelog.gz for the changes.

 -- Toni Serna <serna.toni@gmail.com>  $DATE
CHANGELOG
cat > "$DOC/copyright" <<COPYRIGHT
Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/
Upstream-Name: $NAME
Source: https://github.com/toniserna/$NAME

Files: *
Copyright: 2012-$YEAR Toni Serna
License: GPL-3+
 This program is free software: you can redistribute it and/or modify
 it under the terms of the GNU General Public License as published by
 the Free Software Foundation, either version 3 of the License, or
 (at your option) any later version.
 .
 On Debian systems, the complete text of the GNU General Public License
 version 3 can be found in /usr/share/common-licenses/GPL-3.
COPYRIGHT
chmod 644 "$DOC"/*

# Control files
install -d "$ROOT/DEBIAN"
SIZE=$(du -sk "$ROOT/usr" | cut -f1)
cat > "$ROOT/DEBIAN/control" <<CONTROL
Package: $NAME
Version: $VERSION
Architecture: all
Maintainer: Toni Serna <serna.toni@gmail.com>
Installed-Size: $SIZE
Depends: xsltproc, gawk | mawk | original-awk
Recommends: gettext, libxml2-utils
Suggests: inkscape, poedit | virtaal
Section: graphics
Priority: optional
Homepage: https://github.com/toniserna/$NAME
Description: translate the texts of SVG drawings with gettext PO files
 SVG Translation Mill extracts the texts of an SVG drawing to a standard
 gettext PO file (svg2po.sh), so that anyone can translate it with a text
 editor or any PO editor, and merges the translations back into a new,
 translated SVG file (po2svg.sh).
 .
 Every text box is identified by its id, line breaks are kept, flowed text
 is supported, and one PO file per language can be applied to the same
 drawing.
CONTROL
(cd "$ROOT" && find usr -type f | LC_ALL=C sort | xargs md5sum) > "$ROOT/DEBIAN/md5sums"
chmod 644 "$ROOT/DEBIAN/control" "$ROOT/DEBIAN/md5sums"

# Same timestamps on every build of the same commit
find "$ROOT" -exec touch -h -d "@$EPOCH" {} +

mkdir -p "$OUT"
DEB="$OUT/${NAME}_${VERSION}_all.deb"
SOURCE_DATE_EPOCH=$EPOCH dpkg-deb --root-owner-group -Zxz --build "$ROOT" "$DEB" >/dev/null
echo "$DEB"
