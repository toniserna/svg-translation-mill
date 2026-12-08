Planned TO DOs and improvements
-------------------------------
* Version 2.0: read the SVG with a real XML parser instead of regular expressions
* Solving KL1 completely: identify every text box by its id (msgctxt) instead of its first line
* Keep line breaks: one PO line (\n) per `<tspan>`, so that translated texts keep their lines
* Several languages from the same SVG: a .pot template, `po2svg.sh SVG_FILE LANG.po` and msgmerge to update translations
* Nested `<tspan>`, `<textPath>` and flowed text (KL2)
* Packaging (.deb, Makefile with install) in order to simplify and improve configuration
