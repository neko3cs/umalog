SHELL := /bin/bash

SWIFT_SOURCES := src/umalog src/umalogTests src/umalogUITests
SIMULATOR := iPhone 18 Pro
IOS_VERSION := 27.0
IOS_RUNTIME := com.apple.CoreSimulator.SimRuntime.iOS-$(subst .,-,$(IOS_VERSION))
XCODE_FLAGS := -project src/umalog.xcodeproj -scheme umalog \
	-destination 'platform=iOS Simulator,name=$(SIMULATOR),OS=$(IOS_VERSION)' \
	-onlyUsePackageVersionsFromResolvedFile
RESULTS_ROOT := build/quality
LOCKFILE := src/umalog.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved
OPTIONAL_CHECKS := asan tsan audit
EXTRA ?=
# CI installs the same versions (.github/workflows/ios-quality.yml); change both together.
SWIFTFORMAT_VERSION := 0.64.8
SWIFTLINT_VERSION := 0.63.3
# Extra options for format-check and lint, such as the reporter CI uses.
LINT_FLAGS ?=

# $(1): tool name, $(2): command that prints its version, $(3): required version
define check-version
@actual=$$($(2) 2>/dev/null) || actual='なし'; \
if [[ "$$actual" != "$(3)" ]]; then \
	printf '%s が必要です（検出した版: %s）。CI と同じ版をインストールしてください。\n' "$(1) $(3)" "$$actual" >&2; \
	exit 1; \
fi
endef

define simulator-filter
[.devices[$$runtime][]? | select(.name == $$name)]
| if length == 1 then .[0] else error("Expected exactly one \($$name) in \($$runtime)") end
endef

define summary-filter
.result == "Passed" and (.totalTestCount | type == "number" and . > 0)
  and .failedTests == 0 and .skippedTests == 0
endef

define coverage-filter
[.targets[] | select(.name == "umalog.app")]
| if length == 1 then .[0] else error("Expected exactly one umalog.app coverage target") end
| [.files[] | select(.path | contains("/src/umalog/Views/") | not)]
| {covered: (map(.coveredLines) | add), executable: (map(.executableLines) | add)}
| if ([.covered, .executable] | all(type == "number" and floor == .))
  and .executable > 0 and .covered >= 0 and .covered <= .executable
  then . else error("Invalid coverage line counts") end
| "umalog.app coverage excluding Views/: \(.covered)/\(.executable) (\(.covered / .executable * 100)%), minimum 85%" as $$summary
| if .covered * 100 >= .executable * 85 then $$summary else error($$summary) end
endef

define audit-filter
def package($$url; $$version):
  {url: ($$url | sub("^https?://"; "") | sub("[.]git$$"; "")), version: $$version};
$$lock[0] as $$lockfile
| [$$lockfile.pins[] | package(.location; .state.version)] as $$pins
| [$$scan[0].results[].packages[] | .package | package(.name; .version)] as $$scanned
| if $$lockfile.version == 3 and ($$pins | length > 0)
  and ($$pins | all(.version | type == "string" and length > 0))
  and ($$pins | sort) == ($$scanned | sort) then "Matched \($$pins | length) SwiftPM pins"
  else error("OSV results do not match versioned SwiftPM pins: \($$pins) vs \($$scanned)") end
endef

.PHONY: help quality format format-check lint simulator build test-unit test-ui asan tsan audit

help:
	@printf '%s\n' \
		'make quality                          整形チェック → Lint → ユニットテスト・カバレッジ → UI テスト' \
		'make quality EXTRA="asan tsan audit"  通常のゲートに指定した検査を追加' \
		'make format                           SwiftFormat で整形' \
		'make build                            Simulator 向けビルド' \
		'make format-check / lint / test-unit / test-ui / asan / tsan / audit  個別に実行'

# Separate recursive calls keep the order and stop on the first failure even with -j.
quality:
	$(if $(filter-out $(OPTIONAL_CHECKS),$(EXTRA)),$(error EXTRA must contain only: $(OPTIONAL_CHECKS)))
	+"$(MAKE)" format-check
	+"$(MAKE)" lint
	+"$(MAKE)" test-unit
	+"$(MAKE)" test-ui
	$(if $(filter asan,$(EXTRA)),+"$(MAKE)" asan)
	$(if $(filter tsan,$(EXTRA)),+"$(MAKE)" tsan)
	$(if $(filter audit,$(EXTRA)),+"$(MAKE)" audit)

format:
	swiftformat $(SWIFT_SOURCES) --swiftversion 6.2

format-check:
	$(call check-version,SwiftFormat,swiftformat --version,$(SWIFTFORMAT_VERSION))
	swiftformat $(SWIFT_SOURCES) --swiftversion 6.2 --lint $(LINT_FLAGS)

