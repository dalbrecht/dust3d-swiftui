.PHONY: build test run run-editor format lint ci check-coverage check-qt-free check-app-bundle-rebuild check-build-support check-third-party-notices sync-standards

build:
	./script/swift.sh build

test:
	./script/swift.sh test --enable-code-coverage

run-editor:
	./script/build_and_run.sh --editor

run:
	./script/build_and_run.sh

format:
	xcrun swift-format format --in-place --recursive Sources Tests Package.swift

lint:
	xcrun swift-format lint --strict --recursive Sources Tests Package.swift
	@for script in script/*.sh; do bash -n "$$script"; done

check-qt-free:
	./script/check_qt_free.sh

check-coverage:
	./script/check_coverage.sh

check-app-bundle-rebuild:
	./script/check_app_bundle_rebuild.sh

check-third-party-notices:
	bash -c 'source script/build_paths.sh && python3 -B script/third_party_notices.py --check --core "$$DUST3D_BUILD_ROOT/build/checkouts/dust3d-core"'

check-build-support:
	python3 -B -m unittest discover -s Tests/BuildSupportTests

ci: lint check-build-support build check-third-party-notices test check-coverage check-qt-free check-app-bundle-rebuild

sync-standards:
	.standards/scripts/assemble-config.sh codex .standards/standards/shared/blocks .standards/standards/agents/codex/base-codex.md AGENTS.md lang-swift.md role-app.md
