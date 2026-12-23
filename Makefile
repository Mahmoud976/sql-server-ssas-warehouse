PY ?= python3

.PHONY: demo  help verify test clean

help:
	@echo "make verify - parse every T-SQL file and run the views against the sample"
	@echo "make test   - the same checks through pytest"
	@echo "make clean  - remove generated artefacts"

verify:
	$(PY) verify/check_sql.py

test:
	$(PY) -m pytest

demo:
	$(PY) scripts/build_demo.py

clean:
	rm -rf .pytest_cache verify/__pycache__
