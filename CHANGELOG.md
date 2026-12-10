Changelog
---------
* 2012-06-03 v1.0
    - First release
    - Several improvements made at README.md
* 2012-06-04
    - TO_DO.md & this CHANGELOG.md added
    - Several improvements made at README.md and TO_DO.md
* 2026-12-08 v1.1
    - svg2po.sh writes a standard PO file (header, empty msgstr, escaped quotes, decoded XML entities) that msgfmt, Poedit and Virtaal accept
    - svg2po.sh extracts texts without `<tspan>` and counts the texts correctly
    - svg2po.sh no longer overwrites an existing SVG_FILE.po without asking (new -f option)
    - svg2po.sh and po2svg.sh run without questions when they are not run from a terminal
    - po2svg.sh no longer breaks the SVG when a translation contains & or other special characters
    - po2svg.sh matches original texts with [ ] . and other regular expression characters literally
    - KL1 reduced: a translation goes to the text box with the longest matching first line; real conflicts are reported (exit code 5) instead of mixing translations
    - po2svg.sh only joins the lines of the text boxes it translates; untranslated boxes keep all their lines
    - po2svg.sh understands PO files from other tools: multi-line strings, escaped quotes, fuzzy entries, and the "-" placeholder of v1.0
    - po2svg.sh checks the result with xmllint, when available, and never writes an invalid SVG
    - Error messages are shown again (a missing echo made them fail) and scripts exit with the documented codes
    - File names with spaces, temporary files (mktemp, cleaned on exit), po2svg.sh found from any folder
    - pcre2grep (package pcre2-utils) is used when available: pcregrep (PCRE1) is no longer maintained and recent distributions do not ship it
    - Automatic tests (tests/run_tests.sh) and GitHub Actions with ShellCheck
* 2026-12-08 v2.0
    - The SVG is read as XML with xsltproc instead of regular expressions: pcregrep and sed are no longer needed, and it works on macOS out of the box
    - Every text box is identified by its id, stored as msgctxt in the PO file: KL1 is solved, boxes with the same text or the same first line are translated on their own
    - Line breaks are kept: the lines of a box are joined with \n in the PO file, and each translated line goes to its own line (extra lines are added below with the same spacing, lines left over are removed)
    - Flowed text (flowRoot/flowPara), text on a path, lines with one style and SVG files with an svg: prefix are supported
    - svg2po.sh -u updates an existing PO file with msgmerge, keeping the translations; -o chooses the PO file
    - po2svg.sh accepts a PO file per language (po2svg.sh drawing.svg es.po writes drawing.es.svg) and -o
    - PO files made by version 1.x still work: their texts are found by their whole text
    - Invalid XML and XML files that are not SVG are rejected with a clear message
    - Shared code in svgtm-common.sh; tests extended to 100 checks, run on Linux and macOS
    - Ubuntu/Debian package (.deb), attached to every GitHub release, and a Makefile (make install, make uninstall, make deb)
    - Man pages for svg2po.sh and po2svg.sh
