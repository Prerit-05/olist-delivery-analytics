# Olist Delivery Analytics

**How do late deliveries affect customer satisfaction?** A PostgreSQL data warehouse
(staging layer + star schema) and SQL analysis of ~100k orders from the Olist
Brazilian e-commerce dataset.

## Headline finding

Orders delivered 8+ days late average a **1.70** review score, versus **4.29** for
on-time orders.

![Average review score by delivery delay](docs/review_by_delay.png)

## Business questions

1. How has monthly revenue grown?
2. Which states have the most late deliveries?
3. How much do late deliveries hurt review scores?
4. Which product categories earn the most each year?
5. Who are the customers, and how many come back?

## Tech stack

PostgreSQL 16 (CTEs, window functions, indexing, `EXPLAIN ANALYZE`) · Python
(`psycopg2`, loader script) · DBeaver · Git/GitHub

## Data model

The warehouse has three layers: `raw` (untouched CSV data, all text), `staging`
(typed and cleaned), and `mart` (star schema).

![Star schema](docs/er_diagram.png)

**Grain of the fact table:** one row per order item (`fct_order_items`), with
dimensions for customers, products, and dates.

## Key findings

### 1. Revenue grew fast in 2017 and plateaued in 2018
Monthly revenue from delivered orders grew from about 112k in January 2017 to about
650k by October, spiked to about 990k in November 2017 (consistent with a Black
Friday effect), and then held between roughly 830k and 980k through 2018.
Revenue = item price only (excluding freight), delivered orders only.

![Monthly revenue](docs/revenue_trend.png)

### 2. Late deliveries are concentrated in a few states
Among states with at least 100 delivered orders, Alagoas has the highest late rate
(23.9%, average delivery 24.5 days), followed by Maranhão (19.7%), Piauí (16.0%),
Ceará (15.3%), and Sergipe (15.2%). The best-performing state is Alagose at 23.9%.
Late. means delivered after the estimated date shown to the customer.

![Late delivery rate by state](docs/late_pct_by_state.png)

### 3. Lateness is strongly associated with bad reviews

| Delay | Orders | Avg review score |
|---|---|---|
| On time or early | 89,443 | 4.29 |
| 1-3 days late | 1,852 | 3.29 |
| 4-7 days late | 1,748 | 2.10 |
| 8+ days late | 2,781 | 1.70 |

About 6.7% of reviewed orders arrived late, but most of those were more than a week
late. This is an association, not proof of cause: late orders may also have other
problems.

### 4. Most customers never come back
Only 2,801 of 93,358 customers (3.0%) ordered more than once. About 22,000
high-spending customers (average spend about 234) have not ordered recently, which
makes them the biggest win-back opportunity.

| Segment | Customers | Avg spend |
|---|---|---|
| One-time low value | 46,222 | 47.12 |
| Recent big spender | 22,288 | 231.62 |
| At-risk big spender | 22,047 | 233.72 |
| Loyal high-value | 2,343 | 298.76 |
| Repeat buyer | 458 | 62.03 |

### Also: top categories
`health_beauty` rose from #3 in 2017 to #1 in 2018; `watches_gifts` was #2 in both
years (2018 covers January to August only).

## Performance tuning

A B-tree index on `purchase_date` changed the plan for a one-month revenue query
from a sequential scan to a bitmap index scan, and cut query time from about
32.7 ms to about 7.3 ms (median of 3 runs, `EXPLAIN (ANALYZE, BUFFERS)`, warm
cache). Details in [`docs/performance.md`](docs/performance.md).

## Data cleaning decisions

- **Duplicate reviews:** some orders have more than one review; I kept the latest per
  order using `ROW_NUMBER()`.
- **Empty timestamps:** blank values converted to `NULL` before casting.
- **Category names:** joined the English translation table; missing names fall back to
  the Portuguese name or `unknown`.
- **Customer identity:** `customer_id` changes with every order, so repeat-customer
  analysis uses `customer_unique_id`.
- **Raw layer is untouched:** every column is loaded as text, and typing happens in
  `staging`.

## How to run

1. Install PostgreSQL and create a database named `olist`.
2. Download the dataset from
   [Kaggle](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) and place
   these CSVs in `data/`: customers, orders, order_items, order_payments,
   order_reviews, products, and product_category_name_translation.
3. Copy `.env.example` to `.env` and set your password.
4. Install and run the loader:
   ```
   python -m venv .venv
   .venv\Scripts\Activate.ps1
   pip install -r requirements.txt
   python ingestion/load_raw.py
   ```
5. Run the SQL files in order: `sql/01_staging.sql`, `sql/02_star_schema.sql`, then
   `sql/03_analysis.sql` and `sql/04_performance.sql`.

## Limitations and next steps

- The sellers and geolocation tables are not loaded, so I can't say whether seller
  location explains the late deliveries by state.
- Lateness is compared with Olist's estimated delivery date, so it measures broken
  promises, not absolute speed.
- Next: add dbt for transformations and tests, Docker for reproducibility, and a
  dashboard.

## Acknowledgements and license

- **Dataset:** [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce),
  published on Kaggle under the
  [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/) license.
  The raw data files are not included in this repository; download them from Kaggle.
- **Changes made:** the data was loaded into PostgreSQL, cleaned, and aggregated
  (see `sql/`). Charts and result tables in this repository are derived from the dataset
  and are shared under the same CC BY-NC-SA 4.0 license, for non-commercial use.
- **Code:** the SQL and Python code in this repository is released under the MIT license (see `LICENSE`).

Built by Prerit Patil · https://www.linkedin.com/in/prerit-patil-7971aa349/
