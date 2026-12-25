# CI runs these same targets.

TAP := rabbitears-media/tap
FORMULA := $(TAP)/rabbit-ears
TAP_DIR = $(shell brew --repository)/Library/Taps/rabbitears-media/homebrew-tap
HEALTH := http://127.0.0.1:8477/api/v2/health
IS_THIS_CHECKOUT = [ "$$(cd "$(TAP_DIR)" 2>/dev/null && pwd -P)" = "$$(pwd -P)" ]

export HOMEBREW_NO_AUTO_UPDATE := 1

.DEFAULT_GOAL := help
.PHONY: help tap lint test test-service bump clean

help: ## Print this target list
	@grep -hE '^[a-z0-9-]+:.*##' $(MAKEFILE_LIST) \
		| sort -t: -k1,1 \
		| awk 'BEGIN {FS = ":.*## "}; {printf "  %-14s %s\n", $$1, $$2}'

# Homebrew installs only from taps; a link makes this checkout the tap. A
# broken link, left by a moved checkout, is replaced.
tap: ## Link this checkout in as the trusted rabbitears-media/tap tap
	@if [ ! -e "$(TAP_DIR)" ]; then mkdir -p "$(dir $(TAP_DIR))" && ln -sfn "$(CURDIR)" "$(TAP_DIR)"; fi
	@$(IS_THIS_CHECKOUT) || { echo "$(TAP_DIR) is not this checkout" >&2; exit 1; }
	@brew trust --quiet --tap $(TAP)

lint: tap ## brew style and brew audit
	brew style $(TAP)
	brew audit --strict --online --formula $(FORMULA)

# brew install downloads only this platform's archive, and brew fetch --os
# fetches nothing for a formula without bottles, so every archive is checked
# against its hash here.
test: tap ## Bump script tests, check every archive's hash, install the formula and run brew test
	scripts/bump-test.sh
	@awk '/^ *url "/ { gsub(/^ *url "|"$$/, ""); url = $$0 } /^ *sha256 "/ { gsub(/^ *sha256 "|"$$/, ""); print $$0, url }' \
		Formula/rabbit-ears.rb | while read -r sum url; do \
		echo "checking $$url"; \
		[ "$$(curl -fsSL --max-time 300 "$$url" | shasum -a 256 | cut -d' ' -f1)" = "$$sum" ] \
			|| { echo "$$url does not match its sha256" >&2; exit 1; }; \
	done
	brew install --formula $(FORMULA)
	brew test $(FORMULA)

# CI only: it starts the service on the default port, which a server already
# running on the machine would hold.
test-service: ## Start the service and check it answers (CI only)
	@[ -n "$$CI" ] || { echo "test-service runs in CI only" >&2; exit 1; }
	brew services start $(FORMULA)
	@ok=; for i in $$(seq 60); do if curl -fsS --max-time 5 $(HEALTH); then ok=1; break; fi; sleep 1; done; \
		echo; brew services stop $(FORMULA); \
		[ -n "$$ok" ] || { cat "$$(brew --prefix)/var/log/rabbit-ears.log"; exit 1; }

bump: ## Point the formula at the latest server release
	scripts/bump.sh

clean: ## Uninstall the formula and unlink and untrust the tap
	@[ -L "$(TAP_DIR)" ] && $(IS_THIS_CHECKOUT) \
		|| { echo "$(TAP_DIR) is not a link to this checkout; leaving it alone" >&2; exit 1; }
	-brew uninstall --formula $(FORMULA)
	-brew untrust --quiet --tap $(TAP)
	rm "$(TAP_DIR)"
	-rmdir "$(dir $(TAP_DIR))" 2>/dev/null
