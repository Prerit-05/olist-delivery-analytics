DROP INDEX IF EXISTS mart.idx_fct_purchase_date;

-- BEFORE: no index
EXPLAIN (ANALYZE, BUFFERS)
SELECT SUM(price) FROM mart.fct_order_items
WHERE purchase_date BETWEEN '2018-01-01' AND '2018-01-31';

CREATE INDEX idx_fct_purchase_date ON mart.fct_order_items (purchase_date);
ANALYZE mart.fct_order_items;

-- AFTER: with index
EXPLAIN (ANALYZE, BUFFERS)
SELECT SUM(price) FROM mart.fct_order_items
WHERE purchase_date BETWEEN '2018-01-01' AND '2018-01-31';