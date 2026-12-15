# Builds the engine and installs it as WebKit is installed: into PREFIX, with the same file names, so that it replaces
# the WPE WebKit of the system (a package is the way for that: see PKGBUILD).
#   make && sudo make install
# For work on the engine, build.sh, pacweb.sh and run.sh need no installation.

STAGE ?= 4-games
PREFIX ?= /usr/local
# The prefix is compiled into the engine (where it finds its web process): changing it builds nearly everything again.
# One build folder for each prefix: the prefix is cached in it, and an old one left paths of the first prefix in the engine.
BUILD ?= $(CURDIR)/build/make-$(STAGE)$(subst /,-,$(PREFIX))
JOBS ?= 4

# make builds into here, as it would be installed; make install only copies.
staging = $(BUILD)/staging
staged = $(staging)$(PREFIX)

all: engine

engine:
	BUILD_DIR=$(BUILD) ENGINE_PREFIX=$(PREFIX) NO_INSTALL=1 JOBS=$(JOBS) $(CURDIR)/build.sh $(STAGE)
	rm -rf $(staging)
	DESTDIR=$(staging) CMAKE_INSTALL_ALWAYS=1 cmake --install $(BUILD) --strip >/dev/null

# Writes nothing in the build folder, so running it as root leaves no root-owned files there.
# --remove-destination: a browser that is open keeps the files it has.
install:
	@[ -d $(staged)/lib ] || { echo "Nothing built yet: run make first" >&2; exit 1; }
	mkdir -p $(DESTDIR)$(PREFIX)
	cp -a --no-preserve=ownership --remove-destination $(staged)/. $(DESTDIR)$(PREFIX)/
	cd $(staged) && find . ! -type d | sed 's|^\./||' > $(DESTDIR)$(PREFIX)/share/pacwebkit-files

# Removes what install listed.
uninstall:
	@[ -f $(DESTDIR)$(PREFIX)/share/pacwebkit-files ] || { echo "Not installed in $(PREFIX)" >&2; exit 1; }
	cd $(DESTDIR)$(PREFIX) && while IFS= read -r f; do rm -f -- "$$f"; done < share/pacwebkit-files
	# Then the folders that were left empty (never PREFIX itself, and never a folder that still holds something).
	cd $(DESTDIR)$(PREFIX) && while IFS= read -r f; do d=$$(dirname "$$f"); while [ "$$d" != . ]; do echo "$$d"; d=$$(dirname "$$d"); done; done \
	    < share/pacwebkit-files | sort -ru | while IFS= read -r d; do rmdir -- "$$d" 2>/dev/null || true; done
	rm -f $(DESTDIR)$(PREFIX)/share/pacwebkit-files
	rmdir $(DESTDIR)$(PREFIX)/share 2>/dev/null || true

clean:
	rm -rf $(BUILD)

.PHONY: all engine install uninstall clean
