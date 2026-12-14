-- 16_usp_record_decision.sql
-- A reviewer marks a queued payment as Fraud or Genuine (with who and when, for the audit trail)

CREATE OR ALTER PROCEDURE dbo.usp_record_decision
    @payment_id BIGINT,
    @decision   VARCHAR(20),          -- 'Fraud' or 'Genuine'
    @reviewer   VARCHAR(50)
AS
BEGIN
    IF @decision NOT IN ('Fraud', 'Genuine')
    BEGIN
        SELECT 'Decision must be Fraud or Genuine' AS error_message;
        RETURN;
    END;

    UPDATE dbo.review_queue
    SET status     = @decision,
        reviewer   = @reviewer,
        decided_at = CAST(SYSDATETIME() AS DATETIME2(6))
    WHERE payment_id = @payment_id
      AND status = 'Pending';         -- a decided payment can't be changed by mistake

    SELECT payment_id, status, reviewer, decided_at
    FROM dbo.review_queue
    WHERE payment_id = @payment_id;
END;