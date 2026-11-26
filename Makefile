NAME := cpushaders

# debug build, then run it
run:
	zig build run

# optimized build, copied to ~/bin
prod:
	zig build -Doptimize=ReleaseFast
	@$(MAKE) install

install:
	mkdir -p ~/bin
	rm -f ~/bin/$(NAME)
	cp zig-out/bin/$(NAME) ~/bin/$(NAME)

test:
	zig build test

# direct imports of each source file
deps:
	@grep -n '@import' src/*.zig

.PHONY: run prod install test deps
