# blood_lib: the libraries every Blood program uses. `make` shows what it can do.
.DEFAULT_GOAL := help
# The make of macOS looks for a plain command in the PATH it began with, unless its shell has an argument.
SHELL := /usr/bin/env bash
export PATH := $(HOME)/.local/blood:$(PATH)
# With its full path: the make of macOS (3.81) looks for a plain name in the PATH it began with.
BLOOD    ?= $(HOME)/.local/blood/blood
ifeq ($(shell command -v clang >/dev/null 2>&1 || echo no),no)
  ifneq ($(wildcard $(HOME)/.local/blood-ui/bin/ui-clang),)
    export BLOOD_CC ?= $(HOME)/.local/blood-ui/bin/ui-clang
  endif
endif

BIN      := $(or $(PATH_BIN),$(HOME)/hero/bin)
OSCHEMA  ?= ../blood_oschema
GEN_DEBUG := lib/ui_debug_api/oschemas ui_debug lib/ui_debug_api ui_debug_api
GEN_HTTP  := lib/webrpc/oschemas webrpc lib/webrpc webrpc http
FILTER   ?=
M        ?=

.PHONY: help build build-mcp build-window build-demo setup setup-check install-mcp mcp gen calls docgen-assets gen-check lint check test test-command-line test-window test-late test-mirror test-use test-new-window test-integration test-all manual push

help: ## Show this list
	@echo "blood_lib: $$(sed -n 's/^description *= *"\(.*\)"/\1/p' hero_repo.toml | head -1)"
	@awk 'BEGIN {FS = ":.*## "} \
	  /^##@ / {printf "\n%s\n", substr($$0, 5)} \
	  /^[a-z][a-z0-9-]*:.*## / {printf "  make %-19s %s\n", $$1, $$2}' $(MAKEFILE_LIST)
	@echo ""
	@echo "Options: FILTER=<test>  M='<message>'"

##@ Build
setup: ## Look whether Blood, the UI libraries and the tools are there, and install what is missing
	@scripts/setup.sh .

setup-check: ## Only look, and install nothing
	@scripts/setup.sh . check

build: ## The tools for windows, and the example. Libraries are built by who uses them
	@$(MAKE) --no-print-directory build-mcp
	@$(MAKE) --no-print-directory build-window

build-mcp: ## blood-ui-mcp, which lets Claude see and use windows
	@scripts/setup.sh . quiet
	@mkdir -p target
	@[ target/.fetched -nt package.lock ] || { $(BLOOD) pkg fetch && touch target/.fetched; }
	@$(BLOOD) build ui_mcp.main -o target/blood-ui-mcp

build-window: ## The example of a window that can be tested
	@scripts/hlab.sh window ui_debug_example.main target/ui-debug-example

build-demo:
	@mkdir -p target/bin
	@$(BLOOD) build --dev command_line_demo.main -o target/bin/test_command_line_demo

install-mcp: build-mcp
	@mkdir -p $(BIN)
	@cp target/blood-ui-mcp $(BIN)/blood-ui-mcp.new && mv $(BIN)/blood-ui-mcp.new $(BIN)/blood-ui-mcp

mcp: install-mcp ## Install blood-ui-mcp and give it to Claude Code: all its new sessions have the tools
	@claude mcp get blood_ui 2>/dev/null | grep -qF "$(BIN)/blood-ui-mcp" || { claude mcp remove --scope user blood_ui > /dev/null 2>&1; claude mcp add --scope user blood_ui -- $(BIN)/blood-ui-mcp; }
	@claude mcp get blood_ui | head -5

gen: ## Write the gen/ folders from their schemas, with the generator of ../blood_oschema
	@$(MAKE) --no-print-directory -C $(OSCHEMA) generator > /dev/null
	@$(OSCHEMA)/target/bin/oschema gen $(GEN_DEBUG)
	@$(OSCHEMA)/target/bin/oschema gen $(GEN_HTTP)

calls: ## The calls of docgen_live again, from ../hero_reflex, ../hero_forge_client and ../hero_system_sal
	@scripts/calls.py lib/docgen_live/gen/reflex.blood reflex hero_reflex/services/hero_reflex/oschemas hero_reflex define:flow_convert
	@scripts/calls.py lib/docgen_live/gen/forge_report.blood forge_report hero_forge_client/services/hero_forge_api/oschemas hero_forge_api_server report:report_md
	@scripts/calls.py lib/docgen_live/gen/git.blood sal_git hero_system_sal/services/hero_system_sal/oschemas hero_system_sal git:repo_clone,pull

docgen-assets: ## Pack the fonts, style sheets and scripts of books again, from ../hero_doc_generator_archive_2
	@scripts/pack_assets.py

gen-check: ## Fail when gen/ is not what the schemas say (after `make gen`)
	@$(OSCHEMA)/target/bin/oschema check $(GEN_DEBUG)
	@$(OSCHEMA)/target/bin/oschema check $(GEN_HTTP)

##@ Check and test
lint: ## What the linter says of our own code
	@out=$$(blood lint 2>&1 | grep -E "lint\[" | grep -vE "/gen/" || true); [ -z "$$out" ] || { echo "$$out"; exit 1; }

check: ## Types, and the unit tests. What must be good before a push
	@scripts/setup.sh . quiet
	@for l in $(notdir $(wildcard lib/*)); do grep -q "\"lib/$$l\"" workspace.blood || { echo "lib/$$l is not in the members of workspace.blood: nothing tests it" >&2; exit 1; }; done
	@$(BLOOD) --all-errors check
	@$(MAKE) --no-print-directory test

test: ## Unit tests: they need no running service
	@$(BLOOD) test $(if $(FILTER),-k "$(FILTER)")

test-command-line: build-demo ## The standard commands with a real program, under hero_proc and in screen
	@integration_test/command_line/run.sh

test-window: build ## The example, seen and used over blood-ui-mcp
	@python3 integration_test/window.py

test-late: build ## The same window, built to start without the window libraries
	@integration_test/late_link.sh

test-mirror: ## A folder made the same as another
	@integration_test/mirror.sh

test-use: ## How a repo gets its libraries: branch, commit, changes
	@integration_test/use.sh

test-new-window: build-mcp ## A new repo with a window: made, built and used
	@integration_test/new_window.sh

test-integration: ## All tests with real programs
	@# First build, one after the other, then test side by side.
	@$(MAKE) --no-print-directory build build-demo
	@integration_test/mirror.sh
	@integration_test/command_line/run.sh & a=$$!; python3 integration_test/window.py & b=$$!; \
	 integration_test/use.sh & c=$$!; integration_test/new_window.sh & d=$$!; \
	 r=0; for p in $$a $$b $$c $$d; do wait $$p || r=1; done; integration_test/late_link.sh || r=1; exit $$r

test-all: check test-integration ## All of the above

##@ Repo
manual: ## The manual, into ~/Downloads
	@hdocs build docs/blood_lib_manual

push: ## Commit EVERYTHING here and push it: make push M='why'
	@[ -n "$(M)" ] || { echo "say why: make push M='...'"; exit 1; }
	@lab repo push . -m "$(M)"
