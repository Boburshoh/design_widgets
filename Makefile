FLUTTER ?= flutter
DART ?= dart
FORMAT_PATHS ?= lib test example/lib example/test example/tool

.PHONY: check format analyze test doc-check publish-check clean

# publish-check needs a clean tree. Set FORMAT_PATHS to check just the edited Dart files.
check: format analyze test doc-check publish-check

format:
	$(DART) format -l 120 --output=none --set-exit-if-changed $(FORMAT_PATHS)

analyze:
	$(FLUTTER) analyze --no-pub
	cd example && $(FLUTTER) analyze --no-pub

test:
	$(FLUTTER) test --no-pub -j 2 --test-randomize-ordering-seed=random

doc-check:
	$(DART) doc --dry-run

publish-check:
	$(DART) pub publish --dry-run

clean:
	$(FLUTTER) clean
	cd example && $(FLUTTER) clean
