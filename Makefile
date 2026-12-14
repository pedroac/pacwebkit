# Builds the engine and installs it, with the command "pacwebkit" that runs the installed pacweb on it.
#   make && sudo make install
# For work on the engine, build.sh, pacweb.sh and run.sh need no installation.

STAGE ?= 4-games
PREFIX ?= /usr/local
BINDIR ?= $(PREFIX)/bin
# The engine keeps to its own folder, out of the way of the system's WebKit. This path is
# compiled into it: changing it builds nearly everything again.
ENGINEDIR ?= $(PREFIX)/lib/pacwebkit
BUILD ?= $(CURDIR)/build/make-$(STAGE)
JOBS ?= 4

# make builds into here, as it would be installed; make install only copies.
staging = $(BUILD)/staging
staged = $(staging)$(ENGINEDIR)
target = $(DESTDIR)$(ENGINEDIR)

all: engine

engine:
	BUILD_DIR=$(BUILD) ENGINE_PREFIX=$(ENGINEDIR) NO_INSTALL=1 JOBS=$(JOBS) $(CURDIR)/build.sh $(STAGE)
	rm -rf $(staging)
	DESTDIR=$(staging) CMAKE_INSTALL_ALWAYS=1 cmake --install $(BUILD) --strip >/dev/null

# Writes nothing in the build folder, so running it as root leaves no root-owned files there.
# --remove-destination: a browser that is open keeps the files it has.
# Only the engine and the command: the pacweb it runs is the one that is installed already.
install:
	@[ -d $(staged)/lib ] || { echo "Nothing built yet: run make first" >&2; exit 1; }
	mkdir -p $(target) $(DESTDIR)$(BINDIR)
	cp -a --no-preserve=ownership --remove-destination $(staged)/. $(target)/
	install -m644 settings.sh $(target)/settings.sh
	sed 's|@ENGINEDIR@|$(ENGINEDIR)|' pacwebkit.in > $(DESTDIR)$(BINDIR)/pacwebkit
	chmod 755 $(DESTDIR)$(BINDIR)/pacwebkit
	{ cd $(staged) && find . ! -type d; printf './settings.sh\n'; } > $(target)/installed-files

# Removes what install listed, and the folders that leaves empty.
uninstall:
	@[ -f $(target)/installed-files ] || { echo "Not installed in $(target)" >&2; exit 1; }
	cd $(target) && while IFS= read -r f; do rm -f -- "$$f"; done < installed-files
	rm -f $(target)/installed-files $(DESTDIR)$(BINDIR)/pacwebkit
	find $(target) -depth -type d -empty -delete

clean:
	rm -rf $(BUILD)

.PHONY: all engine install uninstall clean
