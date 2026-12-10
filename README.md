SVG-TRANSLATION-MILL
--------------------
Licensed under: GPLv3

by Toni Serna <serna.toni@gmail.com>

Twitter: @toniserna

More info (SPANISH): http://cos.as/35l

The scenario
------------

If you come across an interesting svg (Scalable Vector Graphics), be a mind map, an infographic, the time line of events of "Pulp Fiction" or whatever, you will probably find  interesting to have it translated into a different language.

Without any help the process will be necessarily done from an svg editor like Inkscape on a copy of the original diagram. You will have to manually edit all the text boxes one by one and translate all the strings directly on the graphic.

This scenario worsens significantly if you are going to manage multiple translated versions of a graphic and need to contact a translator in order to get the job done. First of all you will need that the translator has an svg-compatible editor installed, then he or she must know the basics of editing vector graphics with such tool and besides you will probably have to check the final appearance of the graphic because the translator may have altered its layout.

The proposed solution
---------------------

Svg-translation-mill is a set of two bash scripts (svg2po.sh & po2svg.sh) that automatically generate a standard gettext PO file from a .svg, let anyone translate that file with a plain text editor or any PO editor, and finally merge it back, automatically generating a new translated version of the original svg.

Since version 2.0 the SVG is read as XML (with xsltproc), every text box is identified by its id, and the line breaks of multiline text boxes are kept.

Installation
------------

  # Ubuntu, Debian and derivatives: download the .deb package of the latest release
  # (https://github.com/toniserna/svg-translation-mill/releases/latest) and install it
  # with its dependencies. svg2po.sh and po2svg.sh are then in your PATH, with man pages.

sudo apt install ./svg-translation-mill_*_all.deb

  # Any other Linux or macOS: clone the repository and run "sudo make install"
  # (PREFIX=/usr/local by default; "make uninstall" removes it), or install it by hand:

  # You'll need xsltproc (already installed in macOS). awk and bash are already in any Linux or macOS.
  # gettext is optional: it brings msgmerge (for svg2po.sh -u) and msgfmt (to check PO files)

sudo apt-get install xsltproc gettext

  # Download the scripts to your preferred folder (the three .sh files must stay in the same folder)

git clone https://github.com/toniserna/svg-translation-mill.git

  # or, without git:

wget https://raw.githubusercontent.com/toniserna/svg-translation-mill/master/svg2po.sh https://raw.githubusercontent.com/toniserna/svg-translation-mill/master/po2svg.sh https://raw.githubusercontent.com/toniserna/svg-translation-mill/master/svgtm-common.sh
chmod a+x svg2po.sh po2svg.sh

  # To call them from anywhere, link them from a folder in your PATH, for example:

ln -s "$PWD/svg2po.sh" "$PWD/po2svg.sh" ~/.local/bin/

The new workflow
----------------

