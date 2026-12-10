# SVG Translation Mill
#
#     make install [PREFIX=/usr/local] [DESTDIR=]   install the scripts, links and man pages
#     make uninstall [PREFIX=/usr/local]            remove them
#     make test                                     run the automatic tests
#     make deb                                      build dist/svg-translation-mill_VERSION_all.deb

PREFIX  ?= /usr/local
DESTDIR ?=
NAME     = svg-translation-mill
SHARE    = $(PREFIX)/share/$(NAME)
BIN      = $(PREFIX)/bin
MAN1     = $(PREFIX)/share/man/man1
SCRIPTS  = svg2po.sh po2svg.sh
MANPAGES = packaging/man/svg2po.sh.1 packaging/man/po2svg.sh.1

.PHONY: install uninstall test deb

install:
	install -d $(DESTDIR)$(SHARE) $(DESTDIR)$(BIN) $(DESTDIR)$(MAN1)
	install -m 755 $(SCRIPTS) $(DESTDIR)$(SHARE)/
	install -m 755 svgtm-common.sh $(DESTDIR)$(SHARE)/
	for s in $(SCRIPTS); do ln -sf ../share/$(NAME)/$$s $(DESTDIR)$(BIN)/$$s; done
	for m in $(MANPAGES); do gzip -9n < $$m > $(DESTDIR)$(MAN1)/$$(basename $$m).gz; done

uninstall:
	for s in $(SCRIPTS); do rm -f $(DESTDIR)$(BIN)/$$s $(DESTDIR)$(MAN1)/$$s.1.gz $(DESTDIR)$(SHARE)/$$s; done
	rm -f $(DESTDIR)$(SHARE)/svgtm-common.sh
	-rmdir $(DESTDIR)$(SHARE)

test:
	tests/run_tests.sh

deb:
	packaging/build-deb.sh dist
