.PHONY: check test lint
check:
	tools/check.sh
test:
	python3 -W error -m unittest discover -s tests -v
lint:
	ruff check bin/zere-theme bin/zere-stats tools tests
	python3 -I tools/qml_lint.py
