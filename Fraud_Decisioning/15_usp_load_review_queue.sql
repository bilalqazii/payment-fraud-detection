-- 15_usp_load_review_queue.sql
-- Loads one day's review queue: payments scoring at or above the cut-off, riskiest first, up to the team's capacity

CREATE OR ALTER PROCEDURE dbo.usp_load_review_queue
    @day_number INT,
    @cutoff     INT = 5
AS
BEGIN
    -- How many reviews the team can do per day (from the assumptions table)
    DECLARE @capacity INT = (SELECT review_capacity_per_day FROM dbo.cost_assumptions);

    MERGE dbo.review_queue AS q
    USING (
        SELECT TOP (@capacity)
               payment_id, day_number, fraud_score, amount_usd, reason_1, reason_2, reason_3,
               ROW_NUMBER() OVER (ORDER BY fraud_score DESC, payment_id) AS queue_rank
        FROM dbo.vw_scored_payments
        WHERE day_number = @day_number
          AND fraud_score >= @cutoff
        ORDER BY fraud_score DESC, payment_id
    ) AS s
    ON q.payment_id = s.payment_id
    WHEN MATCHED AND q.status = 'Pending' THEN          -- already queued, not yet reviewed: refresh it
        UPDATE SET q.fraud_score = CAST(s.fraud_score AS DECIMAL(5,1)),
                   q.queue_rank  = s.queue_rank
    WHEN NOT MATCHED BY TARGET THEN                     -- new payment: add it to the queue
        INSERT (payment_id, day_number, fraud_score, queue_rank, amount_usd,
                reason_1, reason_2, reason_3, status, loaded_at)
        VALUES (s.payment_id, s.day_number, CAST(s.fraud_score AS DECIMAL(5,1)), s.queue_rank, s.amount_usd,
                s.reason_1, s.reason_2, s.reason_3, 'Pending', CAST(SYSDATETIME() AS DATETIME2(6)));

    -- Report back: how many payments are in this day's queue
    SELECT @day_number AS day_number, COUNT(*) AS in_queue
    FROM dbo.review_queue
    WHERE day_number = @day_number;
END;