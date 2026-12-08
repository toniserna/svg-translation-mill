#!/bin/bash
#
# svgtm-common.sh: code shared by svg2po.sh and po2svg.sh. It is not meant to be run directly:
# both scripts load it from the folder where they are installed.
#
# Licensed under: GPLv3 (full text at LICENSE.md)
#
# Author: Toni Serna <serna.toni@gmail.com>
#
# Version/Date(YYYY-MM-DD): 2.0/2026-12-08
#
# Dependencies: xsltproc, awk
#
# How texts are identified
# ------------------------
#     Since version 2.0 the SVG file is read with a real XML parser (xsltproc), not with regular
# expressions. Every <text> and every flowed text (<flowRoot>) is a "text box" and gets a key:
#
#     - its id attribute, when it has one and it is unique in the file (Inkscape always sets one);
#     - otherwise "svgtm:text[N]" or "svgtm:flowRoot[N]": its position among the boxes of that kind.
#
#     The key is stored as the msgctxt of the PO entry, so two boxes with the same text, or with the
# same first line, can no longer be confused (this was KL1 in version 1.x).
#
# How lines are kept
# ------------------
#     A box is "multiline" when its <tspan> children are lines: Inkscape marks them with
# sodipodi:role="line", and other editors give every line its own y or dy. The lines of a box, and
# the <flowPara> of a flowed text, are joined with \n in the msgid. When the translation keeps the
# \n, each translated line goes to its own line in the drawing: extra lines are added below the
# last one and the lines left over are removed. A translation without \n becomes a one-line box,
# as in version 1.x.
#
#     Any other box (plain text, inline styled <tspan>, <textPath>) is one line of text.

# Used by the scripts that load this file
# shellcheck disable=SC2034
SVGTM_VERSION=2.0

svgtm_die() { # svgtm_die EXIT_CODE MESSAGE
    echo -e "ERROR. $2" >&2
    exit "$1"
}

# svgtm_ask "QUESTION" -> returns 0 when the answer is y/Y
svgtm_ask() {
    local ANSWER
    echo -en "$1\n[y/n] " >&2
    read -r -n1 ANSWER
    echo >&2
    [ "$ANSWER" = y ] || [ "$ANSWER" = Y ]
}

svgtm_require() { # svgtm_require COMMAND...
    local DEP
    for DEP in "$@"
    do
        command -v "$DEP" >/dev/null || svgtm_die 4 "Missing dependency: $DEP"
    done
}

# Every temporary file goes to SVGTM_TMP, removed on exit
svgtm_tmpdir() {
    SVGTM_TMP=$(mktemp -d) || svgtm_die 4 "Unable to create a temporary directory"
    trap 'rm -rf "$SVGTM_TMP"' EXIT
}

#----------------------------------------------------------
# XSLT pieces shared by the extraction and the integration stylesheets

# Key of the current text box (see "How texts are identified")
SVGTM_XSL_KEY='
<xsl:key name="ids" match="*[@id]" use="@id"/>
<xsl:template name="key">
    <xsl:choose>
        <xsl:when test="string(@id) != &apos;&apos; and count(key(&apos;ids&apos;, @id)) = 1">
            <xsl:value-of select="@id"/>
        </xsl:when>
        <xsl:otherwise>
            <xsl:value-of select="concat(&apos;svgtm:&apos;, local-name(), &apos;[&apos;, count(preceding::*[local-name() = local-name(current())]) + 1, &apos;]&apos;)"/>
        </xsl:otherwise>
    </xsl:choose>
</xsl:template>'

