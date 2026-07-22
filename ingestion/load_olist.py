"""
load_olist.py
-------------
Ingests the Olist CSV files from data/raw/ into DuckDB as the 'raw' schema.
Run this once before your first dbt run.

Usage:
    python ingestion/load_olist.py

Expects the following files in data/raw/:
    olist_orders_dataset.csv
    olist_order_items_dataset.csv
    olist_customers_dataset.csv
    olist_products_dataset.csv
    olist_sellers_dataset.csv
    olist_order_payments_dataset.csv
    olist_order_reviews_dataset.csv
    product_category_name_translation.csv
"""

import duckdb
import os

DB_PATH = os.environ.get("OLIST_DB_PATH", "data/olist.duckdb")
RAW_DIR = os.environ.get("OLIST_RAW_DIR", "data/raw")

TABLE_MAP = {
    "orders":         "olist_orders_dataset.csv",
    "order_items":    "olist_order_items_dataset.csv",
    "customers":      "olist_customers_dataset.csv",
    "products":       "olist_products_dataset.csv",
    "sellers":        "olist_sellers_dataset.csv",
    "order_payments": "olist_order_payments_dataset.csv",
    "order_reviews":  "olist_order_reviews_dataset.csv",
    "category_translation": "product_category_name_translation.csv",
}


def main():
    print(f"Connecting to DuckDB at: {DB_PATH}")
    con = duckdb.connect(DB_PATH)

    con.execute("CREATE SCHEMA IF NOT EXISTS raw")

    for table_name, filename in TABLE_MAP.items():
        filepath = os.path.join(RAW_DIR, filename)

        if not os.path.exists(filepath):
            print(f"  SKIP  {filename} — file not found")
            continue

        print(f"  LOAD  {filename} → raw.{table_name}")
        con.execute(f"""
            CREATE OR REPLACE TABLE raw.{table_name} AS
            SELECT * FROM read_csv_auto('{filepath}', header=True)
        """)

        row_count = con.execute(f"SELECT count(*) FROM raw.{table_name}").fetchone()[0]
        print(f"         {row_count:,} rows loaded")

    print("\nAll tables loaded. Run: cd dbt && dbt run")
    con.close()


if __name__ == "__main__":
    main()
