-- =====================================================================
-- vw_ActiveLines: inventory of active lines with tenure
-- =====================================================================
CREATE OR ALTER VIEW rpt.vw_ActiveLines
AS
SELECT  l.LineId,
        l.CustomerId,
        RIGHT('000000000' + l.Msisdn, 9)                          AS Msisdn9,
        l.LineType,
        t.TariffDesc,
        DATEDIFF(MONTH, l.SignupDate, GETDATE())                   AS TenureMonths,
        IIF(DATEDIFF(MONTH, l.SignupDate, GETDATE()) < 12, 'NEW', 'ESTABLISHED') AS Maturity,
        FORMAT(l.SignupDate, 'dd/MM/yyyy')                         AS SignupDateText
FROM    stg.Lines l
LEFT JOIN stg.Tariffs t ON t.TariffCode = l.TariffCode
WHERE   l.Status = 'A'
  AND   l.DisconnectDate IS NULL;
GO
