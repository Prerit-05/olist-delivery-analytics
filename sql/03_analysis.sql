-- Query 1
WITH monthly AS (
    SELECT DATE_TRUNC('month', purchase_date)::date AS month,
           SUM(price) AS revenue
    FROM mart.fct_order_items
    WHERE order_status = 'delivered'
    GROUP BY 1
)
SELECT
    month,
    revenue,
    SUM(revenue) OVER (ORDER BY month) AS running_revenue,
    ROUND(100.0 * (revenue - LAG(revenue) OVER (ORDER BY month))
          / NULLIF(LAG(revenue) OVER (ORDER BY month), 0), 1) AS mom_growth_pct
FROM monthly
WHERE month >= '2017-01-01'
ORDER BY month
-- INSIGHT: Monthly delivered-order revenue grew from about 112k in Jan 2017
-- to about 480k by Jul 2017. Early month-over-month growth (+109%, +53%) is
-- inflated by a very small starting base; after Apr 2017 growth settles into
-- a noisy upward trend. Revenue counts item price only (no freight), on
-- delivered orders only.

-- Query 2
    WITH delivered AS (
    SELECT order_id, customer_id,
           MAX(is_late)       AS is_late,
           MAX(delivery_days) AS delivery_days
    FROM mart.fct_order_items
    WHERE order_status = 'delivered' AND delivered_at IS NOT NULL
    GROUP BY order_id, customer_id
)
SELECT
    c.state,
    COUNT(*)                                    AS orders,
    ROUND(100.0 * SUM(d.is_late) / COUNT(*), 1) AS late_pct,
    ROUND(AVG(d.delivery_days), 1)              AS avg_delivery_days
FROM delivered d
JOIN mart.dim_customers c ON c.customer_id = d.customer_id
GROUP BY c.state
HAVING COUNT(*) >= 100
ORDER BY late_pct DESC;
-- INSIGHT: Late-delivery rates vary widely by state. Alagoas is worst at
-- 23.9% late (24.5 avg delivery days). States with <100 orders are excluded
-- because small samples give unreliable rates. "Late" = delivered after the
-- estimated delivery date.

-- Query 3
WITH delivered AS (
    SELECT order_id,
           MAX(days_late)    AS days_late,
           MAX(review_score) AS review_score
    FROM mart.fct_order_items
    WHERE order_status = 'delivered' AND delivered_at IS NOT NULL
    GROUP BY order_id
)
SELECT
    CASE
        WHEN days_late <= 0 THEN '1. On time or early'
        WHEN days_late <= 3 THEN '2. 1-3 days late'
        WHEN days_late <= 7 THEN '3. 4-7 days late'
        ELSE '4. 8+ days late'
    END AS delay_bucket,
    COUNT(*)                    AS orders,
    ROUND(AVG(review_score), 2) AS avg_review_score
FROM delivered
WHERE review_score IS NOT NULL
GROUP BY 1
ORDER BY 1;
-- INSIGHT: Review scores fall steadily with delivery delay: 4.29 (on time),
-- 3.29 (1-3 days late), 2.10 (4-7 days), 1.70 (8+ days). Late orders are
-- ~6.7% of reviewed orders, and most are 8+ days late. Association only;
-- buckets use date-level days_late, so same-day timestamp lateness falls in
-- "on time".

-- Query 4
WITH cat_rev AS (
    SELECT d.year, p.category, SUM(f.price) AS revenue
    FROM mart.fct_order_items f
    JOIN mart.dim_products p ON p.product_id = f.product_id
    JOIN mart.dim_date d     ON d.date_key = f.purchase_date
    WHERE f.order_status = 'delivered'
    GROUP BY d.year, p.category
),
ranked AS (
    SELECT *, RANK() OVER (PARTITION BY year ORDER BY revenue DESC) AS rnk
    FROM cat_rev
)
SELECT year, rnk, category, revenue
FROM ranked
WHERE rnk <= 5 AND year IN (2017, 2018)
ORDER BY year, rnk;

-- INSIGHT: health_beauty moved from #3 (2017, ~474k) to #1 (2018, ~756k);
-- watches_gifts stayed #2 in both years. NOTE: 2018 covers Jan-Aug only.
-- Revenue = item price, delivered orders only.

-- Query 5
WITH orders AS (
    SELECT f.order_id, c.customer_unique_id,
           MIN(f.purchase_date) AS purchase_date,
           SUM(f.price)         AS revenue
    FROM mart.fct_order_items f
    JOIN mart.dim_customers c ON c.customer_id = f.customer_id
    WHERE f.order_status = 'delivered'
    GROUP BY f.order_id, c.customer_unique_id
),
rfm AS (
    SELECT customer_unique_id,
           (SELECT MAX(purchase_date) FROM orders) - MAX(purchase_date) AS recency_days,
           COUNT(*)     AS frequency,
           SUM(revenue) AS monetary
    FROM orders
    GROUP BY customer_unique_id
),
scored AS (
    SELECT *,
           NTILE(4) OVER (ORDER BY recency_days DESC) AS r_score,  -- 4 = most recent
           NTILE(4) OVER (ORDER BY monetary)          AS m_score   -- 4 = highest spend
    FROM rfm
)
SELECT
    CASE
        WHEN frequency >= 2 AND m_score >= 3 THEN 'Loyal high-value'
        WHEN frequency >= 2                  THEN 'Repeat buyer'
        WHEN r_score >= 3 AND m_score >= 3   THEN 'Recent big spender'
        WHEN r_score <= 2 AND m_score >= 3   THEN 'At-risk big spender'
        ELSE 'One-time low value'
    END AS segment,
    COUNT(*)                AS customers,
    ROUND(AVG(monetary), 2) AS avg_spend
FROM scored
GROUP BY 1
ORDER BY customers DESC;

-- INSIGHT: Only 2,801 of 93,358 customers (3.0%) ordered more than once.
-- ~22k "at-risk big spenders" (avg spend ~234) are the main win-back target.
-- Customers keyed on customer_unique_id; "big spender" = top half by spend;
-- recency measured from the dataset's last order date.
