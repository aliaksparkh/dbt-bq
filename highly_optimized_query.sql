-- HIGHLY OPTIMIZED POSTGRESQL QUERY
-- Alternative version with additional performance optimizations for large datasets

-- Single-pass query with window functions and subqueries for better performance
WITH last_date AS (
  -- Use a more efficient way to get the last date
  SELECT transaction_date as max_date
  FROM transactions 
  WHERE transaction_status = 'Completed'
  ORDER BY transaction_date DESC 
  LIMIT 1
),
customer_metrics AS (
  SELECT 
    c.customer_id,
    c.first_name,
    c.last_name,
    c.email,
    c.registration_date,
    -- Calculate tenure directly in the main CTE
    COALESCE(
      EXTRACT(YEAR FROM AGE(ld.max_date, c.registration_date)) * 12 +
      EXTRACT(MONTH FROM AGE(ld.max_date, c.registration_date)), 0
    )::int AS tenure_months,
    ld.max_date
  FROM customers c
  CROSS JOIN last_date ld
  WHERE c.registration_date IS NOT NULL
),
account_aggregates AS (
  SELECT
    a.customer_id,
    COUNT(*) AS accounts_count,
    SUM(a.current_balance) AS total_current_balance
  FROM accounts a
  WHERE a.customer_id IN (SELECT customer_id FROM customer_metrics)  -- Filter early
  GROUP BY a.customer_id
),
transaction_aggregates AS (
  SELECT
    a.customer_id,
    AVG(ABS(t.amount)) AS avg_txn_30d
  FROM transactions t
  JOIN accounts a ON a.account_id = t.account_id
  JOIN customer_metrics cm ON cm.customer_id = a.customer_id  -- Join early to filter
  WHERE t.transaction_date >= (cm.max_date - INTERVAL '30 days')
    AND t.transaction_date <= cm.max_date
    AND t.transaction_status = 'Completed'
  GROUP BY a.customer_id
)
-- Final result set
SELECT
  cm.customer_id,
  cm.first_name,
  cm.last_name,
  cm.email,
  cm.registration_date,
  COALESCE(aa.accounts_count, 0) AS accounts_count,
  COALESCE(aa.total_current_balance, 0.00) AS total_current_balance,
  COALESCE(ta.avg_txn_30d, 0.00) AS avg_txn_30d,
  cm.tenure_months,
  cm.max_date AS reference_date
FROM customer_metrics cm
LEFT JOIN account_aggregates aa ON aa.customer_id = cm.customer_id
LEFT JOIN transaction_aggregates ta ON ta.customer_id = cm.customer_id
ORDER BY cm.customer_id;

-- PERFORMANCE MONITORING QUERY
-- Use this to check if the optimization is working:
/*
EXPLAIN (ANALYZE, BUFFERS, FORMAT TEXT) 
[YOUR QUERY HERE];
*/