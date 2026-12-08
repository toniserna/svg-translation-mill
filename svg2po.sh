#!/bin/bash
#
# Usage:
#     svg2po.sh [-f] SVG_FILE
#
#     -f    Overwrite SVG_FILE.po if it already exists
#     -h    Show this help
#
# Licensed under: GPLv3 (full text at LICENSE.md)
#
# Author: Toni Serna <serna.toni@gmail.com>
#
# Version/Date(YYYY-MM-DD): 1.1/2026-12-08
#
# Dependencies: pcre2grep (or pcregrep), sed, awk, po2svg.sh
#
# Recommended: inkscape
#
# Optional: virtaal, poedit or any other PO editor
#
# Description:
#     Extracts the literal texts included in <text> ... </text> blocks from SVG_FILE.
# The result is stored in a file called SVG_FILE.po, a standard gettext PO file with a header
# and one entry per text block:
#
#     <blank line>
#     msgid "Literal text"
#     msgstr ""
#
# In SVG format a multiline text block is split in multiple <tspan>text</tspan> blocks, one per line.
# This script concatenates in a single string all the <tspan>text</tspan> blocks in any <text> .. </text> blocks.
# XML entities (&amp; &lt; ...) are decoded and quotes are escaped as \" so that any PO tool can read it.
#
# When run from a terminal it offers to open the file in your editor and, once every text
# is translated, to run po2svg.sh. When run from a script (no terminal) it only extracts.
#
# Exit codes: 0 OK, 1 usage, 2 not an SVG file, 3 no texts found, 4 missing dependency or
# SVG_FILE.po already exists (use -f).
#
# Changelog (YYYY-MM-DD[:Version]):
#
#     2012-06-03:1.0
#         First release
#     2026-12-08:1.1
#         Bug fixes: see CHANGELOG.md
#

usage() {
    echo -e "Usage:\n    svg2po.sh [-f] SVG_FILE\n\n    -f    Overwrite SVG_FILE.po if it already exists" >&2
}

die() { # die EXIT_CODE MESSAGE
    echo -e "ERROR. $2" >&2
    exit "$1"
}

#----------------------------------------------------------
# Options and input SVG_FILE validation tests
FORCE=0
while getopts ":fh" OPT
do
    case $OPT in
        f) FORCE=1 ;;
        h) usage; exit 0 ;;
        *) usage; exit 1 ;;
    esac
done
shift $((OPTIND - 1))

SVG_FILE=$1
PO_FILE="$SVG_FILE.po"

[ -z "$SVG_FILE" ] && usage && exit 1
[ -f "$SVG_FILE" ] || die 1 "File not found: $SVG_FILE"
if ! file -b "$SVG_FILE" | grep -q SVG
then
    die 2 "This script is only able to process\nSVG (Scalable Vector Graphic) files"
fi
for DEP in sed awk
do
    command -v "$DEP" >/dev/null || die 4 "Missing dependency: $DEP"
done
# pcre2grep (package pcre2-utils) is preferred: pcregrep belongs to PCRE1, which is no longer
# maintained and is missing in recent distributions. SVGTM_PCREGREP forces one of them.
PCREGREP=${SVGTM_PCREGREP:-$(command -v pcre2grep || command -v pcregrep)}
[ -n "$PCREGREP" ] || die 4 "Missing dependency: pcre2grep (package pcre2-utils) or pcregrep"

INTERACTIVE=0
[ -t 0 ] && INTERACTIVE=1

# ask "QUESTION" -> returns 0 when the answer is y/Y
ask() {
    local ANSWER
    echo -en "$1\n[y/n] " >&2
    read -r -n1 ANSWER
    echo >&2
    [ "$ANSWER" = y ] || [ "$ANSWER" = Y ]
}

if [ -e "$PO_FILE" ] && [ $FORCE -eq 0 ]
then
    if [ $INTERACTIVE -eq 1 ]
    then
        ask "$PO_FILE already exists and may contain translations.\nOverwrite it?" || exit 0
    else
        die 4 "$PO_FILE already exists. Use -f to overwrite it."
    fi
fi

TMP_FILE=$(mktemp) || die 4 "Unable to create a temporary file"
trap 'rm -f "$TMP_FILE"' EXIT

