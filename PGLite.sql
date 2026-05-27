-- ============================================================
-- FRAUD TRANSACTION ANALYSIS
-- Dataset: Financial transactions with fraud labels
-- ============================================================


-- ============================================================
-- SECTION 1: TABLE SETUP
-- ============================================================

CREATE TABLE transactions (
    step            INT,
    type            VARCHAR(20),
    amount          DECIMAL(15,2),
    nameOrig        VARCHAR(20),
    oldbalanceOrg   DECIMAL(15,2),
    newbalanceOrig  DECIMAL(15,2),
    nameDest        VARCHAR(20),
    oldbalanceDest  DECIMAL(15,2),
    newbalanceDest  DECIMAL(15,2),
    isFraud         INT,
    isFlaggedFraud  INT
);

INSERT INTO transactions VALUES
(1,'PAYMENT',500.00,'C10001',1000.00,500.00,'M20001',0.00,0.00,0,0),
(1,'TRANSFER',2000.00,'C10002',2000.00,0.00,'C30001',0.00,0.00,1,0),
(1,'CASH_OUT',1500.00,'C10003',1500.00,0.00,'C30002',5000.00,6500.00,1,0),
(1,'DEBIT',200.00,'C10004',1200.00,1000.00,'C30003',300.00,500.00,0,0),
(1,'PAYMENT',300.00,'C10005',800.00,500.00,'M20002',0.00,0.00,0,0),
(2,'TRANSFER',5000.00,'C10006',5000.00,0.00,'C30004',10000.00,15000.00,1,0),
(2,'CASH_OUT',2500.00,'C10007',2500.00,0.00,'C30005',7000.00,9500.00,1,0),
(2,'PAYMENT',1200.00,'C10008',3000.00,1800.00,'M20003',0.00,0.00,0,0),
(2,'DEBIT',100.00,'C10009',600.00,500.00,'C30006',200.00,300.00,0,0),
(2,'TRANSFER',7000.00,'C10010',7000.00,0.00,'C30007',4000.00,11000.00,1,0);


-- ============================================================
-- SECTION 2: DATA EXPLORATION
-- Get familiar with what we are working with
-- ============================================================

-- Preview all records
SELECT * 
FROM transactions;

-- What transaction types exist?
SELECT DISTINCT type
FROM transactions;

-- How many transactions per type?
SELECT 
    type,
    COUNT(*) AS transaction_count
FROM transactions
GROUP BY type;


-- ============================================================
-- SECTION 3: FRAUD OVERVIEW
-- How much fraud is in this dataset?
-- ============================================================

-- How many fraudulent transactions per type?
SELECT 
    type, 
    COUNT(*) AS fraud_count
FROM transactions
WHERE isFraud = 1
GROUP BY type;

-- Fraud rate (%) per transaction type
SELECT 
    type,
    COUNT(*) AS total_transactions,
    SUM(CASE WHEN isFraud = 1 THEN 1 ELSE 0 END) AS fraud_transactions,
    ROUND(
        SUM(CASE WHEN isFraud = 1 THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 
    2) AS fraud_rate_percent
FROM transactions
GROUP BY type;

-- Total amount lost to fraud
SELECT 
    SUM(amount) AS total_fraud_loss
FROM transactions
WHERE isFraud = 1;

-- Average fraudulent transaction amount
SELECT 
    ROUND(AVG(amount), 2) AS average_fraud_amount
FROM transactions
WHERE isFraud = 1;

-- Fraud volume per time step
SELECT 
    step,
    COUNT(*) AS fraud_transactions
FROM transactions
WHERE isFraud = 1
GROUP BY step
ORDER BY step;


-- ============================================================
-- SECTION 4: FRAUD DEEP DIVE
-- Dig into the details of how fraud is happening
-- ============================================================

-- Largest fraudulent transactions (who lost the most?)
SELECT 
    type, 
    amount, 
    nameOrig,
    isFlaggedFraud
FROM transactions 
WHERE isFraud = 1
ORDER BY amount DESC;

-- Accounts that emptied to zero after a transaction (strong fraud signal)
SELECT 
    type,
    amount,
    nameOrig,
    oldbalanceOrg,
    newbalanceOrig
FROM transactions
WHERE newbalanceOrig = 0;

-- Balance inconsistency check: flags where the math does not add up
SELECT
    nameOrig,
    type,
    amount,
    oldbalanceOrg,
    newbalanceOrig,
    ROUND(oldbalanceOrg - amount, 2) AS expected_new_balance,
    CASE
        WHEN ROUND(oldbalanceOrg - amount, 2) <> newbalanceOrig THEN 'SUSPICIOUS'
        ELSE 'NORMAL'
    END AS balance_flag
FROM transactions
WHERE type IN ('TRANSFER', 'CASH_OUT');

-- Which destination accounts received the most fraud money?
SELECT
    nameDest,
    COUNT(*) AS times_received,
    SUM(amount) AS total_received
FROM transactions
WHERE isFraud = 1
GROUP BY nameDest
ORDER BY total_received DESC;


-- ============================================================
-- SECTION 5: RISK CLASSIFICATION
-- Assign risk levels based on transaction amount
-- ============================================================

SELECT 
    nameOrig,
    type,
    amount,
    CASE
        WHEN amount >= 5000 THEN 'HIGH RISK'
        WHEN amount >= 2000 THEN 'MEDIUM RISK'
        ELSE 'LOW RISK'
    END AS risk_level
FROM transactions
ORDER BY amount DESC;


-- ============================================================
-- SECTION 6: ADVANCED ANALYSIS
-- Window functions and CTEs
-- ============================================================

-- Rank fraudulent transactions by amount and show running total loss
SELECT
    step,
    nameOrig,
    type,
    amount,
    RANK() OVER (ORDER BY amount DESC) AS fraud_rank,
    ROUND(SUM(amount) OVER (ORDER BY step, amount DESC), 2) AS running_fraud_total
FROM transactions
WHERE isFraud = 1;

-- Fraud breakdown by type: count and percentage share of total fraud
WITH fraud_by_type AS (
    SELECT
        type,
        COUNT(*) AS fraud_count,
        SUM(amount) AS fraud_amount
    FROM transactions
    WHERE isFraud = 1
    GROUP BY type
),
totals AS (
    SELECT
        SUM(fraud_count) AS total_fraud_count,
        SUM(fraud_amount) AS total_fraud_amount
    FROM fraud_by_type
)
SELECT
    f.type,
    f.fraud_count,
    f.fraud_amount,
    ROUND(f.fraud_count * 100.0 / t.total_fraud_count, 2) AS pct_of_fraud_count,
    ROUND(f.fraud_amount * 100.0 / t.total_fraud_amount, 2) AS pct_of_fraud_value
FROM fraud_by_type f
CROSS JOIN totals t
ORDER BY f.fraud_amount DESC;


-- ============================================================
-- SECTION 7: VIEW
-- Save fraud transactions as a reusable view
-- ============================================================

CREATE VIEW fraud_transactions AS
SELECT *
FROM transactions
WHERE isFraud = 1;

-- Query the view
SELECT * FROM fraud_transactions; 