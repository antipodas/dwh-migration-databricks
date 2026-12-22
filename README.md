# Demo kit: Migrations Deep Dive (Genie Migrate)

Demo of **Genie Migrate** (Migration Projects) for DWH migrations to Databricks: a marketing EDW on **Teradata**
(the direct case) and a billing DWH on **Oracle PL/SQL** (the hard case, with a row-by-row cursor), with synthetic data,
*custom skills* per source, and reconciliation scripts. The company is fictional and the data is synthetic.

> **How do I run the demo?** Everything, step by step, is in **[DEMO_SCRIPT.md](DEMO_SCRIPT.md)**: tearing down and building
> from scratch, preparing the projects, the 40-minute click-by-click demo with what to say at each moment, and what to do if something fails.
>
> **Never used Databricks or a data warehouse?** Start with the beginner walkthrough:
> **[docs/WALKTHROUGH_FOR_BEGINNERS.md](docs/WALKTHROUGH_FOR_BEGINNERS.md)**.

## In short

1. **Requirements**: turn on the *Migration Projects Experimental Features* preview and check Genie Code (below).
2. **Setup** (~20 min, one command): `setup/rebuild_all.sh`. Uploads the kit to the workspace, creates the catalog
   `dwh_migration` with synthetic data, deploys the converted code, runs the chains and checks the 20 controls.
3. **Preparation** (~45 min, in the browser): creates the backup Migration Projects (REHEARSAL without skill, BACKUP with
   skill, CURSOR without and with skill) so you do not depend on conversion times during the live demo.
4. **Live demo** (40 min), five steps:
   - **Measure**: inventory and complexity of the legacy code plus the source query log → proposed waves.
     In a real customer engagement, this is provided by [Lakebridge](https://databrickslabs.github.io/lakebridge/) (open source, from
     Databricks Labs): the *Analyzer* measures the code and the *Profiler* measures the source usage.
   - **Map**: Migration Project → *Analyze* (lineage, report).
   - **Convert with your own rules**: convert, review the diff, install the `migration-teradata` skill and convert again.
   - **Rewrite**: Genie rewrites a row-by-row cursor thanks to the `migration-oracle` skill; it is timed against the literal
     translation (~30 s for 10 customers vs ~5 s for 4,550, same result).
   - **Move and test**: source extracts to Delta with `COPY INTO`, load controls (rows, sum and hash),
     10 parity controls and a GO / ADJUST / STOP decision.
