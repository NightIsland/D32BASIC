# D32BASIC build and test
#
#   make               build build/d32basic.nex (release)
#   make test-nex      build build/d32basic-test.nex (TESTMODE)
#   make test          run every test case against the .NEX in jnext
#   make test-303     the same on an emulated core 3.03.03 (the new DMA)
#   make test-unconverted   the same with the interpreter alone, converting nothing
#   make cardwait      check that music keeps time while files are read
#   make plumbing      check the test harness itself
#   make oracle        build the 6809 oracle runner
#   make rom DRAGONBASIC=/path/to/DragonBasic   build the oracle ROM (local only)
#   make expected      regenerate tests/expected/ from the oracle ROM
#
# Tools: sjasmplus, jnext, lwasm (only for `make rom`) and a C compiler.
# Override paths with SJASMPLUS=..., JNEXT=..., LWASM=...

SJASMPLUS ?= sjasmplus
JNEXT     ?= jnext
CC        ?= cc
SRC       := $(wildcard src/*.asm src/*.inc)

all: build/d32basic.nex

build/d32basic.nex: $(SRC) | build
	$(SJASMPLUS) -isrc --msg=war --lst=build/d32basic.lst src/main.asm
	python3 tools/page_check.py build/d32basic.lst || (rm -f $@; exit 1)

build/d32basic-test.nex: $(SRC) | build
	$(SJASMPLUS) -isrc --msg=war -DTESTMODE=1 --lst=build/d32basic-test.lst src/main.asm

test-nex: build/d32basic-test.nex

# The same, but no line is converted (bas_comp.asm)
build/d32basic-itest.nex: $(SRC) | build
	$(SJASMPLUS) -isrc --msg=war -DTESTMODE=1 -DNOCONV=1 --lst=build/d32basic-itest.lst src/main.asm

build build/oracle:
	mkdir -p $@

oracle: build/oracle/dragon_oracle

build/oracle/dragon_oracle: tools/oracle/dragon_oracle.c tools/oracle/mc6809.c tools/oracle/mc6809.h | build/oracle
	$(CC) -O2 -o $@ tools/oracle/dragon_oracle.c tools/oracle/mc6809.c

rom: | build/oracle
ifneq ($(D32ROM),)
	@test "$$(wc -c < "$(D32ROM)")" -eq 16384 || (echo "$(D32ROM) is not a 16K ROM image"; exit 1)
	cp "$(D32ROM)" build/oracle/d32.rom
else
	@test -n "$(DRAGONBASIC)" || (echo "set D32ROM=/path/to/d32.rom (a Dragon 32 ROM image) or DRAGONBASIC=/path/to/DragonBasic (the source repository)"; exit 1)
	python3 tools/oracle/build_rom.py "$(DRAGONBASIC)" build/oracle/d32.rom --listing build/oracle/d32.lst
endif

expected: oracle
	python3 tests/run.py --expected

test: build/d32basic-test.nex
	JNEXT=$(JNEXT) python3 tests/run.py

test-303: build/d32basic-test.nex
	JNEXT=$(JNEXT) JNEXT_ARGS=--experimental-core-30303 python3 tests/run.py

test-unconverted: build/d32basic-itest.nex
	JNEXT=$(JNEXT) D32_NEX=build/d32basic-itest.nex python3 tests/run.py

# A card that takes time: every esxDOS call lasts 1, 10 or 50 ms more
CARDWAITS := $(foreach w,4 40 200,build/d32basic-wait$(w).nex)
$(CARDWAITS): build/d32basic-wait%.nex: $(SRC) | build
	$(SJASMPLUS) -isrc --msg=war -DTESTMODE=1 -DCARDWAIT=$* --lst=build/d32basic-wait.lst src/main.asm
	mv build/d32basic-wait.nex $@

cardwait: $(CARDWAITS)
	JNEXT=$(JNEXT) python3 tests/cardwait.py $(CARDWAITS)

plumbing: build/d32basic-test.nex
	JNEXT=$(JNEXT) python3 tests/run.py --plumbing

clean:
	rm -f build/d32basic*.nex build/d32basic*.lst

.PHONY: all test-nex oracle rom expected test test-303 test-unconverted cardwait plumbing clean
