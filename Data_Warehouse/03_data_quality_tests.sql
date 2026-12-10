-- 03_data_quality_tests.sql
-- Proves the star schema is complete and correct. Every test should say PASS.

SELECT 'Row count matches source' AS test_name,
       CASE WHEN (SELECT COUNT(*) FROM dbo.fact_payment)
               = (SELECT COUNT(*) FROM fraud_lakehouse.dbo.gold_features)
            THEN 'PASS' ELSE 'FAIL' END AS result

UNION ALL
SELECT 'Payment IDs are unique',
       CASE WHEN (SELECT COUNT(*) FROM dbo.fact_payment)
               = (SELECT COUNT(DISTINCT payment_id) FROM dbo.fact_payment)
            THEN 'PASS' ELSE 'FAIL' END

UNION ALL
SELECT 'Total amount matches source',
       CASE WHEN ABS((SELECT SUM(amount_usd) FROM dbo.fact_payment)
                   - (SELECT SUM(TransactionAmt) FROM fraud_lakehouse.dbo.gold_features)) < 1
            THEN 'PASS' ELSE 'FAIL' END

UNION ALL
SELECT 'Fraud count matches source',
       CASE WHEN (SELECT SUM(is_fraud) FROM dbo.fact_payment)
               = (SELECT SUM(isFraud) FROM fraud_lakehouse.dbo.gold_features)
            THEN 'PASS' ELSE 'FAIL' END

UNION ALL
SELECT 'Every key points to a real dimension row',
       CASE WHEN NOT EXISTS (
                SELECT 1
                FROM dbo.fact_payment AS f
                LEFT JOIN dbo.dim_product   AS p  ON p.product_key    = f.product_key
                LEFT JOIN dbo.dim_card_type AS c  ON c.card_type_key  = f.card_type_key
                LEFT JOIN dbo.dim_email     AS pe ON pe.email_key     = f.purchaser_email_key
                LEFT JOIN dbo.dim_email     AS re ON re.email_key     = f.recipient_email_key
                LEFT JOIN dbo.dim_device    AS d  ON d.device_key     = f.device_key
                WHERE p.product_key IS NULL OR c.card_type_key IS NULL
                   OR pe.email_key IS NULL OR re.email_key IS NULL OR d.device_key IS NULL)
            THEN 'PASS' ELSE 'FAIL' END

UNION ALL
SELECT 'Dimension keys are unique',
       CASE WHEN (SELECT COUNT(*) FROM dbo.dim_email)  = (SELECT COUNT(DISTINCT email_key)  FROM dbo.dim_email)
             AND (SELECT COUNT(*) FROM dbo.dim_device) = (SELECT COUNT(DISTINCT device_key) FROM dbo.dim_device)
            THEN 'PASS' ELSE 'FAIL' END

UNION ALL
SELECT 'Values in valid ranges (fraud 0/1, amount > 0, hour 0-23)',
       CASE WHEN NOT EXISTS (
                SELECT 1 FROM dbo.fact_payment
                WHERE is_fraud NOT IN (0, 1)
                   OR amount_usd <= 0
                   OR hour_of_day NOT BETWEEN 0 AND 23)
            THEN 'PASS' ELSE 'FAIL' END;