-- 17_vw_review_queue_report.sql
-- One row per day: queue size, decisions so far, and how many queued payments are really fraud

CREATE OR ALTER VIEW dbo.vw_review_queue_report AS
SELECT q.day_number,
       COUNT(*)                                              AS in_queue,
       SUM(CASE WHEN q.status = 'Pending' THEN 1 ELSE 0 END) AS pending,
       SUM(CASE WHEN q.status = 'Fraud'   THEN 1 ELSE 0 END) AS confirmed_fraud,
       SUM(CASE WHEN q.status = 'Genuine' THEN 1 ELSE 0 END) AS confirmed_genuine,
       CAST(SUM(q.amount_usd) AS DECIMAL(14,2))              AS amount_in_queue_usd,
       SUM(f.is_fraud)                                       AS actual_fraud_in_queue,
       CAST(100.0 * SUM(f.is_fraud) / COUNT(*) AS DECIMAL(6,2)) AS queue_hit_rate_pct
FROM dbo.review_queue AS q
JOIN dbo.fact_payment AS f ON f.payment_id = q.payment_id
GROUP BY q.day_number;