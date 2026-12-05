# Makefile — olist-data-platform
# Run `make help` to see available commands

.PHONY: help install ingest ingest-sample build dbt-run dbt-test dbt-docs clean

PY ?= .venv/bin/python

help:
	@echo ""
	@echo "olist-data-platform — available commands"
	@echo "-----------------------------------------"
	@echo "  make install     Install Python dependencies into venv"
	@echo "  make ingest      Load full Kaggle CSVs (data/raw) into DuckDB"
	@echo "  make ingest-sample  Load the committed 300-order sample (data/sample)"
	@echo "  make build       dbt build: run all models and tests in DAG order"
	@echo "  make dbt-run     Run all dbt models"
	@echo "  make dbt-test    Run all dbt tests"
	@echo "  make dbt-docs    Build and serve dbt docs (opens browser)"
	@echo "  make clean       Remove compiled targets"
	@echo ""

install:
	python3 -m venv .venv
	.venv/bin/pip install --upgrade pip
	.venv/bin/pip install -r requirements.txt
	@echo "\nDone. Activate with: source .venv/bin/activate"

ingest:
	$(PY) ingestion/load_olist.py

ingest-sample:
	OLIST_RAW_DIR=data/sample $(PY) ingestion/load_olist.py

build:
	cd dbt && dbt build

dbt-run:
	cd dbt && dbt run

dbt-test:
	cd dbt && dbt test

dbt-docs:
	cd dbt && dbt docs generate && dbt docs serve

clean:
	cd dbt && dbt clean
