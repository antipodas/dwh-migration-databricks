-- =====================================================================
-- Companies - Reporting (SQL Server 2016)
-- usp_CompanyUsageSummary: monthly usage summary per company
-- =====================================================================
CREATE OR ALTER PROCEDURE rpt.usp_CompanyUsageSummary
    @Period CHAR(6),
    @TopN    INT = 50
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @MonthStart DATE = CONVERT(DATE, @Period + '01', 112);
    DECLARE @MonthEnd DATE = EOMONTH(@MonthStart);

    IF OBJECT_ID('tempdb..#usage') IS NOT NULL DROP TABLE #usage;

    SELECT  l.CustomerId,
            COUNT(DISTINCT l.LineId)                                   AS LineCount,
            SUM(CASE WHEN c.EventType = 'DATA' THEN c.MbConsumed ELSE 0 END) / 1024.0 AS DataGb,
            SUM(CASE WHEN c.EventType = 'VOICE' THEN c.DurationSec  ELSE 0 END) / 60.0   AS VoiceMinutes,
            SUM(ISNULL(c.Amount, 0))                                   AS AmountOutOfBundle
    INTO    #usage
    FROM    stg.Cdr c WITH (NOLOCK)
    INNER JOIN stg.Lines l WITH (NOLOCK) ON l.LineId = c.LineId
    WHERE   c.StartDateTime >= @MonthStart
      AND   c.StartDateTime <  DATEADD(DAY, 1, @MonthEnd)
    GROUP BY l.CustomerId;

    SELECT TOP (@TopN)
            cu.CustomerId,
            cu.Name,
            cu.Province,
            co.LineCount,
            CAST(co.DataGb AS DECIMAL(12,2))                           AS DataGb,
            CAST(co.VoiceMinutes AS DECIMAL(12,2))                        AS VoiceMinutes,
            co.AmountOutOfBundle,
            STUFF((SELECT DISTINCT ', ' + t.Family
                     FROM stg.Lines l2
                     JOIN stg.Tariffs t ON t.TariffCode = l2.TariffCode
                    WHERE l2.CustomerId = cu.CustomerId
                      FOR XML PATH('')), 1, 2, '')                      AS TariffFamilies,
            ROW_NUMBER() OVER (ORDER BY co.DataGb DESC)                AS RankingGb
    FROM    #usage co
    INNER JOIN stg.Customers cu ON cu.CustomerId = co.CustomerId
    WHERE   cu.Segment IN ('SME', 'ENT')
    ORDER BY co.DataGb DESC;
END
GO
