#!/bin/bash
#
# Automatic tests for svg2po.sh and po2svg.sh
#
# Usage:
#     tests/run_tests.sh
#
# Needs xsltproc. Uses msgfmt and msgmerge (gettext) and xmllint when available.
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
SKIP=0
ok()   { PASS=$((PASS + 1)); echo "  ok   $1"; }
ko()   { FAIL=$((FAIL + 1)); echo "  FAIL $1"; }
check() { # check "DESCRIPTION" COMMAND...
    local DESC=$1; shift
    if "$@"; then ok "$DESC"; else ko "$DESC"; fi
}
has()    { grep -qF -- "$2" "$1"; }
hasnt()  { ! grep -qF -- "$2" "$1"; }
valid_xml() { ! command -v xmllint >/dev/null || xmllint --noout "$1" 2>/dev/null; }
valid_po()  { ! command -v msgfmt >/dev/null || msgfmt -c -o /dev/null "$1" 2>/dev/null; }
run() { # run EXPECTED_EXIT_CODE COMMAND...  (non interactive, stderr kept in last.err)
    local EXPECTED=$1; shift
    "$@" </dev/null >/dev/null 2>last.err
    [ $? -eq "$EXPECTED" ]
}
po() { # po FILE: writes a PO file from stdin, with a header
    { printf 'msgid ""\nmsgstr ""\n"Content-Type: text/plain; charset=UTF-8\\n"\n\n'; cat; } > "$1"
}

echo "svg2po.sh"
cp "$FIX/cases.svg" cases.svg
check "extracts texts and exits 0"            run 0 "$SVG2PO" cases.svg
check "counts all 6 texts"                    has last.err "6 texts found"
check "writes a valid PO file"                valid_po cases.svg.po
check "uses the id of the text as msgctxt"    has cases.svg.po 'msgctxt "t1"'
check "keeps the lines of a text block"       has cases.svg.po 'msgid "NO\nENTRY"'
check "  and tells the translator"            has cases.svg.po '#. 2 lines'
check "extracts texts without <tspan>"        has cases.svg.po 'msgid "Plain text no tspan"'
check "decodes entities and escapes quotes"   has cases.svg.po 'msgid "Tom & Jerry \"quoted\""'
check "keeps non ASCII texts"                 has cases.svg.po 'msgid "Ñandú está aquí"'
check "does not overwrite an existing PO"     run 4 "$SVG2PO" cases.svg
check "overwrites it with -f"                 run 0 "$SVG2PO" -f cases.svg
check "writes to another file with -o"        run 0 "$SVG2PO" -o cases.es.po cases.svg
check "  that exists"                         has cases.es.po 'msgctxt "t6"'
cp "$FIX/no_text.svg" no_text.svg
check "fails with exit 3 when there is no text" run 3 "$SVG2PO" no_text.svg
check "and leaves no PO file behind"          test ! -e no_text.svg.po
cp "$FIX/inkscape.svg" inkscape.svg
check "reads Inkscape multiline texts"        run 0 "$SVG2PO" inkscape.svg
check "  keeping their lines"                 has inkscape.svg.po 'msgid "Hello\nworld"'
check "  and texts that share a line"         has inkscape.svg.po 'msgid "B"'
check "  texts without id get a position key" has inkscape.svg.po 'msgctxt "svgtm:text[4]"'
check "  as a valid PO file"                  valid_po inkscape.svg.po
cp "$FIX/features.svg" features.svg
check "reads other kinds of text"             run 0 "$SVG2PO" features.svg
check "  flowed text, one line per paragraph" has features.svg.po 'msgid "Flowed first paragraph\nFlowed second"'
check "  text on a path"                      has features.svg.po 'msgid "Text on a path"'
check "  lines with inner styles"             has features.svg.po 'msgid "Bold line"'
check "  inline styles"                       has features.svg.po 'msgid "Mixed red words"'
check "  repeated ids get a position key"     has features.svg.po 'msgctxt "svgtm:text[6]"'
check "  same first line, different boxes"    has features.svg.po 'msgctxt "same2"'
check "  empty texts are skipped"             hasnt features.svg.po 'msgctxt "empty"'
check "  as a valid PO file"                  valid_po features.svg.po
cp "$FIX/cases.svg" "with spaces.svg"
check "accepts file names with spaces"        run 0 "$SVG2PO" "with spaces.svg"
check "rejects XML files that are not SVG"    run 2 "$SVG2PO" "$FIX/not_svg.xml"
check "rejects files that are not XML"        run 2 "$SVG2PO" "$HERE/run_tests.sh"
check "rejects broken SVG files"              run 2 "$SVG2PO" "$FIX/broken.svg"
check "requires an argument"                  run 1 "$SVG2PO"
mkdir -p bin && ln -s "$SVG2PO" bin/svg2po && cp "$FIX/cases.svg" linked.svg
check "works through a symbolic link"         run 0 bin/svg2po linked.svg

echo "po2svg.sh"
po cases.svg.po <<'PO'
msgctxt "t1"
msgid "NO\nENTRY"
msgstr "PROHIBIDO\nEL PASO"

