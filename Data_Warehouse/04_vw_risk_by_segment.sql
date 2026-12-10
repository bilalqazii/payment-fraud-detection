-- 04_vw_risk_by_segment.sql
-- Where is fraud concentrated? Fraud KPIs for every segment, in one view

CREATE OR ALTER VIEW dbo.vw_risk_by_segment AS
WITH base AS (                       -- 1. each payment with its descriptions
    SELECT f.is_fraud, f.amount_usd,
           p.product_code, c.card_network, c.card_kind,
           e.email_provider, d.device_os
    FROM dbo.fact_payment AS f
    JOIN dbo.dim_product   AS p ON p.product_key   = f.product_key
    JOIN dbo.dim_card_type AS c ON c.card_type_key = f.card_type_key
    JOIN dbo.dim_email     AS e ON e.email_key     = f.purchaser_email_key
    JOIN dbo.dim_device    AS d ON d.device_key    = f.device_key
),
overall AS (                         -- 2. totals for the whole business
    SELECT COUNT(*)      AS all_payments,
           SUM(is_fraud) AS all_frauds,
           SUM(CASE WHEN is_fraud = 1 THEN amount_usd ELSE 0 END) AS all_fraud_usd
    FROM dbo.fact_payment
),
seg AS (                             -- 3. totals per segment, 5 groupings at once
    SELECT
        CASE WHEN GROUPING(product_code)   = 0 THEN 'Product'
             WHEN GROUPING(card_network)   = 0 THEN 'Card network'
             WHEN GROUPING(card_kind)      = 0 THEN 'Card type'
             WHEN GROUPING(email_provider) = 0 THEN 'Email provider'
             ELSE 'Device OS' END AS segment_type,
        COALESCE(product_code, card_network, card_kind, email_provider, device_os) AS segment_value,
        COUNT(*)      AS payments,
        SUM(is_fraud) AS fraud_payments,
        SUM(CASE WHEN is_fraud = 1 THEN amount_usd ELSE 0 END) AS fraud_usd
    FROM base
    GROUP BY GROUPING SETS ((product_code), (card_network), (card_kind),
                            (email_provider), (device_os))
)
SELECT                               -- 4. turn totals into KPIs
    s.segment_type,
    s.segment_value,
    s.payments,
    s.fraud_payments,
    CAST(100.0 * s.fraud_payments / s.payments    AS DECIMAL(6,2))  AS fraud_rate_pct,
    CAST(100.0 * s.fraud_payments / o.all_frauds  AS DECIMAL(6,2))  AS share_of_fraud_pct,
    CAST(100.0 * s.fraud_usd / o.all_fraud_usd    AS DECIMAL(6,2))  AS share_of_fraud_usd_pct,
    CAST(s.fraud_usd AS DECIMAL(14,2))                              AS fraud_usd,
    CAST(s.fraud_usd / NULLIF(s.fraud_payments, 0) AS DECIMAL(10,2)) AS avg_fraud_usd,
    CAST((1.0 * s.fraud_payments / s.payments)
         / (1.0 * o.all_frauds / o.all_payments)  AS DECIMAL(6,2))  AS lift
FROM seg AS s
CROSS JOIN overall AS o;