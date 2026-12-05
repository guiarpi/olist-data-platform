# Running olist-data-platform locally

**Prerequisites:** Python 3.10+ and Git.

## 1. Clone and install

```bash
git clone https://github.com/guiarpi/olist-data-platform.git
cd olist-data-platform
make install                # creates .venv and installs requirements.txt
source .venv/bin/activate
```

## 2. Get the data — pick one

**Option A: committed sample (no account needed, ~1 minute).**
`data/sample/` holds 300 real orders plus every row that joins to them. CI runs on
this same sample.

```bash
make ingest-sample
```

**Option B: full dataset (~100k orders).** Download the
[Olist dataset from Kaggle](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)
and unzip all 8 CSVs into `data/raw/`. Either do it by hand, or use the Kaggle CLI
with an API token in `~/.kaggle/kaggle.json`:

```bash
kaggle datasets download -d olistbr/brazilian-ecommerce --unzip -p data/raw/
make ingest
```

Both options load the CSVs, untouched, into the `raw` schema of `data/olist.duckdb`.
Override the locations with `OLIST_RAW_DIR` and `OLIST_DB_PATH` if needed.

## 3. Build and test

```bash
make build                  # dbt build: runs every model and test in DAG order
```

Marts land in schema `main_marts` (dbt-duckdb prefixes the custom schema with `main_`):

```python
import duckdb
con = duckdb.connect("data/olist.duckdb", read_only=True)
con.sql("select count(*) from main_marts.mart_orders").show()
```

## 4. Browse lineage and docs

```bash
make dbt-docs               # opens http://localhost:8080
```

## Troubleshooting

- **`dbt: command not found`**: the venv isn't active. Run `source .venv/bin/activate`.
- **`Catalog Error: schema "marts" does not exist`**: query `main_marts.*`, not `marts.*`.
- **DuckDB "could not set lock"**: another process (a notebook or a BI tool) has the
  database open for writing. Close it, or open the file with `read_only=True`.