# Extraction: one line per text box, "KEY<tab>KIND<tab>NUMBER_OF_LINES<tab>MSGID", where MSGID is
# already escaped for a PO file (\\ \" and \n between lines). The first line is SVGTM-NOT-SVG when
# the root element is not <svg>.
svgtm_extract() { # svgtm_extract SVG_FILE OUTPUT_FILE
    cat > "$SVGTM_TMP/extract.xsl" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet version="1.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform">
<xsl:output method="text" encoding="UTF-8"/>
$SVGTM_XSL_KEY

<xsl:template match="/">
    <xsl:if test="local-name(/*) != 'svg'">SVGTM-NOT-SVG<xsl:text>&#10;</xsl:text></xsl:if>
    <xsl:for-each select="//*[local-name() = 'text' or local-name() = 'flowRoot']">
        <xsl:variable name="lines" select="self::*[local-name() = 'flowRoot']/*[local-name() = 'flowPara']
            | self::*[local-name() = 'text'][*[local-name() = 'tspan'][@*[local-name() = 'role'] = 'line' or @y or @dy]]/*[local-name() = 'tspan']"/>
        <xsl:variable name="msgid">
            <xsl:choose>
                <xsl:when test="\$lines">
                    <xsl:for-each select="\$lines">
                        <xsl:if test="position() &gt; 1">\\n</xsl:if>
                        <xsl:call-template name="escape"><xsl:with-param name="s" select="normalize-space(.)"/></xsl:call-template>
                    </xsl:for-each>
                </xsl:when>
                <xsl:when test="local-name() = 'text'">
                    <xsl:call-template name="escape"><xsl:with-param name="s" select="normalize-space(.)"/></xsl:call-template>
                </xsl:when>
            </xsl:choose>
        </xsl:variable>
        <xsl:if test="\$msgid != '' and normalize-space(.) != ''">
            <xsl:call-template name="key"/>
            <xsl:value-of select="concat('&#9;', local-name(), '&#9;', count(\$lines) + number(not(\$lines)), '&#9;', \$msgid, '&#10;')"/>
        </xsl:if>
    </xsl:for-each>
</xsl:template>

<xsl:template name="replace">
    <xsl:param name="s"/><xsl:param name="from"/><xsl:param name="to"/>
    <xsl:choose>
        <xsl:when test="contains(\$s, \$from)">
            <xsl:value-of select="concat(substring-before(\$s, \$from), \$to)"/>
            <xsl:call-template name="replace">
                <xsl:with-param name="s" select="substring-after(\$s, \$from)"/>
                <xsl:with-param name="from" select="\$from"/><xsl:with-param name="to" select="\$to"/>
            </xsl:call-template>
        </xsl:when>
        <xsl:otherwise><xsl:value-of select="\$s"/></xsl:otherwise>
    </xsl:choose>
</xsl:template>

<xsl:template name="escape">
    <xsl:param name="s"/>
    <xsl:variable name="backslashes">
        <xsl:call-template name="replace">
            <xsl:with-param name="s" select="\$s"/><xsl:with-param name="from" select="'\\'"/><xsl:with-param name="to" select="'\\\\'"/>
        </xsl:call-template>
    </xsl:variable>
    <xsl:call-template name="replace">
        <xsl:with-param name="s" select="string(\$backslashes)"/><xsl:with-param name="from" select="'&quot;'"/><xsl:with-param name="to" select="'\\&quot;'"/>
    </xsl:call-template>
</xsl:template>
</xsl:stylesheet>
EOF
    xsltproc --nonet "$SVGTM_TMP/extract.xsl" "$1" > "$2" 2> "$SVGTM_TMP/xsltproc.err" ||
        svgtm_die 2 "$1 is not a valid XML file:\n$(head -3 "$SVGTM_TMP/xsltproc.err")"
    if [ "$(head -1 "$2")" = SVGTM-NOT-SVG ]
    then
        svgtm_die 2 "This script is only able to process\nSVG (Scalable Vector Graphic) files"
    fi
}

# Integration: copies SVG_FILE and replaces the text boxes listed in TRANSLATIONS_XML:
#     <tr><t k="KEY"><l>line 1</l><l>line 2</l></t>...</tr>
svgtm_merge() { # svgtm_merge SVG_FILE TRANSLATIONS_XML OUTPUT_FILE
    cat > "$SVGTM_TMP/merge.xsl" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet version="1.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform">
<xsl:output method="xml" encoding="UTF-8"/>
<xsl:param name="tr"/>
<xsl:variable name="T" select="document($tr)/tr"/>
SVGTM_XSL_KEY

<!-- Everything else is copied as it is -->
<xsl:template match="@*|node()">
    <xsl:copy><xsl:apply-templates select="@*|node()"/></xsl:copy>
</xsl:template>

<xsl:template match="*[local-name() = 'text' or local-name() = 'flowRoot']">
    <xsl:variable name="k"><xsl:call-template name="key"/></xsl:variable>
    <xsl:variable name="t" select="$T/t[@k = string($k)]"/>
    <xsl:variable name="lines" select="self::*[local-name() = 'flowRoot']/*[local-name() = 'flowPara']
        | self::*[local-name() = 'text'][*[local-name() = 'tspan'][@*[local-name() = 'role'] = 'line' or @y or @dy]]/*[local-name() = 'tspan']"/>
    <xsl:choose>
        <xsl:when test="not($t)">
            <xsl:copy><xsl:apply-templates select="@*|node()"/></xsl:copy>
        </xsl:when>
        <xsl:when test="$lines">
            <xsl:call-template name="lines"><xsl:with-param name="t" select="$t"/><xsl:with-param name="lines" select="$lines"/></xsl:call-template>
        </xsl:when>
        <xsl:otherwise>
            <xsl:call-template name="oneline"><xsl:with-param name="t" select="$t"/></xsl:call-template>
        </xsl:otherwise>
    </xsl:choose>
</xsl:template>

<!-- A box made of lines: line i of the translation goes to line i of the box -->
<xsl:template name="lines">
    <xsl:param name="t"/><xsl:param name="lines"/>
    <xsl:variable name="n" select="count($lines)"/>
    <xsl:variable name="last" select="$lines[$n]"/>
    <!-- Distance between the last two lines, used to place the new ones -->
    <xsl:variable name="y" select="number($last/@y)"/>
    <xsl:variable name="step" select="$y - number($lines[$n - 1]/@y)"/>
    <xsl:copy>
        <xsl:apply-templates select="@*"/>
        <xsl:apply-templates select="*[count(. | $lines) != count($lines)] | comment()"/>
        <xsl:for-each select="$t/l">
            <xsl:variable name="i" select="position()"/>
            <xsl:variable name="txt" select="string(.)"/>
            <xsl:choose>
                <xsl:when test="$i &lt;= $n">
                    <xsl:for-each select="$lines[$i]">
                        <xsl:copy>
                            <xsl:apply-templates select="@*"/>
                            <xsl:call-template name="content"><xsl:with-param name="txt" select="$txt"/></xsl:call-template>
                        </xsl:copy>
                    </xsl:for-each>
                </xsl:when>
                <xsl:otherwise>
                    <xsl:for-each select="$last">
                        <xsl:copy>
                            <xsl:apply-templates select="@*[local-name() != 'id' and local-name() != 'y' and local-name() != 'dy']"/>
                            <xsl:choose>
                                <xsl:when test="string($step) != 'NaN' and $step != 0">
                                    <xsl:attribute name="y"><xsl:value-of select="round(($y + ($i - $n) * $step) * 1000) div 1000"/></xsl:attribute>
                                </xsl:when>
                                <xsl:when test="local-name() = 'tspan'">
                                    <xsl:attribute name="dy">1.25em</xsl:attribute>
                                </xsl:when>
                            </xsl:choose>
                            <xsl:call-template name="content"><xsl:with-param name="txt" select="$txt"/><xsl:with-param name="clone" select="true()"/></xsl:call-template>
                        </xsl:copy>
                    </xsl:for-each>
                </xsl:otherwise>
            </xsl:choose>
        </xsl:for-each>
    </xsl:copy>
</xsl:template>

<!-- A one-line box: plain text, inline styles or a textPath -->
<xsl:template name="oneline">
    <xsl:param name="t"/>
    <xsl:variable name="tspan">
        <xsl:if test="contains(name(), ':')"><xsl:value-of select="concat(substring-before(name(), ':'), ':')"/></xsl:if>
        <xsl:text>tspan</xsl:text>
    </xsl:variable>
    <xsl:variable name="x" select="@x"/>
    <xsl:copy>
        <xsl:apply-templates select="@*"/>
        <xsl:apply-templates select="*[local-name() = 'title' or local-name() = 'desc'] | comment()"/>
        <xsl:choose>
            <xsl:when test="*[local-name() = 'textPath']">
                <xsl:for-each select="*[local-name() = 'textPath'][1]">
                    <xsl:copy>
                        <xsl:apply-templates select="@*"/>
                        <xsl:for-each select="$t/l"><xsl:if test="position() &gt; 1"><xsl:text> </xsl:text></xsl:if><xsl:value-of select="."/></xsl:for-each>
                    </xsl:copy>
                </xsl:for-each>
            </xsl:when>
            <xsl:when test="count($t/l) = 1">
                <xsl:call-template name="content"><xsl:with-param name="txt" select="string($t/l)"/></xsl:call-template>
            </xsl:when>
            <xsl:otherwise>
                <xsl:variable name="ns" select="namespace-uri()"/>
                <xsl:value-of select="$t/l[1]"/>
                <xsl:for-each select="$t/l[position() &gt; 1]">
                    <xsl:element name="{$tspan}" namespace="{$ns}">
                        <xsl:if test="$x"><xsl:attribute name="x"><xsl:value-of select="$x"/></xsl:attribute></xsl:if>
                        <xsl:attribute name="dy">1.25em</xsl:attribute>
                        <xsl:value-of select="."/>
                    </xsl:element>
                </xsl:for-each>
            </xsl:otherwise>
        </xsl:choose>
    </xsl:copy>
</xsl:template>

<!-- The text of a line. When the line only holds one styled element (bold, a color...), the
     translation goes inside it, so that the style is kept -->
<xsl:template name="content">
    <xsl:param name="txt"/><xsl:param name="clone" select="false()"/>
    <xsl:choose>
        <xsl:when test="count(*) = 1 and not(text()[normalize-space()]) and not(*/*)">
            <xsl:for-each select="*">
                <xsl:copy>
                    <xsl:apply-templates select="@*[not($clone) or local-name() != 'id']"/>
                    <xsl:value-of select="$txt"/>
                </xsl:copy>
            </xsl:for-each>
        </xsl:when>
        <xsl:otherwise><xsl:value-of select="$txt"/></xsl:otherwise>
    </xsl:choose>
</xsl:template>
</xsl:stylesheet>
EOF
    # The key template is shared with the extraction stylesheet
    SVGTM_KEY="$SVGTM_XSL_KEY" awk '$0 == "SVGTM_XSL_KEY" { print ENVIRON["SVGTM_KEY"]; next } { print }' \
        "$SVGTM_TMP/merge.xsl" > "$SVGTM_TMP/merge2.xsl"
    xsltproc --nonet --stringparam tr "$2" "$SVGTM_TMP/merge2.xsl" "$1" > "$3" 2> "$SVGTM_TMP/xsltproc.err" ||
        svgtm_die 6 "Unable to integrate the translations:\n$(head -3 "$SVGTM_TMP/xsltproc.err")"
}
