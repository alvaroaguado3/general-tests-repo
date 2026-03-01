.PHONY: help setup-python setup-r test-python test-r test clean lint format

help:
	@echo "Available commands:"
	@echo "  make setup-python    - Set up Python virtual environment"
	@echo "  make setup-r         - Set up R environment"
	@echo "  make test-python     - Run Python tests"
	@echo "  make test-r          - Run R tests"
	@echo "  make test            - Run all tests"
	@echo "  make lint            - Lint Python code"
	@echo "  make format          - Format Python code"
	@echo "  make clean           - Clean up generated files"

setup-python:
	python -m venv python/venv
	source python/venv/bin/activate && pip install -r requirements.txt
	@echo "Python environment set up. Activate with: source python/venv/bin/activate"

setup-r:
	@echo "Setting up R environment..."
	Rscript -e "renv::restore(project='r')"

test-python:
	pytest python/tests/ -v --cov=python/modules/

test-r:
	Rscript -e "devtools::test('r/')"

test: test-python test-r
	@echo "All tests completed!"

lint:
	flake8 python/ --exclude=venv
	pylint python/modules/ || true

format:
	black python/

clean:
	find . -type d -name __pycache__ -exec rm -r {} + 2>/dev/null || true
	find . -type d -name .pytest_cache -exec rm -r {} + 2>/dev/null || true
	find . -type d -name .Rhistory -delete
	rm -rf .coverage htmlcov/
	@echo "Cleaned up generated files"
