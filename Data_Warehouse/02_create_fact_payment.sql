-- 02_create_fact_payment.sql
-- Builds the fact table: one row per payment, linked to the dimension tables

DROP TABLE IF EXISTS dbo.fact_payment;
CREATE TABLE dbo.fact_payment AS
SELECT
    g.TransactionID      AS payment_id,
    g.card1              AS card_id,
    g.TransactionDT      AS seconds_from_start,
    g.day                AS day_number,
    g.hour               AS hour_of_day,
    p.product_key,
    ct.card_type_key,
    pe.email_key         AS purchaser_email_key,
    re.email_key         AS recipient_email_key,
    d.device_key,
    g.TransactionAmt     AS amount_usd,
    g.amount_band,
    g.isFraud            AS is_fraud,
    g.has_identity,
    g.card_uses_1h,
    g.card_uses_24h,
    g.card_past_payments,
    g.amount_vs_card_avg
FROM fraud_lakehouse.dbo.gold_features AS g
LEFT JOIN dbo.dim_product   AS p  ON p.product_code  = ISNULL(g.ProductCD, 'Unknown')
LEFT JOIN dbo.dim_card_type AS ct ON ct.card_network = ISNULL(g.card4, 'Unknown')
                                 AND ct.card_kind    = ISNULL(g.card6, 'Unknown')
LEFT JOIN dbo.dim_email     AS pe ON pe.email_domain = ISNULL(g.P_emaildomain, 'Unknown')
LEFT JOIN dbo.dim_email     AS re ON re.email_domain = ISNULL(g.R_emaildomain, 'Unknown')
LEFT JOIN dbo.dim_device    AS d  ON d.device_type   = ISNULL(g.DeviceType, 'Unknown')
                                 AND d.device_info   = ISNULL(g.DeviceInfo, 'Unknown');

-- Check: same row count as the source, and every payment found its keys
SELECT
    COUNT(*) AS fact_rows,
    SUM(CASE WHEN product_key         IS NULL THEN 1 ELSE 0 END) AS missing_product,
    SUM(CASE WHEN card_type_key       IS NULL THEN 1 ELSE 0 END) AS missing_card_type,
    SUM(CASE WHEN purchaser_email_key IS NULL THEN 1 ELSE 0 END) AS missing_purchaser_email,
    SUM(CASE WHEN recipient_email_key IS NULL THEN 1 ELSE 0 END) AS missing_recipient_email,
    SUM(CASE WHEN device_key          IS NULL THEN 1 ELSE 0 END) AS missing_device
FROM dbo.fact_payment;