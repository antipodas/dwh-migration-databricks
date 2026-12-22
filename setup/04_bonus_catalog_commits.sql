-- In case Genie generates BEGIN ATOMIC in the bonus routine: multi-statement transactions require catalog commits.
ALTER TABLE dwh_migration.dwh_core.loyalty_bonus         SET TBLPROPERTIES ('delta.feature.catalogManaged' = 'supported');
ALTER TABLE dwh_migration.dwh_core.loyalty_bonus_literal SET TBLPROPERTIES ('delta.feature.catalogManaged' = 'supported');
