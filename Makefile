# exponentialcms-client-cobol - GnuCOBOL 3.x programs on libexponentialcms (GNU make; gmake on the BSDs).
#
#   make deps         clone libexponentialcms (se7enxweb/exponentialcms-client-c) at $(C_REF) into $(CDIR)
#   make              libexpcobol.a (libexponentialcms + the bridge) and the example programs in bin/
#   make check        the test program and the examples against the mock server (Python 3)
#   make zos-syntax   the z/OS source set through cobc -fsyntax-only -std=ibm (no mainframe needed)
#   make install PREFIX=/usr/local    libexpcobol.a, the copybooks and the examples
#
# Use an installed libexponentialcms instead of the clone: make CDIR= C_CFLAGS="`pkg-config --cflags libexponentialcms`"
# C_LIBS="`pkg-config --libs libexponentialcms`" (the User-Agent then names libexponentialcms).
#
# SPDX-FileCopyrightText: 2026 7x (se7enx.com), Exponential Foundation and 7x
# SPDX-License-Identifier: MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later

VERSION = 0.0.2
# A tag or a commit of libexponentialcms generated from the contract of schema/: a commit of its main while its next
# release is not out.
C_REF = 5a25696395d637ea2e892f8361500b4ec1f1801c
C_REPO = https://github.com/se7enxweb/exponentialcms-client-c
CDIR = deps/exponentialcms-client-c

PREFIX = /usr/local
CC = cc
AR = ar
RANLIB = ranlib
COBC = cobc
PKG_CONFIG = pkg-config
PYTHON = python3
CFLAGS = -O2
WARNFLAGS = -Wall -Wextra -Wno-unused-parameter
COBFLAGS = -fstatic-call
CURL_CFLAGS = `$(PKG_CONFIG) --cflags libcurl`
CURL_LIBS = `$(PKG_CONFIG) --libs libcurl`
EXE =

ifneq ($(CDIR),)
C_CFLAGS = -I$(CDIR)/include -I$(CDIR)/src -DEXP_NATIVE_HTTP '-DEXP_CLIENT_NAME="exponentialcms-client-cobol"' $(CURL_CFLAGS)
C_OBJS = obj/exp_json.o obj/exp_client.o obj/exp_api.o obj/exp_net_curl.o
C_LIBS = $(CURL_LIBS)
endif

BRIDGE_OBJS = obj/expcobol.o obj/expcobol_gen.o
EXAMPLES = bin/EXPLIST$(EXE) bin/EXPREAD$(EXE) bin/EXPSRCH$(EXE)
LIBS = libexpcobol.a $(C_LIBS) -lm

all: libexpcobol.a $(EXAMPLES)

deps:
	test -d $(CDIR) || { git init --quiet $(CDIR) && git -C $(CDIR) fetch --quiet --depth 1 $(C_REPO) $(C_REF) \
	    && git -C $(CDIR) checkout --quiet FETCH_HEAD; } || { rm -rf $(CDIR); exit 1; }

obj/exp_%.o: $(CDIR)/src/exp_%.c
	@mkdir -p obj
	$(CC) $(CFLAGS) $(WARNFLAGS) $(C_CFLAGS) -c $< -o $@

obj/expcobol.o: src/expcobol.c src/expcobol.h src/expcobol_gen.h
	@mkdir -p obj
	$(CC) $(CFLAGS) $(WARNFLAGS) -Isrc $(C_CFLAGS) -c src/expcobol.c -o $@

obj/expcobol_gen.o: src/expcobol_gen.c src/expcobol.h src/expcobol_gen.h
	@mkdir -p obj
	$(CC) $(CFLAGS) $(WARNFLAGS) -Isrc $(C_CFLAGS) -c src/expcobol_gen.c -o $@

libexpcobol.a: $(C_OBJS) $(BRIDGE_OBJS)
	rm -f $@
	$(AR) rc $@ $(C_OBJS) $(BRIDGE_OBJS)
	$(RANLIB) $@

bin/%$(EXE): examples/%.cbl libexpcobol.a copy/*.cpy
	@mkdir -p bin
	$(COBC) -x $(COBFLAGS) -I copy -o $@ $< $(LIBS)

bin/testexp$(EXE): tests/TESTEXP.cbl libexpcobol.a copy/*.cpy
	@mkdir -p bin
	$(COBC) -x $(COBFLAGS) -I copy -o $@ tests/TESTEXP.cbl $(LIBS)

check: bin/testexp$(EXE) $(EXAMPLES)
	$(PYTHON) tests/run.py

# EXPZCONV is left out: it uses NATIONAL-OF and DISPLAY-OF, which Enterprise COBOL has and GnuCOBOL 3.1 does not.
zos-syntax:
	for f in zos/cobol/*.cbl; do \
	    case $$f in */EXPZCONV.cbl) continue ;; esac; \
	    $(COBC) -fsyntax-only -std=ibm -I copy -I zos/copy -I zos/ci-stubs $$f || exit 1; \
	done
	@echo "PASS the z/OS programs pass cobc -fsyntax-only -std=ibm (EXPZCONV left out)"

install: all
	mkdir -p $(DESTDIR)$(PREFIX)/lib $(DESTDIR)$(PREFIX)/share/exponentialcms-cobol/copy $(DESTDIR)$(PREFIX)/bin
	cp libexpcobol.a $(DESTDIR)$(PREFIX)/lib/
	cp copy/*.cpy $(DESTDIR)$(PREFIX)/share/exponentialcms-cobol/copy/
	cp $(EXAMPLES) $(DESTDIR)$(PREFIX)/bin/

clean:
	rm -rf obj bin libexpcobol.a *.rpt tests/out

.PHONY: all deps check zos-syntax install clean
