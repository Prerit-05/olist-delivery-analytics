\# Query Performance



I used `EXPLAIN (ANALYZE, BUFFERS)` in PostgreSQL to measure the effect of an index

on a date-range query against the fact table.



\## Test: January 2018 revenue



The query sums revenue for one month (about 8,200 of 112,650 rows):



&#x20;   SELECT SUM(price) FROM mart.fct\_order\_items

&#x20;   WHERE purchase\_date BETWEEN '2018-01-01' AND '2018-01-31';



| | No index | With B-tree index |

|---|---|---|

| Scan type | Seq Scan | Bitmap Heap Scan |

| Rows read and discarded | 104,442 | 0 |

| Buffers read | 3,328 | 2,946 |

| Query time | \~31 ms | \~6 ms |



The index:



&#x20;   CREATE INDEX idx\_fct\_purchase\_date ON mart.fct\_order\_items (purchase\_date);



\## What happened



Without an index, PostgreSQL scanned all 112,650 rows and discarded 104,442 of them.

With the index, it went straight to the matching rows, so the query was

roughly 5x faster in this test.



\## Notes and limitations



\- Measured on a local laptop with a warm cache (all buffers were served from memory).

\- Timings vary by a few milliseconds between runs; the values above are typical, not best-case.

\- The table is small, so the absolute gain is only milliseconds. The change from a full

&#x20; scan to an index scan is what matters, because it keeps working as data grows.

\- The index is created in `sql/04\_performance.sql`.