5. **Before each demo**: `setup/prepare_demo.sh`. **To delete everything**: `setup/teardown.sh` (first, `--dry-run` to see what is left; see [Cleanup](#cleanup)).

## Workspace requirements (before anything else)

1. **Turn on the preview _Migration Projects Experimental Features_ (Beta).** A workspace admin:
   your avatar (top right) → **Settings** → **Previews** → search for *Migration Projects Experimental Features* → **On**.
   Inside Migration Projects, it enables: the **analysis and lineage** of legacy code (*Analyze*), the **Notebooks (PySpark)**
   target for SQL sources, and **Informatica PowerCenter** as an ETL source. Without it, the demo loses the assessment part
   (Analyze, Lineage, Report).
2. **Genie Code** enabled in the workspace (the agentic conversion runs on Genie Code). If **+ New** does not show
   **Migration project**, also check in *Previews* that the agentic conversion in Genie Code is turned on.
3. A **SQL warehouse** (serverless recommended) and permission to **create a catalog** in Unity Catalog (`dwh_migration`).
4. **Databricks CLI** configured with a workspace profile, and [`uv`](https://docs.astral.sh/uv/) to run the `setup/` scripts.

## Before you deploy: permissions and cost

Everything runs with **your user** (Databricks CLI profile): no service principal or account admin is needed.

**Permissions the repo needs**

| Where | What you need | What for |
|---|---|---|
| Workspace (admin, once) | *Migration Projects Experimental Features* and Genie Code previews turned on | Migration Projects and agentic conversion (see *Requirements* above) |
| Unity Catalog | `CREATE CATALOG` privilege on the metastore (or be a metastore admin) | `rebuild_all.sh` creates the catalog `dwh_migration`. Whoever creates it is its owner and has everything inside it |
| Unity Catalog | Be the owner of `dwh_migration` (or a metastore admin) | `teardown.sh` deletes it with `--force` |
| SQL warehouse | `CAN USE` to run queries, and the ability to start it | `rebuild_all.sh` and `prepare_demo.sh` run `warehouses start`. If you cannot start it, start it yourself from the UI first |
| Your user folder | Write access to `/Users/<your-user>/` | Uploads the kit to `migration-partners/` and the skills to `.assistant/skills/` |
| Workspace skills (optional) | Workspace admin | Only with `SCOPE=workspace setup/skill_on.sh ...` |
| Orchestration job (optional) | Permission to create jobs and a *run as* | Only if you deploy by hand the job in `converted_backup/10_pkg_daily_orchestration.sql`. The scripts do not create it |

**Cost: what bills and how to avoid it**

- **The SQL warehouse is what costs money.** It bills while it is on. The demo **does not create or modify** any warehouse:
  the scripts only start it. Use a serverless one with **Auto stop of 10 minutes** (or less).
  `rebuild_all.sh` and `prepare_demo.sh` warn you if yours has Auto stop at 0 (it never turns off) or above 10 minutes.
  To change it: warehouse settings in the UI.
- **Catalog, tables, views, procedures, volumes, folder and skills**: storage and metadata, with no idle compute.
  Note: with Predictive Optimization enabled, Databricks may run table maintenance and bill for it.
- **Orchestration job**: exists only if you deploy it. Scheduled (cron at 04:30 in the commented-out YAML), it bills each run.
- **Recommendation**: set a **budget with an alert** in the Databricks account console (budgets section or *Budgets*)
  so you are warned if something keeps billing. An alert turns nothing off: if you leave the demo deployed, the cleanup is still yours.

## Set up in your workspace

```bash
export PROFILE=<profile> WAREHOUSE=<warehouse-id>

setup/rebuild_all.sh     # builds everything from scratch (~20 min); ends with "READY: 20 checks OK and 0 KO"
setup/prepare_demo.sh    # before each demo: starts the warehouse, removes the skills and resets step 5
setup/teardown.sh --dry-run   # read-only: what is left of the demo and whether it bills (no changes)
setup/teardown.sh        # deletes EVERYTHING from the demo (asks you to type DELETE); see Cleanup

# Genie Code skills (personal; or upload them with Genie Code → Settings → Skills → Add skill)
setup/skill_on.sh teradata    # or: oracle | all  ·  setup/skill_off.sh to remove them
```

Migration Projects can only be created from the UI: see [DEMO_SCRIPT.md](DEMO_SCRIPT.md), PART 2.

## Cleanup

When you finish, or if you leave the demo deployed, this is what to do:

1. **Check what is left** (read-only, changes nothing):
   ```bash
   PROFILE=<profile> WAREHOUSE=<warehouse-id> setup/teardown.sh --dry-run
   ```
   Lists each demo resource that still exists and whether it bills while idle. With `WAREHOUSE` set, it also says whether the
   warehouse is on. Ends with `CLEAN` if nothing is left. It does not need the warehouse to be running.

2. **Delete everything**:
   ```bash
   PROFILE=<profile> setup/teardown.sh
   ```
   Shows the list, asks you to type `DELETE`, and deletes in this order: the job (if it exists), the skills
   `migration-teradata` and `migration-oracle`, the catalog `dwh_migration` (with its tables, views, procedures and volumes)
   and the folder `migration-partners` (kit, conversions and Migration Projects inside it). At the end it checks again and
   shows what is left.
   - `--yes` deletes without asking.
   - `--data-only` deletes the catalog, job and skills, but keeps the folder and the Migration Projects.

   It **never touches** the warehouse (the demo does not create it: turn it off from the UI if you do not use it), other
   catalogs, other folders or other skills.

**What bills while the demo is deployed**

| Resource | Bills while idle? |
|---|---|
| SQL warehouse (yours, the demo does not create it) | **Yes**, while it is on. With Auto stop at 0 it never turns off |
| Orchestration job (only if you deployed it) | Not while idle, but **yes on each run** of the cron |
| Catalog, tables, views, procedures, volumes | No idle compute, only storage. With Predictive Optimization on, maintenance may be billed |
| Folder `migration-partners`, kit and skills | No |
| Migration Projects | No idle cost identified; running a conversion does consume |

If you leave the demo deployed, set a **budget with an alert** in the Databricks account console (budgets section or *Budgets*).

## Contents

| Folder | What is inside |
|---|---|
| `source/teradata_edw_marketing/` | 6 Teradata SQL scripts (DDL, view with QUALIFY, MACRO, volatile table + UPDATE FROM, SP with QUANTILE, KPIs) |
| `source/teradata_bteq_unsupported/` | BTEQ chain (to show what does not convert) |
| `source/oracle_dwh_billing/` | 10 PL/SQL scripts (packages, SCD2, CONNECT BY, DBMS_SCHEDULER/UTL_MAIL) |
| `source/oracle_cursor_rewrite/` | Package with a row-by-row cursor (step 4) |
| `source/tsql_backup/` | 3 T-SQL scripts in case another dialect is requested |
| `skills/migration-teradata/SKILL.md` | Example skill for Teradata: UC names, types, MACRO, VOLATILE, UPDATE FROM, QUANTILE |
| `skills/migration-oracle/SKILL.md` | Example skill for Oracle PL/SQL (and T-SQL): UC names, packages, scheduler, cursors → set-based |
| `converted_backup/` | Oracle output from Genie Migrate (rehearsal 29 Oct, with skill), translated by hand from that output because it could not be regenerated here; deployable |
| `converted_reference_teradata/` | Reference Teradata → Databricks SQL conversion (manual, deployed and reconciled) |
| `rewrite_oracle_cursor/` | Literal translation vs set-based rewrite + benchmark |
| `measure/` | Step 1 · Measure: synthetic source query log (90 days) and live script for inventory, complexity and waves |
| `move/` | Step 5 · Move: source extracts with manifest and live script for loading with `COPY INTO` and load controls |
| `setup/` | Synthetic data (Oracle and Teradata), catalog commits, `run.sh` runner (uses `PROFILE` and `WAREHOUSE`), `skill_on.sh` / `skill_off.sh`, and `rebuild_all.sh` / `prepare_demo.sh` / `teardown.sh` |
| `validation/` | Execution chains and reconciliations (10 Oracle controls, 10 Teradata) |
| `docs/` | Beginner walkthrough, in English (`WALKTHROUGH_FOR_BEGINNERS.md`) |

Measured results (Azure Databricks, serverless 2X-Small warehouse, catalog `dwh_migration`), re-run on Dec 22, 2026 with this English version: 20/20 checks OK (Oracle 10, Teradata 10, one of them with tolerance); the same row counts in all 58 objects as the Spanish version; cursor benchmark: literal 94 s for 50 customers vs set-based 2.7 s for 4,550 customers, 25/25 identical (the Spanish run: 102 s and 2.5 s).
The Genie Migrate step is UI-only, so the converted outputs in `converted_backup` and `converted_reference_teradata` were translated by hand, not regenerated.
All data is fictional and synthetic.

## License

Apache License 2.0. See [LICENSE](LICENSE). Copyright 2026 Pedro Algaba.
