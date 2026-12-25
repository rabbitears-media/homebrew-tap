# CI runs these same targets.

TAP := rabbitears-media/tap
FORMULA := $(TAP)/rabbit-ears
TAP_DIR = $(shell brew --repository)/Library/Taps/rabbitears-media/homebrew-tap
HEALTH := http://127.0.0.1:8477/api/v2/health

export HOMEBREW_NO_AUTO_UPDATE := 1

.DEFAULT_GOAL := help
.PHONY: help tap lint test test-service bump clean

help: ## Print this target list
	@grep -hE '^[a-z0-9-]+:.*##' $(MAKEFILE_LIST) \
		| sort -t: -k1,1 \
		| awk 'BEGIN {FS = ":.*## "}; {printf "  %-14s %s\n", $$1, $$2}'

# Homebrew installs only from taps; a link makes this checkout the tap.
tap: ## Link this checkout in as the trusted rabbitears-media/tap tap
	@if [ ! -e "$(TAP_DIR)" ]; then mkdir -p "$(dir $(TAP_DIR))" && ln -s "$(CURDIR)" "$(TAP_DIR)"; fi
	@[ "$$(cd "$(TAP_DIR)" && pwd -P)" = "$$(pwd -P)" ] \
		|| { echo "$(TAP_DIR) is not this checkout" >&2; exit 1; }
	@brew trust --quiet --tap $(TAP)

lint: tap ## brew style and brew audit
	brew style $(TAP)
	brew audit --strict --online --formula $(FORMULA)

test: tap ## Bump script tests, then install the formula and run brew test
	scripts/bump-test.sh
	brew install --formula $(FORMULA)
	brew test $(FORMULA)

# CI only: it starts the service on the default port, which a server already
# running on the machine would hold.
test-service: ## Start the service and check it answers (CI only)
	@[ -n "$$CI" ] || { echo "test-service runs in CI only" >&2; exit 1; }
	brew services start $(FORMULA)
	@ok=; for i in $$(seq 60); do if curl -fsS $(HEALTH); then ok=1; break; fi; sleep 1; done; \
		echo; brew services stop $(FORMULA); \
		[ -n "$$ok" ] || { cat "$$(brew --prefix)/var/log/rabbit-ears.log"; exit 1; }

bump: ## Point the formula at the latest server release
	scripts/bump.sh

clean: ## Uninstall the formula and unlink and untrust the tap
	-brew uninstall --formula $(FORMULA)
	-brew untrust --quiet --tap $(TAP)
	@if [ -L "$(TAP_DIR)" ]; then rm "$(TAP_DIR)" && rmdir "$(dir $(TAP_DIR))" 2>/dev/null || true; fi
