-- Live benchmark: same business rule, two ways to migrate it.
TRUNCATE TABLE dwh_migration.dwh_core.loyalty_bonus_literal;
TRUNCATE TABLE dwh_migration.dwh_core.loyalty_bonus;
CALL dwh_migration.dwh_core.pkg_bonus_p_recalc_bonus_literal('202609', 50);
CALL dwh_migration.dwh_core.pkg_bonus_p_recalc_bonus('202609');
-- Same result for the customers the cursor went through
SELECT COUNT(*) AS rows_literal,
       COUNT_IF(b.bonus_eur = l.bonus_eur AND b.reason = l.reason) AS matches_set_based
FROM dwh_migration.dwh_core.loyalty_bonus_literal l
LEFT JOIN dwh_migration.dwh_core.loyalty_bonus b ON b.period = l.period AND b.customer_id = l.customer_id;
SELECT reason, COUNT(*) AS customers, SUM(bonus_eur) AS eur FROM dwh_migration.dwh_core.loyalty_bonus GROUP BY reason ORDER BY customers DESC;