# The hard core
sed -E -n '1h;1!H;${;g;s/<tspan[^>]*>/ /g;p;}' "$SVG_FILE" | sed 's/<\/tspan>//g' | "$PCREGREP" -Mo '<text[^>]*>.*<\/text>' | sed -E -n '1h;1!H;${;g;s/<text[^>]*> ?/\nmsgid "/g;p;}' | sed 's/<\/text>/"\nmsgstr ""/g' > "$TMP_FILE"
#
# Regular expressions and chain of operations explained:
#
# 1. First "sed": It is able to operate with multiline regular expressions.
#    It searches all the <tspan [something]> tags and replaces them with a blank space.
# 2. Second "sed": In a multiline enabled expression it deletes all the </tspan> tags from the file.
#    At this point the different lines of every text box are put toghether at the same line with
#    an extra blank space at the beginning and a blank between every line.
# 3. pcregrep: It is a multiline-enabled version of the normal "grep", it returns only the parts of
#    the file that match the form: <text [something]>[Literal text]</text>
# 4. Third "sed": Another multiline expression to get rid of all the "<text [something]> " tags and
#    replace them for [newline]msgid ". The blank is optional: texts without <tspan> have none.
# 5. Fourth "sed": This removes the </text> tags and replaces them with a closing <">[newline]msgstr ""
# 6. The result of this chain of transformations is stored in a temporary file, and then
#    the "awk" below turns it into a well formed PO file.
#
# The awk program:
#  - joins texts that span several lines and normalizes blanks,
#  - decodes XML entities and escapes \ and " as the PO format requires,
#  - skips empty texts and repeated texts (a PO file must not contain the same msgid twice),
#  - writes the PO header.
awk -v SVG="$SVG_FILE" '
function decode(s) {
    gsub(/&lt;/, "<", s); gsub(/&gt;/, ">", s)
    gsub(/&quot;/, "\"", s); gsub(/&apos;/, "\047", s)
    gsub(/&amp;/, "\\&", s)
    return s
}
function poescape(s) {
    gsub(/\\/, "\\\\", s); gsub(/"/, "\\\"", s)
    return s
}
function flush(   t) {
    if (!inid) return
    inid = 0
    t = buf
    sub(/"[ \t\r]*$/, "", t)
    gsub(/[ \t\r\n]+/, " ", t); sub(/^ /, "", t); sub(/ $/, "", t)
    t = decode(t)
    if (t == "" || (t in seen)) return
    seen[t] = 1
    n++
    printf "\nmsgid \"%s\"\nmsgstr \"\"\n", poescape(t)
}
BEGIN {
    print "# Translations for " SVG
    print "# Generated by SVG Translation Mill (svg2po.sh 1.1)"
    print "msgid \"\""
    print "msgstr \"\""
    print "\"Project-Id-Version: " poescape(SVG) "\\n\""
    print "\"MIME-Version: 1.0\\n\""
    print "\"Content-Type: text/plain; charset=UTF-8\\n\""
    print "\"Content-Transfer-Encoding: 8bit\\n\""
}
/^msgid "/ { flush(); inid = 1; buf = substr($0, 8); next }
/^msgstr ""/ { flush(); next }
inid { buf = buf " " $0 }
END { flush() }
' "$TMP_FILE" > "$TMP_FILE.po"

NumMSGID=$(grep -c '^msgid "..*"' "$TMP_FILE.po")
if [ "$NumMSGID" -eq 0 ]
then
    rm -f "$TMP_FILE.po"
    die 3 "No texts found in this file\nRemember that curves or bitmaps will not be processed"
fi
mv "$TMP_FILE.po" "$PO_FILE" || die 4 "Unable to write $PO_FILE"

echo -e "Text extraction finished: $NumMSGID texts found.\nA file $PO_FILE has been generated\n" >&2

[ $INTERACTIVE -eq 1 ] || exit 0

ask "Would you like to start translating it now?\n(Your default editor will be opened)" || exit 0
${VISUAL:-${FCEDIT:-${EDITOR:-vi}}} "$PO_FILE"

# Untranslated entries: empty msgstr (or "-", as used by version 1.0), header excluded
NumPENDING=$(awk '/^msgid ""$/ { hdr = 1; next } /^msgid / { hdr = 0 } /^msgstr "(-)?"$/ && !hdr { n++ } END { print n + 0 }' "$PO_FILE")
PO2SVG="$(dirname "$0")/po2svg.sh"
if [ "$NumPENDING" -eq 0 ] && ask "Finished translating?\n(If finished the new texts will be integrated in a new SVG file)"
then
    exec "$PO2SVG" "$SVG_FILE"
fi
echo -e "$NumPENDING texts are still untranslated.\nWhen translation is ready remember to execute:\n    po2svg.sh $SVG_FILE" >&2
exit 0
