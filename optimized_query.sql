-- OPTIMIZED POSTGRESQL QUERY
-- This query finds the last available date in the database and uses it for calculations
-- Performance optimizations included

-- First, find the last available date in the database
WITH last_date AS (
  SELECT MAX(transaction_date) as max_date
  FROM transactions
),
-- CTE for finding aggregations by accounts table
accounts_data AS (
  SELECT
    a.customer_id,
    COUNT(*) AS accounts_count, 
    SUM(a.current_balance) AS total_current_balance
  FROM accounts a
  GROUP BY a.customer_id
),
-- Optimized transactions data with dynamic date
transactions_data AS (
  SELECT
    a.customer_id,
    AVG(ABS(t.amount)) AS avg_txn_30d
  FROM transactions t
  JOIN accounts a ON a.account_id = t.account_id
  CROSS JOIN last_date ld
  WHERE t.transaction_date >= (ld.max_date - INTERVAL '30 days')
    AND t.transaction_date <= ld.max_date  -- Ensure we don't go beyond the last date
    AND t.transaction_status = 'Completed'
  GROUP BY a.customer_id
),
-- Optimized tenure calculation with dynamic date
tenure AS (
  SELECT
    c.customer_id,
    COALESCE(
      EXTRACT(YEAR FROM AGE(ld.max_date, c.registration_date)) * 12 +
      EXTRACT(MONTH FROM AGE(ld.max_date, c.registration_date)), 0
    )::int AS tenure_months
  FROM customers c
  CROSS JOIN last_date ld
  WHERE c.registration_date IS NOT NULL  -- Filter out null registration dates
)
-- Main query with optimized structure
SELECT
  c.customer_id,
  c.first_name,
  c.last_name,
  c.email,
  c.registration_date,
  COALESCE(ad.accounts_count, 0) AS accounts_count,
  COALESCE(ad.total_current_balance, 0.00) AS total_current_balance,
  COALESCE(td.avg_txn_30d, 0.00) AS avg_txn_30d,
  COALESCE(te.tenure_months, 0) AS tenure_months,
  ld.max_date AS reference_date  -- Include reference date for transparency
FROM customers c
CROSS JOIN last_date ld
LEFT JOIN accounts_data ad ON ad.customer_id = c.customer_id
LEFT JOIN transactions_data td ON td.customer_id = c.customer_id
LEFT JOIN tenure te ON te.customer_id = c.customer_id
ORDER BY c.customer_id;

-- RECOMMENDED INDEXES for optimal performance:
/*
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_transactions_date_status_account 
ON transactions (transaction_date DESC, transaction_status, account_id) 
WHERE transaction_status = 'Completed';

CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_accounts_customer_balance 
ON accounts (customer_id, current_balance);

CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_customers_registration 
ON customers (customer_id, registration_date) 
WHERE registration_date IS NOT NULL;

-- Composite index for transactions join
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_transactions_account_date 
ON transactions (account_id, transaction_date DESC) 
WHERE transaction_status = 'Completed';
*/