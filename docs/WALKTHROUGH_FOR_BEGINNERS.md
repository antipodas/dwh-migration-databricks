# Beginner walkthrough: migrating a data warehouse to Databricks (demo)

> For people with no experience in Databricks or data warehouses. If you already know the terms, go straight to
> [How to run it](#6-how-to-run-it).
>
> Spanish version, with the same content: [GUIA_PARA_PRINCIPIANTES.md](GUIA_PARA_PRINCIPIANTES.md).
> For the click-by-click presentation script (in Spanish): [GUION_DEMO.md](../GUION_DEMO.md). For the repository and scripts: [README](../README.md).

## 1. What this demo is

A **fictional** telecom company (all names and data are invented) has two old data warehouses:

- **Marketing**: a data warehouse on **Teradata** with customers, data usage, campaigns and responses.
- **Billing**: a data warehouse on **Oracle**, with programs stored inside the database, written in **Oracle PL/SQL**,
  that calculate traffic, invoices and loyalty bonuses every day.

Both systems work, but they are expensive to maintain and fewer and fewer people know how to change them. The demo shows
how to move them to **Databricks** with the **Genie Migrate** tool, which helps convert the code, and how to check that the
results are the same as before.

## 2. Why a business cares

- **Cost**: licenses, machines and staff for old systems. Migrating reduces that spend, but only if the migration does not
  break anything.
- **Risk**: if a billing figure changes and nobody notices, the problem reaches customers or the accounting team. That is why
  the demo does not stop at "the code converts": it checks that the numbers match.
- **Pace**: not everything moves at once. First you look at what is really used and what is simple, and you advance in
  **waves** (groups of objects that move together).

## 3. What the demo creates

So that what you see later makes sense, this is what appears in your workspace:

- A **catalog** called `migracion_dwh`, with schemas inside it (for example `dwh_core` or `edw_mkt`).
- Inside those schemas, **tables** with synthetic data, **views** (saved queries that are used like tables) and
  **procedures** (programs stored in the database).
- Two **volumes** (Unity Catalog folders for keeping files).
- A workspace folder `migracion-partners` with the source code, the conversions and the migration projects.
- Two **skills** (rule files for the assistant), which you install or remove with a command.

All of this is deleted with a single command (see [How to clean up](#7-how-to-clean-up)).

## 4. Glossary

Only the terms this guide uses:

- **Data warehouse (DWH or EDW)**: a large database where a company keeps historical data for its reports. "EDW" means
  "enterprise data warehouse".
- **Teradata**: an enterprise data warehouse system. Here, the marketing source.
- **Oracle PL/SQL**: the programming language of the Oracle database. Here, the billing source.
- **Procedure**: a program stored inside the database that runs with a `CALL` statement.
- **Cursor**: a way to go through a table row by row. Easy to write, slow with many rows.
- **Migrate**: move data and its code from one system to another, and check that the result is the same.
- **Databricks**: a cloud platform to store, transform and analyze data. It is the destination of the migration.
- **Workspace**: your Databricks workspace, with its web address.
- **Unity Catalog**: the part of Databricks that organizes and protects data, in three levels: **catalog**, **schema**
  and **table**.
- **View**: a saved query that is used as if it were a table.
- **Volume**: a Unity Catalog folder for keeping files.
- **SQL warehouse**: the engine that runs SQL queries. It is what costs the most if it stays on.
- **Serverless**: a mode where Databricks manages the machine for you, and you pay for what you use.
- **Genie Migrate (Migration Project)**: a Databricks tool that analyzes old code and converts it. A *Migration Project* is
  one migration job inside it.
- **Genie Code**: the Databricks AI assistant that does the conversions.
- **Skill**: an instruction file (`SKILL.md`) with your naming and type rules. The assistant reads it before converting.
- **Analyze and lineage**: code analysis, and a map of which object uses which.
- **Controls**: queries that compare two calculations to check they give the same result. They use sums and **hashes** (a
  number that summarizes the content of a table, to detect any change).
- **Delta**: the table format of Databricks, which keeps the history of changes.
- **COPY INTO**: an SQL command that loads files into a table.
- **Diff**: a side-by-side comparison of two versions of a file.
- **CLI (Databricks CLI)**: a terminal program to manage Databricks. A **profile** is the connection settings for your user.
- **Job**: a Databricks task that runs by itself, for example every day at a fixed time.
- **Auto stop**: minutes without use after which the SQL warehouse turns itself off.
- **Budget with alert**: a spending limit in the Databricks account console that warns you when you approach it.

## 5. What you will see, step by step

The presenter does these steps live; you can repeat them. Menu names can change between Databricks versions: if you cannot
find one, search for the text with the page search.

**Step 0. Check the workspace**

1. Open your workspace address in the browser.
2. Top right, click your avatar, then **Settings**, then **Previews**. Search for `Migration Projects`. The option
   *Migration Projects Experimental Features* must be **On**. An administrator turns it on.
3. In the left menu, click **Workspace**, then **+ New**. **Migration project** must appear. If it does not, the preview is
   not on, or Genie Code is not enabled. Close the dropdown without choosing anything.

**Step 1. Measure: what exists and what is used**

Open `medir/01_MEDIR_EN_VIVO.sql` in the **SQL Editor** (the query editor). Each block is one query: put the cursor inside it
and run it (on a Mac, Cmd+Shift+Enter).

- What you see: a table with lines of code, procedure counts, loops or cursors, and system dependencies.
- What it means: what has many cursors and dependencies costs more to migrate. What is heavily used and simple goes in the
  first wave.

**Step 2. Map: create a Migration Project**

In **+ New**, choose **Migration project** and fill in:

- **Project name**: a name that says what it is, for example `ENSAYO - Teradata EDW (sin skill)`.
- **Source → Files**: the source code folder. You choose the folder, not a file.
- **Target**: the output folder, where the converted code will be saved.

Click **Analyze**. Then you can open **Lineage** (which object uses which) and **Report** (a complexity summary).

**Step 3. Convert with your own rules**

- Tick some files and click **Convert selected**. Genie Code converts each file, compiles it against Databricks and compares
  the result with the original.
- When it finishes, open a converted file. You will see a **diff** (a side-by-side comparison): red is the original, green
  is the proposal.
- Without a skill, names come out in two parts, such as `EDW_MKT.SEGMENTO_VALOR`, which is not valid in Unity Catalog. With
  the skill active, they come out in three parts (catalog, schema, table), as the skill requires. The conversion without a
  skill is correct, but it does not follow the customer's rules.
- To activate the skill from the terminal: `setup/skill_on.sh teradata`. Check in **Settings** and **Skills** that it
  appears without warnings.

**Step 4. Rewrite a cursor**

The Oracle loyalty-bonus package goes through customers row by row. Its literal translation works, but it is very slow. With
the Oracle skill, Genie rewrites it as one set-based operation. The demo compares both versions and gets the same result.
Exact timings depend on the warehouse and on each run.

**Step 5. Move the data and check that it matches**

- Source extracts arrive in a volume (`aterrizaje.extractos_teradata`). `COPY INTO` loads them into Delta tables, and
  repeating the load does not duplicate rows.
- **Load controls**: for each table, rows, sum and hash are compared between source and target. They must show **OK**.
- **Parity controls** (`validation/03_reconciliacion_teradata.sql`): 10 rows. Expected result: 9 `OK` and 1
  `OK (tolerancia)`. The tolerance (a tenth of a GB, due to rounding) is agreed with the business before converting, not
  after.
- **Decision**: **GO** if everything is OK, **AJUSTAR** (adjust) if there is a KO with a known cause, **STOP** if there is a KO
  with no explanation.

When you build the whole demo with `setup/recrear_todo.sh`, the result must include the line
`LISTO: 20 controles OK y 0 KO.` (the script's success message, in Spanish, meaning 20 controls OK and 0 KO).

## 6. How to run it

**What you need**

1. A Databricks workspace with Unity Catalog, a serverless SQL warehouse, and permission to create a catalog.
2. The Databricks CLI and [`uv`](https://docs.astral.sh/uv/) installed on your computer.
3. Read the section *Antes de desplegar: permisos y coste* (before deploying: permissions and cost) in the [README](../README.md).

**Steps**

1. Download the repository and enter its folder:
   ```bash
   git clone https://github.com/antipodas/dwh-migration-databricks.git
   cd dwh-migration-databricks
   ```
2. Create a CLI profile for your workspace (only the first time). A browser window opens so you can sign in:
   ```bash
   databricks auth login --host <url-del-workspace> --profile <perfil>
   ```
3. Set your values. You find the warehouse id on its page, under SQL Warehouses:
   ```bash
   export PROFILE=<perfil> WAREHOUSE=<id-del-warehouse>
   ```
4. Build the demo. It takes 15 to 20 minutes; do not cancel it:
   ```bash
   setup/recrear_todo.sh
   ```
5. Create the Migration Projects from the UI. The steps are in [GUION_DEMO.md](../GUION_DEMO.md), PART 2 (in Spanish).
6. Before each demo, prepare the warehouse and step 5:
   ```bash
   setup/preparar_demo.sh
   ```

If the warehouse does not have **Auto stop** of 10 minutes or less, the scripts warn you. Change it in the warehouse settings
in the UI.

## 7. How to clean up

Do this when you finish, or if you are going to leave the demo deployed.

1. **Check what is left.** This command changes nothing. It lists each demo resource that still exists and whether it bills
   while idle. It ends with `LIMPIO` (clean) if nothing is left:
   ```bash
   PROFILE=<perfil> WAREHOUSE=<id-del-warehouse> setup/borrar_todo.sh --dry-run
   ```
2. **Delete everything.** The script shows the list and asks you to type `BORRAR` or `DELETE`:
   ```bash
   PROFILE=<perfil> setup/borrar_todo.sh
   ```
   It deletes the job (if it exists), the skills, the `migracion_dwh` catalog with everything inside it, and the
   `migracion-partners` folder. At the end it checks again and shows what is left.
3. **The demo does not delete the warehouse**, because it did not create it. If you are not using it, turn it off in the UI.
4. **If you leave the demo deployed**, set a **budget with an alert** in the Databricks account console (look for budgets, or
   *Budgets*), so you are warned if something keeps billing.

The SQL warehouse is what costs the most if it stays on. The catalog, the tables, the volumes and the files do not use compute
while nobody uses them.

## 8. If something goes wrong

| What you see | What to do |
|---|---|
| **Migration project** does not appear under **+ New** | Turn on the preview in **Settings**, **Previews**, then reload the page. |
| `TABLE_OR_VIEW_NOT_FOUND` with `migracion_dwh` | Wait until `recrear_todo.sh` finishes, or run it again. |
| `recrear_todo.sh` ends with `ATENCION` (attention) | Open the log named on the first line, search for `FAILED` and read the error. |
| The warehouse does not start | Use another serverless warehouse in the workspace, or ask an administrator to start it. |
| `COPY INTO` loads 0 rows | Step 5 was not reset. Run `setup/preparar_demo.sh` and repeat the load. |

This repository has no screenshots: the steps describe the menu names as they appear in the demo.
