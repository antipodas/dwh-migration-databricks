-- =====================================================================
-- usp_PaymentAlerts: customers with 2+ consecutive unpaid invoices
-- =====================================================================
CREATE OR ALTER PROCEDURE rpt.usp_PaymentAlerts
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        BEGIN TRANSACTION;

        TRUNCATE TABLE rpt.PaymentAlerts;

        ;WITH fact AS (
            SELECT  f.CustomerId,
                    f.Period,
                    f.TotalAmount,
                    f.PaymentStatus,
                    LAG(f.PaymentStatus) OVER (PARTITION BY f.CustomerId ORDER BY f.Period) AS PaymentStatusPrev
            FROM    stg.Invoices f
        )
        INSERT INTO rpt.PaymentAlerts (CustomerId, DetectionPeriod, UnpaidAmount, AlertDate)
        SELECT  CustomerId, MAX(Period), SUM(TotalAmount), GETDATE()
        FROM    fact
        WHERE   PaymentStatus = 'UNPAID' AND PaymentStatusPrev = 'UNPAID'
        GROUP BY CustomerId;

        PRINT CONCAT('Alerts generated: ', @@ROWCOUNT);
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO
