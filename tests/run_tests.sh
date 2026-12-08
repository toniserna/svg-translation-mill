#!/bin/bash
#
# Automatic tests for svg2po.sh and po2svg.sh
#
# Usage:
#     tests/run_tests.sh
#
# Needs pcre2grep or pcregrep (SVGTM_PCREGREP=/path/to/one forces it). Uses msgfmt (gettext) and xmllint when available.
# Exit code: number of failed checks (0 = all passed).

# The helpers below are called through check(), which shellcheck cannot follow.
# shellcheck disable=SC2317,SC2329

HERE=$(cd "$(dirname "$0")" && pwd)
SVG2PO="$HERE/../svg2po.sh"
PO2SVG="$HERE/../po2svg.sh"
FIX="$HERE/fixtures"

WORK=$(mktemp -d)
export TMPDIR="$WORK/tmp"
mkdir "$TMPDIR"
trap 'rm -rf "$WORK"' EXIT
cd "$WORK" || exit 1

PASS=0
FAIL=0
ok()   { PASS=$((PASS + 1)); echo "  ok   $1"; }
ko()   { FAIL=$((FAIL + 1)); echo "  FAIL $1"; }
check() { # check "DESCRIPTION" COMMAND...
    local DESC=$1; shift
    if "$@"; then ok "$DESC"; else ko "$DESC"; fi
}
has()    { grep -qF -- "$2" "$1"; }
valid_xml() { ! command -v xmllint >/dev/null || xmllint --noout "$1" 2>/dev/null; }
valid_po()  { ! command -v msgfmt >/dev/null || msgfmt -c -o /dev/null "$1" 2>/dev/null; }
run() { # run EXPECTED_EXIT_CODE COMMAND...  (non interactive, stderr kept in last.err)
    local EXPECTED=$1; shift
    "$@" </dev/null >/dev/null 2>last.err
    [ $? -eq "$EXPECTED" ]
}

echo "svg2po.sh"
cp "$FIX/cases.svg" cases.svg
check "extracts texts and exits 0"            run 0 "$SVG2PO" cases.svg
check "counts all 6 texts"                    has last.err "6 texts found"
check "writes a valid PO file"                valid_po cases.svg.po
check "joins the lines of a text block"       has cases.svg.po 'msgid "NO ENTRY"'
check "extracts texts without <tspan>"        has cases.svg.po 'msgid "Plain text no tspan"'
check "decodes entities and escapes quotes"   has cases.svg.po 'msgid "Tom & Jerry \"quoted\""'
check "keeps non ASCII texts"                 has cases.svg.po 'msgid "Ñandú está aquí"'
check "does not overwrite an existing PO"     run 4 "$SVG2PO" cases.svg
check "overwrites it with -f"                 run 0 "$SVG2PO" -f cases.svg
cp "$FIX/no_text.svg" no_text.svg
check "fails with exit 3 when there is no text" run 3 "$SVG2PO" no_text.svg
check "and leaves no PO file behind"          test ! -e no_text.svg.po
cp "$FIX/inkscape.svg" inkscape.svg
check "reads Inkscape multiline texts"        run 0 "$SVG2PO" inkscape.svg
check "  joining their lines"                 has inkscape.svg.po 'msgid "Hello world"'
check "  and texts that share a line"         has inkscape.svg.po 'msgid "B"'
check "  as a valid PO file"                  valid_po inkscape.svg.po
cp "$FIX/cases.svg" "with spaces.svg"
check "accepts file names with spaces"        run 0 "$SVG2PO" "with spaces.svg"
check "rejects files that are not SVG"        run 2 "$SVG2PO" "$HERE/run_tests.sh"
check "requires an argument"                  run 1 "$SVG2PO"

echo "po2svg.sh"
cat > cases.svg.po <<'PO'
msgid ""
msgstr ""
"Content-Type: text/plain; charset=UTF-8\n"

msgid "NO ENTRY"
msgstr "PROHIBIDO EL PASO"

msgid "NO WAY OUT"
msgstr "SIN SALIDA"

msgid "Tom & Jerry \"quoted\""
msgstr "Tom & Jerry \"citado\" <b>"

msgid "Plain text no tspan"
msgstr "Texto plano"

#, fuzzy
msgid "Path a/b * c.d [x]"
msgstr "Fuzzy, must be skipped"

