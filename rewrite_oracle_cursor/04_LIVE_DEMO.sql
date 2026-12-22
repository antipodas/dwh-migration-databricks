-- =====================================================================
-- STOP 3 · ORACLE: TRANSLATING IS NOT MIGRATING   (open this file in the SQL Editor)
--
-- What it is: the SAME business rule (loyalty bonuses) migrated in two ways.
--   A) pkg_bonus_p_recalc_bonus_literal -> literal translation prepared: the cursor copied as is (row-by-row loop)
--      code: migration-partners/rewrite_oracle_cursor/01_literal_translation.sql
--   B) pkg_bonus_p_recalc_bonus         -> rewritten set-based (a single MERGE).
--      Ideal: the version Genie Migrate generates WITH the migration-oracle skill (rule 4.b), deployed under this name.
--      Plan B: my version, migration-partners/rewrite_oracle_cursor/02_set_based_rewrite.sql
--   Original Oracle: migration-partners/source/oracle_cursor_rewrite/11_pkg_loyalty_bonus.sql
--
-- How to run it: put the mouse cursor INSIDE each statement and press Cmd+Shift+Enter
-- (runs only the selected statement). Warehouse: Serverless Starter Warehouse.
-- =====================================================================

-- STEP 1 · Empty the results table of version A (1 s)
TRUNCATE TABLE dwh_migration.dwh_core.loyalty_bonus_literal;

-- STEP 2 · Version A, row-by-row loop, ONLY 10 customers  (~25-35 s)
--          Say while it runs: "each loop pass runs 3 SELECTs and 1 MERGE: about 2 seconds per customer"
CALL dwh_migration.dwh_core.pkg_bonus_p_recalc_bonus_literal('202609', 10);

-- STEP 3 · Version B (Genie with skill), set-based, all 4,550 customers  (~3-6 s)
CALL dwh_migration.dwh_core.pkg_bonus_p_recalc_bonus('202609');

-- STEP 4 · Same result? (the customers with a bonus that A went through have the same bonus and reason in B)
SELECT COUNT(*)                                                   AS customers_with_bonus_in_A,
       COUNT_IF(b.bonus_eur = l.bonus_eur AND b.reason = l.reason)  AS identical_in_B
FROM dwh_migration.dwh_core.loyalty_bonus_literal l
LEFT JOIN dwh_migration.dwh_core.loyalty_bonus b USING (period, customer_id);

-- STEP 5 · (optional) What B calculated for all customers
SELECT reason, COUNT(*) AS customers, SUM(bonus_eur) AS eur
FROM dwh_migration.dwh_core.loyalty_bonus
GROUP BY reason ORDER BY customers DESC;

-- Numbers to say out loud:
--   A: ~2.3 s per customer  -> 4,550 customers = ~3 hours.     B: 4,550 customers in ~3-5 seconds.
--   Measured on Nov 13 with 50 customers: A 115 s and 110 s; B 4.6 s and 2.8 s; 25 of 25 identical.
--   Measured on Nov 14 with this file: A 32 s (10 customers); B 5.5 s (4,550); 6 of 6 identical.