lint:
	$(call check-version,SwiftLint,swiftlint version,$(SWIFTLINT_VERSION))
	swiftlint lint --config .swiftlint.yml --strict $(LINT_FLAGS)

simulator:
	@set -eo pipefail; \
	device=$$(xcrun simctl list devices available --json | jq -ce \
		--arg runtime "$(IOS_RUNTIME)" --arg name "$(SIMULATOR)" \
		'$(strip $(simulator-filter))'); \
	device_id=$$(jq -er '.udid' <<< "$$device"); \
	state=$$(jq -er '.state' <<< "$$device"); \
	if [[ "$$state" != Booted ]]; then \
		xcrun simctl boot "$$device_id"; \
	fi; \
	xcrun simctl bootstatus "$$device_id" -b

build:
	xcodebuild build $(XCODE_FLAGS)

# A fresh directory keeps the log and bundle from every attempt and lets Xcode
# create a new xcresult on rerun. Fail on xcodebuild errors even when tee succeeds.
define run-tests
set -eo pipefail; \
mkdir -p "$(RESULTS_ROOT)"; \
results=$$(mktemp -d "$(RESULTS_ROOT)/$(1).XXXXXXXX"); \
printf 'Results: %s\n' "$$results"; \
xcodebuild test $(XCODE_FLAGS) $(2) -resultBundlePath "$$results/tests.xcresult" \
	2>&1 | tee "$$results/tests.log"; \
xcrun xcresulttool get test-results summary --path "$$results/tests.xcresult" \
	> "$$results/summary.json"; \
jq -e '$(strip $(summary-filter))' "$$results/summary.json";
endef

test-unit: simulator
	@$(call run-tests,unit,-only-testing:umalogTests -enableCodeCoverage YES) \
	xcrun xccov view --report --json "$$results/tests.xcresult" > "$$results/coverage.json"; \
	jq -er '$(strip $(coverage-filter))' \
		"$$results/coverage.json"

test-ui: simulator
	@$(call run-tests,ui,-only-testing:umalogUITests -parallel-testing-worker-count 5)

define check-sanitizer
otool -L "$$results/derived/Build/Products/Debug-iphonesimulator/umalog.app/umalog.debug.dylib" \
	> "$$results/libraries.log"; \
grep -F 'clang_rt.$(1)' "$$results/libraries.log"; \
jq -e '.runtimeWarnings == []' "$$results/summary.json"; \
if grep -nE '(AddressSanitizer|ThreadSanitizer):|SUMMARY:|AddressSanitizer CHECK failed' "$$results/tests.log"; then \
	printf '%s\n' 'Sanitizer report found' >&2; exit 1; \
else \
	[[ $$? -eq 1 ]]; \
fi
endef

asan: simulator
	@$(call run-tests,asan,-only-testing:umalogTests -enableAddressSanitizer YES -enableThreadSanitizer NO -derivedDataPath "$$results/derived") \
	$(call check-sanitizer,asan)

tsan: simulator
	@$(call run-tests,tsan,-only-testing:umalogTests -enableAddressSanitizer NO -enableThreadSanitizer YES -derivedDataPath "$$results/derived") \
	$(call check-sanitizer,tsan)

audit:
	@set -eo pipefail; \
	lockfiles=$$(find . \( -path './.git' -o -path './build' \) -prune -o -name Package.resolved -print); \
	if [[ "$$lockfiles" != './$(LOCKFILE)' ]]; then \
		printf 'Expected only %s, found:\n%s\n' '$(LOCKFILE)' "$$lockfiles" >&2; exit 1; \
	fi; \
	mkdir -p "$(RESULTS_ROOT)"; \
	results=$$(mktemp -d "$(RESULTS_ROOT)/audit.XXXXXXXX"); \
	printf 'Results: %s\n' "$$results"; \
	osv-scanner --version; \
	status=0; \
	osv-scanner scan source --x-plugins=swift/packageresolved --lockfile="$(LOCKFILE)" \
		--all-packages --format=json --output-file="$$results/audit.json" \
		2> "$$results/audit.log" || status=$$?; \
	if [[ $$status -ne 0 && $$status -ne 1 ]]; then \
		cat "$$results/audit.log" >&2; exit "$$status"; \
	fi; \
	jq -ern --slurpfile lock "$(LOCKFILE)" --slurpfile scan "$$results/audit.json" \
		'$(strip $(audit-filter))'; \
	jq -r '.results[].packages[] | "\(.package.name) \(.package.version) vulns=\(.vulnerabilities | length)"' \
		"$$results/audit.json"; \
	if [[ $$status -eq 1 ]]; then \
		printf '%s\n' 'Review the reported vulnerabilities in audit.json.' >&2; \
	fi; \
	exit "$$status"