msgid "Ñandú está aquí"
msgstr ""
"Rhea is "
"here \\1 & a/b"
PO
OUT=cases.svg_translated.svg
check "integrates translations and exits 0"   run 0 "$PO2SVG" cases.svg
check "writes well formed XML"                valid_xml $OUT
check "KL1: 'NO' does not take 'NO WAY OUT'"  has $OUT '>PROHIBIDO EL PASO</tspan></text>'
check "KL1: 'NO WAY OUT' gets its own text"   has $OUT '>SIN SALIDA</tspan>'
check "translates texts without <tspan>"      has $OUT '>Texto plano</text>'
check "XML encodes & < > in translations"     has $OUT '>Tom &amp; Jerry "citado" &lt;b&gt;</tspan>'
check "sed special characters are literal"    has $OUT '>Rhea is here \1 &amp; a/b</tspan>'
check "skips fuzzy translations"              has $OUT '>Path a/b * c.d [x]</tspan>'
check "reports the summary"                   has last.err "5 texts translated, 1 untranslated"

sed -i 's/^#, fuzzy$//' cases.svg.po
check "metacharacters in the original text"   run 0 "$PO2SVG" cases.svg
check "  are matched literally"               has $OUT '>Fuzzy, must be skipped</tspan>'

cat > "with spaces.svg.po" < cases.svg.po
check "accepts file names with spaces"        run 0 "$PO2SVG" "with spaces.svg"
check "  and writes the result"               has "with spaces.svg_translated.svg" 'SIN SALIDA'

cat > old.svg.po <<'PO'

msgid "NO ENTRY"
msgstr "-"

msgid "NO WAY OUT"
msgstr "SIN SALIDA"

msgid "Tom &amp; Jerry "quoted""
msgstr "Tom &amp; Jerry"
PO
cp "$FIX/cases.svg" old.svg
check "reads PO files made by version 1.0"    run 0 "$PO2SVG" old.svg
check "  '-' means untranslated"              has old.svg_translated.svg '>NO</tspan><tspan x="10" y="40" id="s2">ENTRY</tspan>'
check "  raw entities and quotes"             has old.svg_translated.svg '>Tom &amp; Jerry</tspan>'
check "  well formed XML"                     valid_xml old.svg_translated.svg

cp "$FIX/ambiguous.svg" ambiguous.svg
cat > ambiguous.svg.po <<'PO'
msgid "NO WAY OUT"
msgstr "SIN SALIDA"

msgid "NO"
msgstr "NON"

msgid "GO NO"
msgstr "VAS NON"
PO
check "ambiguous first lines exit 5"          run 5 "$PO2SVG" ambiguous.svg
check "  are reported"                        has last.err 'Ambiguous first line'
check "  and left untouched"                  has ambiguous.svg_translated.svg '>NO</tspan><tspan x="0" y="20">WAY OUT</tspan>'
check "  the rest are translated"             has ambiguous.svg_translated.svg '>VAS NON</tspan></text>'

cp "$FIX/anchor.svg" anchor.svg
printf 'msgid "Hello"\nmsgstr "Hola"\n\nmsgid "Bye Hello"\nmsgstr ""\n' > anchor.svg.po
check "only the first line identifies a block" run 0 "$PO2SVG" anchor.svg
check "  second lines are not replaced"       has anchor.svg_translated.svg '>Bye</tspan><tspan x="0" y="20">Hello</tspan>'
check "  the right block is"                  has anchor.svg_translated.svg '>Hola</tspan>'

printf 'msgid "Hello world"\nmsgstr "Hola mundo"\n\nmsgid "A"\nmsgstr "a"\n\nmsgid "B"\nmsgstr "b"\n' > inkscape.svg.po
check "Inkscape multiline texts"              run 0 "$PO2SVG" inkscape.svg
check "  translated as one line"              has inkscape.svg_translated.svg 'y="20">Hola mundo</tspan></text>'
check "  untranslated blocks keep all lines"  has inkscape.svg_translated.svg 'y="100">both lines</tspan>'
check "  texts sharing a line"                has inkscape.svg_translated.svg '<tspan>a</tspan></text><rect width="1" height="1"/><text x="0" y="220"><tspan>b</tspan>'
check "  well formed XML"                     valid_xml inkscape.svg_translated.svg

rm -f no_text.svg.po
check "missing PO file exits 4"               run 4 "$PO2SVG" no_text.svg
check "no temporary files are left"           test -z "$(ls -A "$TMPDIR")"

echo
echo "$PASS passed, $FAIL failed"
exit $FAIL