msgctxt "t2"
msgid "NO WAY OUT"
msgstr "SIN SALIDA"

msgctxt "t3"
msgid "Tom & Jerry \"quoted\""
msgstr "Tom & Jerry \"citado\" <b>"

msgctxt "t4"
msgid "Plain text no tspan"
msgstr "Texto plano"

#, fuzzy
msgctxt "t5"
msgid "Path a/b * c.d [x]"
msgstr "Fuzzy, must be skipped"

msgctxt "t6"
msgid "Ñandú está aquí"
msgstr ""
"Rhea is "
"here \\1 & a/b"
PO
OUT=cases.svg_translated.svg
check "integrates translations and exits 0"   run 0 "$PO2SVG" cases.svg
check "writes well formed XML"                valid_xml $OUT
check "keeps the lines"                       has $OUT 'id="s1">PROHIBIDO</tspan><tspan x="10" y="40" id="s2">EL PASO</tspan></text>'
check "each box gets its own translation"     has $OUT '>SIN SALIDA</tspan>'
check "translates texts without <tspan>"      has $OUT '>Texto plano</text>'
check "XML encodes & < > in translations"     has $OUT '>Tom &amp; Jerry "citado" &lt;b&gt;</tspan>'
check "special characters are literal"        has $OUT '>Rhea is here \1 &amp; a/b</tspan>'
check "skips fuzzy translations"              has $OUT '>Path a/b * c.d [x]</tspan>'
check "reports the summary"                   has last.err "5 texts translated, 1 untranslated"
check "keeps the original SVG untouched"      cmp -s cases.svg "$FIX/cases.svg"

rm -f $OUT
check "accepts the default PO file by name"   run 0 "$PO2SVG" cases.svg cases.svg.po
check "  and writes the default result"       test -s $OUT
cp cases.svg.po es.po
check "  es.po gives cases.es.svg"            run 0 "$PO2SVG" cases.svg es.po
check "  that exists"                         has cases.es.svg 'SIN SALIDA'
check "-o chooses the output file"            run 0 "$PO2SVG" -o out.svg cases.svg es.po
check "  that exists"                         has out.svg 'SIN SALIDA'

cp cases.svg.po "with spaces.svg.po"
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
check "  texts found by their whole text"     has old.svg_translated.svg '>SIN SALIDA</tspan>'
check "  raw entities and quotes"             has old.svg_translated.svg '>Tom &amp; Jerry</tspan>'

cp "$FIX/ambiguous.svg" ambiguous.svg
po ambiguous.svg.po <<'PO'
msgid "NO WAY OUT"
msgstr "SIN SALIDA"

msgid "NO"
msgstr "NON"

msgid "GO NO"
msgstr "VAS NON"
PO
check "KL1 is gone, even with 1.x PO files"   run 0 "$PO2SVG" ambiguous.svg
check "  'NO / WAY OUT' gets its translation" has ambiguous.svg_translated.svg 'y="0">SIN SALIDA</tspan></text>'
check "  'NO' gets its own"                   has ambiguous.svg_translated.svg 'y="50">NON</tspan>'
check "  'GO / NO' too"                       has ambiguous.svg_translated.svg 'y="90">VAS NON</tspan></text>'

cp "$FIX/anchor.svg" anchor.svg
po anchor.svg.po <<'PO'
msgctxt "svgtm:text[2]"
msgid "Hello"
msgstr "Hola"

msgctxt "svgtm:text[1]"
msgid "Bye\nHello"
msgstr ""
PO
check "position keys"                         run 0 "$PO2SVG" anchor.svg
check "  second lines are not replaced"       has anchor.svg_translated.svg '>Bye</tspan><tspan x="0" y="20">Hello</tspan>'
check "  the right box is"                    has anchor.svg_translated.svg 'y="50">Hola</tspan>'
po moved.svg.po <<'PO'
msgctxt "svgtm:text[1]"
msgid "Hello"
msgstr "Hola"
PO
cp "$FIX/anchor.svg" moved.svg
check "  a position whose text changed"       run 0 "$PO2SVG" moved.svg
check "  is found by its text instead"        has moved.svg_translated.svg 'y="50">Hola</tspan>'
check "  and the box at that position kept"   has moved.svg_translated.svg '>Bye</tspan><tspan x="0" y="20">Hello</tspan>'

po inkscape.svg.po <<'PO'
msgctxt "text1"
msgid "Hello\nworld"
msgstr "Hola\nmundo\ncruel\n¡adiós!"

msgctxt "text2"
msgid "Keep\nboth lines"
msgstr "Una sola línea"

msgctxt "svgtm:text[3]"
msgid "A"
msgstr "a"
PO
check "Inkscape multiline texts"              run 0 "$PO2SVG" inkscape.svg
check "  more lines: added below, same step"  has inkscape.svg_translated.svg 'y="40">mundo</tspan><tspan sodipodi:role="line" x="10" y="60">cruel</tspan><tspan sodipodi:role="line" x="10" y="80">¡adiós!</tspan></text>'
check "  new lines have no repeated ids"      hasnt inkscape.svg_translated.svg 'id="tspan2" x="10" y="60"'
check "  fewer lines: the rest are removed"   has inkscape.svg_translated.svg 'y="80">Una sola línea</tspan></text>'
check "  untranslated boxes are kept"         has inkscape.svg_translated.svg '<tspan>B</tspan>'
check "  texts missing in the PO reported"    has last.err '1 texts of the drawing are not in the PO file'
check "  well formed XML"                     valid_xml inkscape.svg_translated.svg

