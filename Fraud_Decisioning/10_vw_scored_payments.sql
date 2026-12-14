-- 10_vw_scored_payments.sql
-- Joins the model's scores (Lakehouse) to the payments (Warehouse): the test months only

CREATE OR ALTER VIEW dbo.vw_scored_payments AS
SELECT
    f.payment_id,
    f.day_number,
    f.amount_usd,
    f.is_fraud,
    s.fraud_score,
    CAST(FLOOR(s.fraud_score) AS INT) AS score_bucket,    -- whole-number score: 0, 1, 2 ... 100
    s.reason_1,
    s.reason_2,
    s.reason_3,
    s.model_version
FROM dbo.fact_payment AS f
JOIN fraud_lakehouse.dbo.fraud_scores AS s
  ON s.payment_id = f.payment_id;