Let's suppose that you are the author of the svg file.

  1. You will compose your graphic (let's name it SVG_FILE) using Inkscape or any other editor. If any translation is needed, it includes different texts in your language of reference. If you are interested in facilitating contacting different translators consider to develop it at least an English version. When designing, keep texts as texts, do not convert them into paths or curves. It may be also interesting to export a bitmap version (.png, .jpg, .tiff etc.) of your SVG_FILE.

  2. From the command line, launch the first part of this mill:

     ./svg2po.sh SVG_FILE

   This will produce a file called SVG_FILE.po (same folder of the original file). It is a standard gettext PO file with one entry per text box of your SVG_FILE:

	#. 2 lines: keep the \n to keep the line breaks
	msgctxt "text1234"
	msgid "First line of a text box\nSecond line"
	msgstr ""

	msgctxt "text1240"
	msgid "A one-line text box"
	msgstr ""

	...

   msgctxt is the id of the text box (Inkscape gives one to every object); the translator does not need to touch it. Use `-o FILE` to choose another name, for example one file per language: `./svg2po.sh -o es.po SVG_FILE`.

   If the PO file already exists, svg2po.sh asks before overwriting it (or refuses, when it is not run from a terminal). Use `-f` to overwrite it, or `-u` to update it (see below). When run from a script, svg2po.sh only extracts the texts and asks nothing.

  3. Send your translator the bitmap version of your SVG_FILE along with SVG_FILE.po

  4. Looking at the bitmap, the translator edits SVG_FILE.po with any text editor or any PO tool (Poedit, Virtaal, Lokalize, Weblate...). Each `\n` is a line break in the drawing: keeping them keeps the lines; the translation may also have more or fewer lines than the original. Translations marked as fuzzy and empty ones are left in the original language.

  5. The translator sends you back SVG_FILE.po with the translations:

	msgctxt "text1234"
	msgid "First line of a text box\nSecond line"
	msgstr "Primera línea de un cuadro\nSegunda línea"

  6. Time to start the second set of gears of this mill:

     ./po2svg.sh SVG_FILE

     You will get a file called SVG_FILE_translated.svg in the same folder of the original one. With a PO file per language, `./po2svg.sh drawing.svg es.po` writes drawing.es.svg; `-o FILE` chooses any other name. po2svg.sh tells you how many texts were translated and warns about any entry it could not place.

  7. Open your new translated SVG with Inkscape and check it. Every translated line goes to its own line of the text box; extra lines are placed below the last one, with the same spacing. Long translations may still need some manual adjustments of the layout.

  8. You are done.

Updating a drawing that is already translated
---------------------------------------------
When you change the texts of SVG_FILE, run

     ./svg2po.sh -u SVG_FILE

and SVG_FILE.po gets the new texts while it keeps the translations (it needs msgmerge, from gettext). Translations of texts that changed are marked as fuzzy, so the translator can review them.

How texts are identified
------------------------
 * Every `<text>` and every flowed text (`<flowRoot>`) is a text box, identified by its id. A text box without id, or with an id that is repeated in the file, is identified by its position ("svgtm:text[3]"). If its text changed since the extraction, po2svg.sh looks for it by its text instead.

 * A text box is multiline when its `<tspan>` children are lines (Inkscape marks them with sodipodi:role="line"; other editors give each line its own y or dy). The paragraphs of a flowed text are its lines. Any other text box (plain text, text on a path, inline styles) is one line of text.

 * PO files made by svg2po.sh 1.x (without msgctxt) still work: their texts are found by their whole text.

Drawing for translation hints
-----------------------------
  * When designing an SVG graphic which has to be translated into several languages, try to keep every sentence which should be translated in the same text box.

  * Do not mix in the same text box different sentences.

Known limitations
-----------------
 * KL1 (first lines used as identifiers) is solved since version 2.0: every text box is identified by its id.

 * KL2: Inline styles inside a line (for example, one word in bold) are lost when that line is translated: the translated line gets the style of the line. A line whose whole text has one style keeps it.

 * KL3: The result is written by an XML processor: the content is the same, but the layout of the tags may change (attributes in one line, " instead of '). Inkscape and browsers read it the same way.

Testing
-------
Run `tests/run_tests.sh` (it needs xsltproc, and uses msgfmt, msgmerge and xmllint when they are installed). The same tests run on GitHub Actions, on Linux and macOS, for every push, along with ShellCheck.

To publish a release, set `SVGTM_VERSION` in svgtm-common.sh, add the version to CHANGELOG.md and push a tag with the same version (`git tag v2.0 && git push origin v2.0`). GitHub Actions runs the tests, builds the .deb package (`make deb` does the same locally, it needs dpkg-deb) and publishes the release with the package attached.

It is free software
-------------------
Please feel free to use, study, comment, suggest, improve and share as you want as it is Free Software n the terms defined by GPLv3. Please keep me informed and credited.

No Freedom no Fun.