po features.svg.po <<'PO'
msgctxt "flow1"
msgid "Flowed first paragraph\nFlowed second"
msgstr "Primer párrafo\nSegundo\nTercero"

msgctxt "onpath"
msgid "Text on a path"
msgstr "Texto en\nun trazo"

msgctxt "bold"
msgid "Bold line"
msgstr "Línea negrita\nY otra"

msgctxt "mixed"
msgid "Mixed red words"
msgstr "Palabras mezcladas"

msgctxt "single"
msgid "Single line"
msgstr "Una\nDos"

msgctxt "svgtm:text[6]"
msgid "Second duplicate id"
msgstr "Segundo id repetido"

msgctxt "same1"
msgid "NO\nENTRY"
msgstr "PROHIBIDO\nEL PASO"

msgctxt "same2"
msgid "NO\nPARKING"
msgstr "NO\nAPARCAR"

msgctxt "gone"
msgid "Not in the drawing"
msgstr "No está"
PO
OUT=features.svg_translated.svg
check "other kinds of text"                   run 0 "$PO2SVG" features.svg
check "  flowed text paragraphs"              has $OUT '<flowPara id="fp1">Primer párrafo</flowPara><flowPara id="fp2">Segundo</flowPara><flowPara>Tercero</flowPara></flowRoot>'
check "  the flow region is kept"             has $OUT '<flowRegion><rect width="200" height="100" x="300" y="10"/></flowRegion>'
check "  text on a path stays on the path"    has $OUT '<textPath xlink:href="#curve">Texto en un trazo</textPath>'
check "  inner styles are kept"               has $OUT '<tspan style="font-weight:bold" id="b1">Línea negrita</tspan>'
check "  new lines placed with dy"            has $OUT '<tspan sodipodi:role="line" x="10" dy="1.25em"><tspan style="font-weight:bold">Y otra</tspan></tspan>'
check "  inline styles become plain text"     has $OUT '<text id="mixed" x="10" y="60">Palabras mezcladas</text>'
check "  plain text gets new lines"           has $OUT '>Una<tspan x="10" dy="1.25em">Dos</tspan></text>'
check "  repeated ids by position"            has $OUT 'y="120">First duplicate id</text>'
check "  repeated ids by position (2)"        has $OUT 'y="150">Segundo id repetido</text>'
check "  same first line, own translations"   has $OUT 'y="180">PROHIBIDO</tspan>'
check "  same first line, own translations (2)" has $OUT 'y="250">APARCAR</tspan>'
check "  comments are kept"                   has $OUT '<!-- A comment that must be kept -->'
check "  unknown entries reported"            has last.err 'Not found in the SVG, ignored: "Not in the drawing"'
check "  well formed XML"                     valid_xml $OUT

cp "$FIX/prefixed.svg" prefixed.svg
po prefixed.svg.po <<'PO'
msgctxt "t"
msgid "Prefixed"
msgstr "Con\nprefijo"
PO
check "SVG with an svg: prefix"               run 0 "$PO2SVG" prefixed.svg
check "  new elements use the prefix"         has prefixed.svg_translated.svg '>Con<svg:tspan x="5" dy="1.25em">prefijo</svg:tspan></svg:text>'

rm -f no_text.svg.po
check "missing PO file exits 4"               run 4 "$PO2SVG" no_text.svg

echo "svg2po.sh -u"
if command -v msgmerge >/dev/null
then
    cp "$FIX/inkscape.svg" upd.svg
    po upd.svg.po <<'PO'
msgctxt "text1"
msgid "Hello\nworld"
msgstr "Hola\nmundo"
PO
    sed -i.bak 's/>world</>planet</' upd.svg
    check "updates an existing PO file"       run 0 "$SVG2PO" -u upd.svg
    check "  adds the new texts"              has upd.svg.po 'msgctxt "svgtm:text[4]"'
    check "  keeps changed texts as fuzzy"    has upd.svg.po '#, fuzzy'
    check "  with their translation"          has upd.svg.po '"Hola\n"'
    sed -i.bak 's/^#, fuzzy.*//' upd.svg.po
    check "  that po2svg.sh reads back"       run 0 "$PO2SVG" upd.svg
    check "  line by line"                    has upd.svg_translated.svg 'y="20">Hola</tspan><tspan sodipodi:role="line" id="tspan2" x="10" y="40">mundo</tspan>'
    check "  as a valid PO file"              valid_po upd.svg.po
else
    SKIP=$((SKIP + 1)); echo "  skip msgmerge is not installed"
fi

check "no temporary files are left"           test -z "$(ls -A "$TMPDIR")"

echo
echo "$PASS passed, $FAIL failed, $SKIP skipped"
exit $FAIL
