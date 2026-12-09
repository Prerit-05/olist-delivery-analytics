import csv
import os
from pathlib import Path

import psycopg2
from dotenv import load_dotenv

load_dotenv()

DATA_DIR = Path(__file__).resolve().parent.parent / "data"

FILES = {
    "customers": "olist_customers_dataset.csv",
    "orders": "olist_orders_dataset.csv",
    "order_items": "olist_order_items_dataset.csv",
    "order_payments": "olist_order_payments_dataset.csv",
    "order_reviews": "olist_order_reviews_dataset.csv",
    "products": "olist_products_dataset.csv",
    "category_translation": "product_category_name_translation.csv",
}


def main():
    conn = psycopg2.connect(
        host="localhost",
        port=os.getenv("POSTGRES_PORT", "5432"),
        dbname=os.getenv("POSTGRES_DB"),
        user=os.getenv("POSTGRES_USER"),
        password=os.getenv("POSTGRES_PASSWORD"),
    )
    cur = conn.cursor()
    cur.execute("CREATE SCHEMA IF NOT EXISTS raw;")

    for table, filename in FILES.items():
        path = DATA_DIR / filename

        # Raw layer: every column as TEXT, untouched.
        with open(path, newline="", encoding="utf-8-sig") as f:
            header = next(csv.reader(f))
        columns = ", ".join(f'"{col}" TEXT' for col in header)

        cur.execute(f"DROP TABLE IF EXISTS raw.{table};")
        cur.execute(f"CREATE TABLE raw.{table} ({columns});")

        with open(path, encoding="utf-8-sig") as f:
            cur.copy_expert(
                f"COPY raw.{table} FROM STDIN WITH (FORMAT csv, HEADER true)", f
            )

        cur.execute(f"SELECT COUNT(*) FROM raw.{table};")
        print(f"raw.{table}: {cur.fetchone()[0]} rows loaded")

    conn.commit()
    cur.close()
    conn.close()


if __name__ == "__main__":
    main()