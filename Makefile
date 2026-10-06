FLUTTER ?= flutter
DART ?= dart

.PHONY: check format analyze test publish-check

# Everything CI checks: run it before pushing. publish-check fails while published files have uncommitted changes.
check: format analyze test publish-check

format:
	$(DART) format --output=none --set-exit-if-changed lib test example/lib example/tool

analyze:
	$(FLUTTER) analyze
	cd example && $(FLUTTER) analyze

test:
	$(FLUTTER) test

publish-check:
	$(DART) pub publish --dry-run
