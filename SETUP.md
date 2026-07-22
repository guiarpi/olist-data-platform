# Project 1 Setup Guide
## olist-data-platform — dbt + DuckDB

**Time to first `dbt run`: ~25 minutes**
**Prerequisites: Python 3.10+, Git (both already on your Mac)**

---

## Step 1 — Create your project folder

Open Terminal and run:

```bash
# Put the project wherever you keep code — Desktop or ~/projects/ works fine
mkdir -p ~/projects/olist-data-platform
cd ~/projects/olist-data-platform

# Copy the scaffold files from your Career Development folder
cp -r "/Users/guilhermearpi/Documents/Claude/Projects/Career Development/olist-setup-scaffold/." .
```

---

## Step 2 — Set up Python virtual environment

```bash
python3 -m venv .venv
source .venv/bin/activate

pip install --upgrade pip
pip install -r requirements.txt
```

Verify dbt is installed:

```bash
dbt --version
# Should print: Core: 1.x.x  Plugins: duckdb: 1.x.x
```

---

## Step 3 — Download the Olist dataset from Kaggle

**Option A — Kaggle CLI (recommended)**

1. Go to https://www.kaggle.com/settings → API → Create New Token
   - This downloads `kaggle.json` to your Downloads folder
2. Move it to the right place:
   ```bash
   mkdir -p ~/.kaggle
   mv ~/Downloads/kaggle.json ~/.kaggle/
   chmod 600 ~/.kaggle/kaggle.json
   ```
3. Download the dataset:
   ```bash
   kaggle datasets download -d olistbr/brazilian-ecommerce --unzip -p data/raw/
   ```

**Option B — Manual download**

1. Go to https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce
2. Click Download (top right) — downloads a zip
3. Unzip and move all CSV files into `data/raw/`

Confirm you have these files in `data/raw/`:
```
olist_orders_dataset.csv
olist_order_items_dataset.csv
olist_customers_dataset.csv
olist_products_dataset.csv
olist_sellers_dataset.csv
olist_order_payments_dataset.csv
olist_order_reviews_dataset.csv
product_category_name_translation.csv
```

---

## Step 4 — Load CSVs into DuckDB

```bash
# From the project root (with .venv active)
python ingestion/load_olist.py
```

Expected output:
```
Connecting to DuckDB at: data/olist.duckdb
  LOAD  olist_orders_dataset.csv → raw.orders
         99,441 rows loaded
  LOAD  olist_order_items_dataset.csv → raw.order_items
         112,650 rows loaded
  ...
All tables loaded. Run: cd dbt && dbt run
```

---

## Step 5 — Run dbt

```bash
cd dbt
dbt run
```

On first run, dbt will:
1. Connect to your DuckDB file
2. Build all staging views
3. Build intermediate ephemeral models
4. Materialise the three mart tables

Expected output:
```
Running with dbt=1.x.x
Found 10 models, 20 tests, 0 snapshots

Concurrency: 4 threads

1 of 10 START sql view model staging.stg_orders ...................... [RUN]
1 of 10 OK created sql view model staging.stg_orders ................. [OK]
...
10 of 10 OK created sql table model marts.mart_customer_segments ..... [OK]

Finished running 10 models in 3.2s.
Completed successfully.
```

---

## Step 6 — Run dbt tests

```bash
dbt test
```

All tests should pass. If any fail, they'll tell you exactly which column and which row is the problem — good practice for debugging real data quality issues.

---

## Step 7 — View the data lineage docs (the portfolio magic)

```bash
dbt docs generate
dbt docs serve
```

This opens a browser at `http://localhost:8080` with:
- Full data lineage graph (source → staging → intermediate → marts)
- Every model documented
- Every test listed

**Screenshot this for your CV, README, and LinkedIn.**

---

## Step 8 — Query your marts

Open a Python shell or Jupyter notebook:

```python
import duckdb

con = duckdb.connect("data/olist.duckdb")

# Check the marts are there
con.execute("SHOW TABLES").df()

# Sample queries
con.execute("SELECT * FROM marts.mart_orders LIMIT 10").df()
con.execute("SELECT customer_segment, count(*) FROM marts.mart_customer_segments GROUP BY 1").df()
con.execute("SELECT revenue_tier, count(*), avg(avg_review_score) FROM marts.mart_seller_performance GROUP BY 1").df()
```

---

## Step 9 — Push to GitHub

```bash
# Back in project root
git init
git add .
git commit -m "feat: initial dbt + DuckDB pipeline with Olist dataset"

# Create a new public repo on github.com/guiarpi called olist-data-platform
# Then:
git remote add origin https://github.com/guiarpi/olist-data-platform.git
git branch -M main
git push -u origin main
```

**Important:** Add `data/` to your `.gitignore` — don't commit the database or CSVs. The ingestion script + GitHub Actions prove reproducibility.

---

## What to add to .gitignore

```
# .gitignore
.venv/
data/raw/
data/*.duckdb
dbt/target/
dbt/dbt_packages/
__pycache__/
*.pyc
.DS_Store
```

---

## Next steps after first `dbt run`

Once you've got this running, come back and we'll tackle:
1. Writing 3–4 analytical SQL queries on top of the marts (for the Business Analysis project)
2. Adding the data dictionary and governance docs (Project 2)
3. Building a Power BI / Tableau dashboard on top of `mart_orders`

---

## Troubleshooting

**`dbt: command not found`** → your venv isn't active. Run `source .venv/bin/activate` first.

**`profiles.yml not found`** → dbt looks for profiles.yml in `~/.dbt/` by default. Either copy it there or run dbt from within the `dbt/` folder (which is what the Makefile does).

**DuckDB version conflict** → run `pip install --upgrade dbt-duckdb duckdb` to get the latest compatible pair.

**Kaggle download fails** → ensure `kaggle.json` is at `~/.kaggle/kaggle.json` with `chmod 600`.
