# Demo script: migrating a DWH to Databricks with Genie Migrate

Step-by-step guide to set up, prepare and present the demo in this repository. The company is
fictional and all the data is synthetic.

Throughout this document:
- `<your-user>` is your workspace user (e.g. `first.last@company.example`);
- `<workspace-url>` is your workspace URL;
- `<profile>` is your Databricks CLI profile;
- `<warehouse-id>` is the ID of your serverless SQL warehouse;
- `<repo-folder>` is where you cloned this repository.

## IN WHAT ORDER YOU DO THINGS

| When | What | Part |
|---|---|---|
| **The day before, first** | Delete everything and set it up from zero (2 commands, ~20 min) | **PART 1** |
| **The day before, after** | Create the projects in the browser (~45 min) | **PART 2** |
| **Demo day, 30 min before** | 1 command and open the tabs | **PART 3** |
| **During the demo (40 min)** | The demo | **PART 4** |
| If something fails | What to do | **PART 5** |

Symbols:
- 💻 = paste this into the laptop terminal;
- 🖱 = do this in the browser;
- 📽 = show this slide;
- 🗣 = say it;
- ✅ = this is what should appear;
- ⚠️ = if it does not appear.

You need: a workspace with Unity Catalog, a serverless SQL warehouse, permission to create a catalog, the
Databricks CLI with a workspace profile and [`uv`](https://docs.astral.sh/uv/).

---

## PART 1 · DELETE EVERYTHING AND START FROM ZERO (the day before, first · ~20 min)

This resets everything to new. It deletes **everything** from this demo in the workspace:
- the entire `dwh_migration` catalog: data, tables, views, procedures and volumes;
- the entire `migration-partners` folder: the kit, the converted code and **the Migration Projects**;
- the skills `migration-teradata` and `migration-oracle`.

It does not touch anything that is not part of the demo: not the warehouse, not other catalogs, not other folders.

**1.1** 💻 Open a terminal and paste this. Keep this terminal open while you prepare the demo:
```bash
cd <repo-folder> && export PROFILE=<profile> WAREHOUSE=<warehouse-id>
```

**1.2** 💻 Delete everything:
```bash
setup/teardown.sh
```
It shows what it is going to delete and asks for confirmation. Type `DELETE` and press Enter.
✅ These lines appear:
- `OK skills removed`
- `OK catalog dwh_migration deleted`
- `OK folder /Users/<your-user>/migration-partners deleted`
- `Done.`

If any line says `-- … already gone`, that is also fine: it was already gone.

**1.3** 💻 Set everything up from zero:
```bash
setup/rebuild_all.sh
```
It takes **15 to 20 min**. It prints `=== [time] 1/8 …` up to `8/8`. At `3/8` it stays for about 10 min without printing anything: this is
normal, do not interrupt it.
⚠️ **While it runs, do not touch anything from the demo in the browser.**
✅ At the end, 20 lines appear that end in `OK` (one of them `OK (tolerance)`) and:
```
READY: 20 checks OK and 0 KO.
```
⚠️ If `ATTENTION` appears: open the log named on the first line (`/tmp/rebuild_demo_….log`), search for `FAILED`
and check the error.

You now have data, code and scripts. The only thing missing is the projects, which are created by hand in PART 2.

---

## PART 2 · THE DAY BEFORE: CREATE THE PROJECTS (~45 min, mostly waiting)

### 2.1 · Check the workspace · 2 min

🖱 Open `<workspace-url>`.

🖱 Top right, click your **avatar** → **Settings** → in the left menu, **Previews** → in the search box
type `Migration Projects`.
✅ *Migration Projects Experimental Features* is **On**. If it is Off, set it to On and reload the page (Cmd+R).

🖱 Left menu → **Workspace** → top left, **+ New**.
✅ The dropdown shows **Migration project**. Close the dropdown without choosing anything (Esc key).

### 2.2 · Create the REHEARSAL project (Teradata WITHOUT skill) · ≈10 min

It shows the "before": how Genie converts when you give it no rules.

☐ 💻 If you do not have the terminal open from before, open one and paste:
```bash
cd <repo-folder> && export PROFILE=<profile> WAREHOUSE=<warehouse-id>
```

☐ 🖱 Check that **no** skill is active:
1. top right, click the **Genie Code** icon (the assistant);
2. in the panel that opens, click ⚙ (**Settings**);
3. click **Skills**.

✅ The list is **empty**: `migration-teradata` and `migration-oracle` are not there.
⚠️ If there is one, remove it from the terminal:
```bash
setup/skill_off.sh
```
Close and reopen Settings → Skills. The list must now be empty.

☐ 🖱 Create the project:
1. in the left menu, click **Workspace** (so you start from the workspace page);
2. top left, click **+ New**;
3. in the dropdown, click **Migration project**. A dialog opens.

☐ 🖱 Fill in the dialog field by field:

| Field | What exactly you do |
|---|---|
| **Project name** | Delete anything there and type: `REHEARSAL - Teradata EDW (no skill)` |
| **Save project in** | Click the 📁 icon → `Users` → `<your-user>` → `migration-partners` → click `projects` → **Select** |
| **Source → Code type** | Open the dropdown and choose `Teradata` |
| **Source → Files** | Click 📁 → `Users` → `<your-user>` → `migration-partners` → `source` → click **once** on the **folder** `teradata_edw_marketing` (do not go inside it or choose a file) → **Select** |
| **Target → Code type** | Open the dropdown and choose `DBSQL` (**not** Notebooks) |
| **Target → output folder** | Click 📁 → `Users` → `<your-user>` → `migration-partners` → `converted` → click `rehearsal_td` → **Select** |

✅ Check before going on: the name is spelled correctly, Source = `Teradata` with the folder `teradata_edw_marketing`, Target =
`DBSQL` with the folder `converted/rehearsal_td`.

☐ 🖱 Bottom right of the dialog, click **Create project**.
✅ The project opens and the list shows 6 files, from `01_ddl_edw_mkt.sql` to `06_v_kpi_campaigns.sql`.

☐ 🖱 Inside the project, click **Analyze all**. Wait about **1.5 to 2 min** without touching anything.
✅ The **Lineage** and **Report** views appear with content.
⚠️ If it looks the same after 4 min, reload the page (Cmd+R) and enter the project again.

☐ 🖱 Click **Convert all**. Wait about **5 to 8 min**. You can do something else in another tab meanwhile.
✅ All the files in the list turn to converted (green or with a check).
⚠️ If any turns red: click that file → read the reason → click **Convert** for that file only.

☐ 🖱 In the project's file list, click `05_sp_value_segmentation.sql`. The **diff** opens: on the left or in red is the
original, and on the right or in green is what Genie proposes.
✅ The table names appear in **two parts**, for example `EDW_MKT.SEGMENT_VALUE`, without `dwh_migration.`
in front. That is the "before". If they already show `dwh_migration.edw_mkt…`, it does not matter: live you will say "this time
it got it right, but without rules it is not guaranteed".

☐ 🖱 **Do not click Accept** in this project. It is only for showing. Close the diff.

### 2.3 · Create the BACKUP project (Teradata WITH skill) · ≈10 min

It is your safety net: if the live conversion is slow, you show this.

☐ 💻 If you do not have the terminal open from before, open one and paste:
```bash
cd <repo-folder> && export PROFILE=<profile> WAREHOUSE=<warehouse-id>
```

☐ 💻 Turn on the skill from the terminal:
```bash
setup/skill_on.sh teradata
```
✅ The terminal says `Skill migration-teradata INSTALLED at /Users/<your-user>/.assistant/skills/migration-teradata/SKILL.md`.

☐ 🖱 Check that Genie Code sees it:
1. top right, click the **Genie Code** icon;
2. click ⚙ **Settings** → **Skills**. If it was already open, close it and reopen it so it refreshes.

✅ `migration-teradata` appears and the yellow warning *"This skill's YAML frontmatter could not be parsed"* does **not** show.

☐ 🖱 Create the project:
1. in the left menu, click **Workspace** (so you start from the workspace page);
2. top left, click **+ New**;
3. in the dropdown, click **Migration project**. A dialog opens.

☐ 🖱 Fill in the dialog field by field:

| Field | What exactly you do |
|---|---|
| **Project name** | Delete anything there and type: `BACKUP - Teradata EDW (with skill)` |
| **Save project in** | Click 📁 → `Users` → `<your-user>` → `migration-partners` → click `projects` → **Select** |
| **Source → Code type** | Open the dropdown and choose `Teradata` |
| **Source → Files** | Click 📁 → `Users` → `<your-user>` → `migration-partners` → `source` → click **once** on the **folder** `teradata_edw_marketing` (do not go inside it or choose a file) → **Select** |
| **Target → Code type** | Open the dropdown and choose `DBSQL` (**not** Notebooks) |
| **Target → output folder** | Click 📁 → `Users` → `<your-user>` → `migration-partners` → `converted` → click `backup_td` → **Select** |

✅ Check before going on: the name is spelled correctly, Source = `Teradata` with the folder `teradata_edw_marketing`, Target =
`DBSQL` with the folder `converted/backup_td`.

☐ 🖱 Bottom right of the dialog, click **Create project**.
✅ The project opens and the list shows 6 files, from `01_ddl_edw_mkt.sql` to `06_v_kpi_campaigns.sql`.

☐ 🖱 Inside the project, click **Analyze all**. Wait about **1.5 to 2 min** without touching anything.
✅ The **Lineage** and **Report** views appear with content.
⚠️ If it looks the same after 4 min, reload the page (Cmd+R) and enter the project again.

☐ 🖱 Click **Convert all**. Wait about **5 to 8 min**. You can do something else in another tab meanwhile.
✅ All the files in the list turn to converted (green or with a check).
⚠️ If any turns red: click that file → read the reason → click **Convert** for that file only.

☐ 🖱 In the project's file list, click `05_sp_value_segmentation.sql`. The **diff** opens: on the left or in red is the
original, and on the right or in green is what Genie proposes.
✅ The names appear in **three parts**: `dwh_migration.edw_mkt.segment_value`.
⚠️ If they appear in two parts:
1. check in Genie Code → ⚙ Settings → Skills that `migration-teradata` is there and has no warning;
2. go back to the project, tick the box for `05_sp_value_segmentation.sql` → **Convert selected** → wait → open it
   again.

☐ 🖱 **Do not click Accept** here either: it is only for showing. Close the diff.

☐ 🖱 Inside the project, click **Report** → **Conversion summary**.
✅ The conversion summary appears. You will show it live while you wait for the live conversion.

☐ 💻 Turn the skill off:
```bash
setup/skill_off.sh
```
✅ The terminal says `Skill … REMOVED …` and `Done.`

### 2.4 · Create the CURSOR project without skill (the "before") · ≈5 min

There are two versions of the cursor already deployed in the catalog:

| Version | Procedure | File |
|---|---|---|
| **A · literal** | `dwh_migration.dwh_core.pkg_bonus_p_recalc_bonus_literal` (row-by-row loop) | `rewrite_oracle_cursor/01_literal_translation.sql` |
| **B · rewritten** | `dwh_migration.dwh_core.pkg_bonus_p_recalc_bonus` (set-based, one `MERGE`) | `rewrite_oracle_cursor/02_set_based_rewrite.sql` |

What you are looking for during preparation is that B is **the one Genie generates with the skill**. If it does not come out well, you use the one from the repo and that is
it.


☐ 💻 If you do not have the terminal open from before, open one and paste:
```bash
cd <repo-folder> && export PROFILE=<profile> WAREHOUSE=<warehouse-id>
```

☐ 🖱 Check that **no** skill is active:
1. top right, click the **Genie Code** icon (the assistant);
2. in the panel that opens, click ⚙ (**Settings**);
3. click **Skills**.

✅ The list is **empty**: `migration-teradata` and `migration-oracle` are not there.
⚠️ If there is one, remove it from the terminal:
```bash
setup/skill_off.sh
```
Close and reopen Settings → Skills. The list must now be empty.

☐ 🖱 Create the project:
1. in the left menu, click **Workspace** (so you start from the workspace page);
2. top left, click **+ New**;
3. in the dropdown, click **Migration project**. A dialog opens.

☐ 🖱 Fill in the dialog field by field:

| Field | What exactly you do |
|---|---|
| **Project name** | Delete anything there and type: `CURSOR - Oracle bonus (no skill)` |
| **Save project in** | Click the 📁 icon → `Users` → `<your-user>` → `migration-partners` → click `projects` → **Select** |
| **Source → Code type** | Open the dropdown and choose `Oracle` |
| **Source → Files** | Click 📁 → `Users` → `<your-user>` → `migration-partners` → `source` → click **once** on the **folder** `oracle_cursor_rewrite` (do not go inside it or choose a file) → **Select** |
| **Target → Code type** | Open the dropdown and choose `DBSQL` (**not** Notebooks) |
| **Target → output folder** | Click 📁 → `Users` → `<your-user>` → `migration-partners` → `converted` → click `cursor_no_skill` → **Select** |

✅ Check before going on: the name is spelled correctly, Source = `Oracle` with the folder `oracle_cursor_rewrite`, Target =
`DBSQL` with the folder `converted/cursor_no_skill`.

☐ 🖱 Bottom right of the dialog, click **Create project**.
✅ The project opens with 1 file: `11_pkg_loyalty_bonus.sql`.

☐ 🖱 Click **Convert all**. Wait about **2 to 4 min**. You can do something else in another tab meanwhile.
✅ All the files in the list turn to converted (green or with a check).
⚠️ If any turns red: click that file → read the reason → click **Convert** for that file only.

☐ 🖱 In the project's file list, click `11_pkg_loyalty_bonus.sql`. The **diff** opens: on the left or in red is the
original, and on the right or in green is what Genie proposes.

☐ 🖱 **Only look** at the green code. Did Genie generate a loop? Search with Cmd+F for `FOR`, `WHILE` and `LOOP`.
- **Yes, there is a loop** → take a screenshot (Cmd+Shift+4 and drag over the loop). Rename it on the desktop as
  `cursor_no_skill.png`. It is the "before" you will show.
- **No loop** (it already used set-based logic) → no problem. Live you will say "sometimes it gets it right without rules, but you cannot leave that to chance across 400 packages".

☐ 🖱 **Do not click Accept** here. Close the diff.

### 2.5 · Create the CURSOR project with skill (the "after") · ≈5 min

☐ 💻 Turn on the skill from the terminal:
```bash
setup/skill_on.sh oracle
```
✅ The terminal says `Skill migration-oracle INSTALLED at /Users/<your-user>/.assistant/skills/migration-oracle/SKILL.md`.

☐ 🖱 Check that Genie Code sees it:
1. top right, click the **Genie Code** icon;
2. click ⚙ **Settings** → **Skills**. If it was already open, close it and reopen it so it refreshes.

✅ `migration-oracle` appears and the yellow warning *"This skill's YAML frontmatter could not be parsed"* does **not** show.

☐ 🖱 Create the project:
1. in the left menu, click **Workspace** (so you start from the workspace page);
2. top left, click **+ New**;
3. in the dropdown, click **Migration project**. A dialog opens.

☐ 🖱 Fill in the dialog field by field:

| Field | What exactly you do |
|---|---|
| **Project name** | Delete anything there and type: `CURSOR - Oracle bonus (with skill)` |
| **Save project in** | Click the 📁 icon → `Users` → `<your-user>` → `migration-partners` → click `projects` → **Select** |
| **Source → Code type** | Open the dropdown and choose `Oracle` |
| **Source → Files** | Click 📁 → `Users` → `<your-user>` → `migration-partners` → `source` → click **once** on the **folder** `oracle_cursor_rewrite` (do not go inside it or choose a file) → **Select** |
| **Target → Code type** | Open the dropdown and choose `DBSQL` (**not** Notebooks) |
| **Target → output folder** | Click 📁 → `Users` → `<your-user>` → `migration-partners` → `converted` → click `cursor` → **Select** |

✅ Check before going on: the name is spelled correctly, Source = `Oracle` with the folder `oracle_cursor_rewrite`, Target =
`DBSQL` with the folder `converted/cursor`.

☐ 🖱 Bottom right of the dialog, click **Create project**.
✅ The project opens with 1 file: `11_pkg_loyalty_bonus.sql`.

☐ 🖱 Click **Convert all**. Wait about **2 to 4 min**. You can do something else in another tab meanwhile.
✅ All the files in the list turn to converted (green or with a check).
⚠️ If any turns red: click that file → read the reason → click **Convert** for that file only.

☐ 🖱 In the project's file list, click `11_pkg_loyalty_bonus.sql`. The **diff** opens: on the left or in red is the
original, and on the right or in green is what Genie proposes.

☐ 🖱 Check these three things in the green code. Use Cmd+F to search:
1. **no** `FOR … DO`, `WHILE` or `LOOP`;
2. **yes** there are `WITH` blocks, a `CASE` and **a single `MERGE`**;
3. the procedure is named exactly `dwh_migration.dwh_core.pkg_bonus_p_recalc_bonus`. Search for
   `CREATE OR REPLACE PROCEDURE`. If it has a different name, **write it down on paper**.

⚠️ If there is a loop even with the skill: **do not** click Accept. Jump to the end of step 2.6, to the point "Genie generated a loop even with the skill".

☐ 🖱 Click **Accept** in the diff. This way the converted file keeps Genie's code.

### 2.6 · Deploy Genie's cursor and check that it gives the same result · ≈5 min

☐ 🖱 Open the converted file in the SQL Editor:
1. left menu → **Workspace**;
2. `Users` → `<your-user>` → `migration-partners` → `converted` → `cursor`;
3. click the file inside it.

☐ 🖱 At the top, in the compute dropdown, choose **your serverless SQL warehouse**. Then click **Run all**.

This does **not calculate bonuses**: it only creates or replaces the procedure with Genie's code.
✅ It finishes without a red error.
⚠️ If an error appears:
1. click **Diagnose error**;
2. read the fix it proposes;
3. **Accept all**;
4. **Run all** again.

☐ 🖱 Open the measurement script:
1. left menu → **Workspace**;
2. `Users` → `<your-user>` → `migration-partners` → `rewrite_oracle_cursor`;
3. click `04_LIVE_DEMO.sql`;
4. at the top, choose the warehouse **your serverless SQL warehouse**.

☐ 🖱 If in step 2.5 you wrote down a different procedure name, change it on the line for **STEP 3**:
`CALL dwh_migration.dwh_core.pkg_bonus_p_recalc_bonus('202609');`. Save with Cmd+S.

☐ 🖱 Run the four steps one by one. For each one, put the mouse cursor **inside** the statement and press
**Cmd+Shift+Enter**:

| Which statement | What should appear |
|---|---|
| STEP 1 · `TRUNCATE TABLE …loyalty_bonus_literal;` | Takes 1 s |
| STEP 2 · `CALL …pkg_bonus_p_recalc_bonus_literal('202609', 10);` | ✅ Takes about **25 to 35 s** |
| STEP 3 · `CALL …pkg_bonus_p_recalc_bonus('202609');` | ✅ Takes about **3 to 6 s** |
| STEP 4 · `SELECT COUNT(*) AS customers_with_bonus_in_A …` | ✅ **Two equal numbers** (for example `6 | 6`) |

☐ Decide which version you use in the demo:
- **The two numbers are equal** → perfect. In the demo you run Genie's version.
- **They differ** → Genie changed the logic. Restore the good version from the repo:
  1. 🖱 **Workspace** → `migration-partners` → `rewrite_oracle_cursor` → `02_set_based_rewrite.sql`;
  2. choose the warehouse → **Run all**;
  3. go back to `04_LIVE_DEMO.sql` and repeat STEPS 1 to 4. Now they must come out equal.

  In the demo, if you like, say it: "this is why it always reconciles".
- **Genie generated a loop even with the skill** → do not deploy Genie's version:
  1. 🖱 **Workspace** → `migration-partners` → `rewrite_oracle_cursor` → `02_set_based_rewrite.sql`;
  2. choose the warehouse → **Run all**;
  3. check with STEPS 1 to 4 of `04_LIVE_DEMO.sql` that they come out equal.

☐ 💻 Turn off the skills (live you will use the Teradata one):
```bash
setup/skill_off.sh
```
✅ The terminal says `Skill … REMOVED …` and `Done.`

### 2.7 · Rehearsal (if you have time) · ~45 min

Do all of **PART 4** with the phone stopwatch, saying the lines out loud.

### 2.8 · When the preparation is done · 1 min

💻 In the terminal, to leave it ready for demo day. Remove the skills and empty what the demo creates:
```bash
setup/prepare_demo.sh
```
✅ Finishes with `READY TO START`.

🖱 If you did the rehearsal, delete the project you created live, `Migration - EDW Marketing (Teradata to DBSQL) - live`:
1. **Workspace** → `Users` → `<your-user>` → `migration-partners` → `projects`;
2. right-click that project → **Move to trash**.

**Do not** delete REHEARSAL, BACKUP or the two CURSOR projects.


---

## PART 3 · DEMO DAY, BEFORE YOU START

### 3.1 · 30 min before · Get it ready (1 command)

☐ 🖱 Go into the workspace.

☐ 💻 Run the preparation script (≈1 min). It does four things:
- starts the warehouse;
- removes the skills;
- empties what step 5 creates;
- checks that the data is there.

```bash
cd <repo-folder> && export PROFILE=<profile> WAREHOUSE=<warehouse-id>
setup/prepare_demo.sh
```
✅ Six lines with values (for example `staging customers Oracle (5000) | 5000`) and at the end `READY TO START`.
⚠️ If it says `ATTENTION: something is missing` → `setup/rebuild_all.sh --data-only` (15 to 20 min) with time to spare.

☐ 🖱 Browser zoom to **125%** (Cmd and +). Close email and Slack, or put them on Do Not Disturb.

### 3.2 · 15 min before · Open the 10 tabs

Open these tabs **in this order**. That way during the demo you only move one to the right each time:

**How each type of tab is opened** (Cmd+T for a new tab and paste the workspace URL,
`<workspace-url>`):
- **A `.sql` file in the SQL Editor:**
  1. left menu, **Workspace**;
  2. **Users** → `<your-user>` → `migration-partners` → the folder you need (for example `measure`);
  3. click the file;
  4. it opens in the editor; at the top, in the compute dropdown, choose **your serverless SQL warehouse**.
- **A folder:** left menu, **Workspace** → **Users** → `<your-user>` → `migration-partners` → navigate to the folder and stay there without opening any file.
- **A Migration Project:** **Workspace** → `migration-partners` → `projects` → click the project.

| Tab | What you open | For which step |
|---|---|---|
| **(1)** | SQL Editor with `migration-partners/measure/01_MEASURE_LIVE.sql`. At the top, warehouse = your serverless SQL warehouse | Step 1 |
| **(2)** | Workspace → folder `migration-partners/source/teradata_edw_marketing` | Step 2 |
| **(3)** | Workspace → folder `migration-partners/projects` (here you will create the live project) | Step 2 |
| **(4)** | Project `BACKUP - Teradata EDW (with skill)` | Step 3 |
| **(5)** | Project `REHEARSAL - Teradata EDW (no skill)` | Step 3 |
| **(6)** | Workspace → `source/oracle_cursor_rewrite/11_pkg_loyalty_bonus.sql` | Step 4 |
| **(7)** | Project `CURSOR - Oracle bonus (with skill)`, with the diff open | Step 4 |
| **(8)** | SQL Editor with `rewrite_oracle_cursor/04_LIVE_DEMO.sql`, warehouse chosen | Step 4 |
| **(9)** | SQL Editor with `move/01_MOVE_LIVE.sql`, warehouse chosen | Step 5 |
| **(10)** | SQL Editor with `validation/03_reconciliation_teradata.sql`, warehouse chosen | Step 5 |

Also, on the laptop:
- ☐ Finder open at `<repo-folder>/skills/migration-teradata/`, to upload `SKILL.md` live.
- ☐ The `cursor_no_skill.png` screenshot on the desktop, if you took it.
- ☐ A terminal with the `cd` and the `export` from PART 1 (step 1.1) already done. It is your plan B for the skill: `setup/skill_on.sh teradata`.

☐ **Warm-up** (avoids the slow first query):
- 🖱 in tab (1), put the cursor on the `SELECT` of STEP 1.3 and press **Cmd+Shift+Enter**;
- ✅ a table of objects with queries appears;
- **do not** run anything in tabs (8) or (9).

---

## PART 4 · THE DEMO (40 min)

**To run a SQL statement:** put the mouse cursor **inside** the statement and press **Cmd+Shift+Enter**.
That runs only that statement.

**Mention product status (GA, Beta) only in the roadmap part**, and check it beforehand in the Databricks documentation, because it changes.

### Intro (slides) (4 min) · ⏰ min 0 → 4

📽 Slide: *divider "A first wave, end to end"*
🗣 "Now we are going to see a real migration: a first wave, end to end, with realistic code and synthetic data.
The company is fictional, but the code is like the code you are going to come across."

📽 Slide: *map of the five steps*
🗣 "We are going to do it in five steps, the same ones you would do at a client:
- **one, measure**: what is in the source and what goes first;
- **two, map**: what depends on what;
- **three, convert** with the client's rules;
- **four, rewrite** what works row by row, which is where the budgets go;
- **and five, move the data and test** that it gives the same result as the source.

There are two sources: a marketing EDW on **Teradata**, which is the easy case, and a billing DWH on **Oracle
PL/SQL**, which is the hard one."

📽 Slide: *source → Databricks equivalences*
🗣 "Before we start, the mental map of where everything goes:
- the tables, to Delta in Unity Catalog;
- the SQL, to Databricks SQL;
- the macros and the procedures, to SQL procedures;
- the volatile tables and the UPDATE FROM, to subqueries and MERGE;
- the cursors, to set-based SQL;
- and BTEQ and the Oracle scheduler **are not converted: they are redesigned as Lakeflow Jobs**."

📽 Slide: *plan the migration*
🗣 "And it all starts with the assessment. Before converting a single line you have to know what there is, how much it weighs and in what order to migrate."

📽 Slide: *measure before converting* (Lakebridge Analyzer and Profiler → Genie Migrate → wave plan) · 1.5 min
🗣 "At a real client, that measurement does not start from zero. You have two Lakebridge tools, which is a project
that is open source from Databricks Labs.
- **The Analyzer** reads the exported code, without connecting to anything. It gives you the complexity of each object, from low to very
  high, the inventory and the dependencies. It reads more than thirty technologies, including ETL tools such as DataStage,
  SSIS or Talend.
- **The Profiler** does connect to the source, to Teradata, Oracle, SQL Server, Synapse, Snowflake, Redshift or BigQuery, and
  reads its activity: volumes, queries and usage patterns. It is the basis for sizing and for calculating the TCO.
- Then, already in the workspace, **Genie Migrate** analyzes each file, extracts the lineage and proposes batches.
- And what comes out of all this is **the wave plan**: what goes first, what is rewritten and what is retired.

In the demo I do it with SQL, so you can see what is measured and why. Let's go to the workspace."

> **About Lakebridge, in case they ask:**
> - It is a Databricks Labs project: it is offered as is (*AS-IS*), with no SLA or formal support; issues go to
>   GitHub Issues. What has support is Genie Migrate. Do not present it as part of Genie Migrate.
> - The Profiler is marked as *Experimental* in its documentation.
> - Installation: `databricks labs install lakebridge`. Then, `databricks labs lakebridge analyze` for the Analyzer, and
>   `databricks labs lakebridge configure-database-profiler` and `execute-database-profiler` for the Profiler.
> - Documentation: https://databrickslabs.github.io/lakebridge/ (Assessment, Profiler, Analyzer and *Which tool do I
>   use?*). Check there the sources and the status before the session, because they change.

---

### STEP 1 · MEASURE (4 min) · ⏰ min 4 → 8 · Tab (1)

🖱 Go to **tab (1)**: SQL Editor with `measure/01_MEASURE_LIVE.sql`.

🗣 "I use the same two sources you have just seen on the slide:
- **the code**, to see how much there is and how hard it is. It is what the Analyzer looks at;
- **the usage**, to see what is really queried and who queries it. It is what the Profiler looks at.

I have uploaded the legacy code to a Unity Catalog volume and I am going to analyze it with SQL."

#### Step 1.1 · Code inventory (1 min)

🖱 Cursor inside the `CREATE OR REPLACE TABLE … code_inventory` (below `-- STEP 1.1`) → **Cmd+Shift+Enter**.
✅ Takes about **10 s** and returns no table.

🗣 (while it runs) "This reads each code file with `read_files` and counts what makes a migration more expensive:
- cursors and loops;
- dynamic SQL;
- system dependencies, such as the scheduler or sending emails;
- proprietary syntax;
- BTEQ commands."

🖱 Cursor inside the `SELECT dialect, file, code_lines…` just below → **Cmd+Shift+Enter**.
✅ A table with 21 files appears. Point at these rows with the mouse:
- `06_pkg_billing.sql`: **4** loops or cursors, **3 · HIGH**;
- `11_pkg_loyalty_bonus.sql`: **4** loops or cursors, **3 · HIGH**;
- `monthly_marketing_chain.btq`: **11** BTEQ commands, **4 · REDESIGN**;
- the Teradata ones: almost all **1 · LOW** or **2 · MEDIUM**.

🗣 "Complexity is **measured, not opined**. These weights are indicative and get adjusted with the client, but they are the basis
for budgeting: a view is not the same as a package with four cursors."

#### Step 1.2 · By dialect (0.5 min)

🖱 Cursor in the `SELECT dialect, COUNT(*) AS files…` (below `-- STEP 1.2`) → **Cmd+Shift+Enter**.
✅ ORACLE PL/SQL has a score of about **104**; TERADATA, about **14**.

🗣 "First lesson: **not every source costs the same**. Procedural Oracle weighs about seven times more than Teradata, with roughly three times as many lines."

#### Step 1.3 · Real usage (1 min)

🖱 Cursor in the `SELECT platform, object_name, consumer…` (below `-- STEP 1.3`) → **Cmd+Shift+Enter**.
✅ At the very top `EDW_MKT.V_CURRENT_CUSTOMER` appears, with about **26,000** queries and **140** users (BI, Power BI).

🗣 "This is 90 days of the source query log. At a client you pull it with the Profiler, or by hand: from DBQL in
Teradata, from AWR or V$SQL in Oracle, or from `query_history` in Snowflake. Notice this: the BI tools query the marketing views all day, with 140
users. That is visible value."

#### Step 1.4 · Waves by domain (1 min)

🖱 Cursor in the long `WITH obj AS (…` (below `-- STEP 1.4`) → **Cmd+Shift+Enter**.
✅ Two rows:
- `Teradata · EDW marketing` | 0 high-complexity files | **WAVE 1 · convert with skill and test parity** | Redesign as Lakeflow Jobs
- `Oracle · DWH billing` | 4 high-complexity files | **WAVE 2+ · pilot a rewrite (cursor)…** | Redesign as Lakeflow Jobs

🗣 "And here I cross the code with the usage:
- **Marketing on Teradata** has nothing high-complexity and a lot of people use it: it is the **first wave**. Quick
  value and low risk.
- **Billing on Oracle** has four files with procedural logic: it goes later. First I do a **pilot with the hardest
  pattern**, the cursor, which we will see in step four.
- **The orchestration**, in both cases, is redesigned. It is not converted."

#### Step 1.5 · What is not migrated (0.5 min)

🖱 Cursor on the last `SELECT i.dialect, o AS object_name…` (below `-- STEP 1.5`) → **Cmd+Shift+Enter**.
✅ One row: `EDW_MKT.V_TOP_CAMPAIGNS_CHANNEL`.

🗣 "And this view has not been queried by anyone in 90 days. **What nobody uses, is not migrated**: it is retired. Every object you remove is money the client saves. Okay, I already know what goes in the first wave. Now I want to see its dependencies, and that I do inside Genie Migrate."

> **If you are running late:** skip 1.2 and 1.5. Say it out loud. STEP 1 has 4 min, because the Lakebridge slide takes
> 1.5.

---

### STEP 2 · MAP (5 min) · ⏰ min 8 → 13 · Tabs (2) and (3)

#### Step 2.1 · The legacy code (1 min)

🖱 **Tab (2)**: folder `source/teradata_edw_marketing`. Open `01_ddl_edw_mkt.sql`.
🗣 "This is real Teradata: `MULTISET`, `FALLBACK`, `PRIMARY INDEX`, `PARTITION BY RANGE_N`, `COLLECT STATISTICS`."

🖱 Go back and open `03_m_load_usage_monthly.sql`.
🗣 "A **macro** with parameters, `ZEROIFNULL`, and dates with `FORMAT`."

🖱 Go back and open `05_sp_value_segmentation.sql`.
🗣 "A procedure with `QUANTILE`, `ACTIVITY_COUNT` and an `EXIT HANDLER`."

#### Step 2.2 · Create the project (1 min)

🖱 **Tab (3)** → top left, **+ New** → **Migration project**. Fill in:

| Field | What you enter |
|---|---|
| Project name | `Migration - EDW Marketing (Teradata to DBSQL) - live` |
| Save project in | 📁 `migration-partners` → `projects` |
| Source → Code type | `Teradata` |
| Source → Files | 📁 `migration-partners` → `source` → **folder** `teradata_edw_marketing` |
| Target → Code type | `DBSQL` |
| Target → folder | 📁 `converted` → `live_td` |

🗣 (while you fill it in) "I tell it where the code comes from, which is Teradata, and where it goes, which is Databricks SQL. Notice
what the dialog says: *your source files never change*. The original code is never touched."

🖱 **Create project**.
✅ The project opens with the 6 files.

#### Step 2.3 · Analyze (1.5 min)

🖱 **Analyze all**.
🗣 (while it waits, 1 to 1.5 min) "Now it parses each statement: it looks at which objects each script creates, which ones it reads,
it calculates the dependencies and proposes a migration order. It is what a team used to do by hand with an Excel for
weeks."

⚠️ If after 2 min it has not finished: 🖱 **tab (4)** BACKUP → **Lineage**.
🗣 "I'll show you the one I have prepared, it is the same thing."

#### Step 2.4 · Lineage and Report (1.5 min)

🖱 Open **Lineage**.
🗣 (pointing) "The `01`, which are the tables, feeds everything. The `02`, the current customer view, is read by the `03` and the
`05`. The `06` reads the `04`. This is the input for the wave plan: **what is migrated together and in what order**."

🖱 Open **Report**.
🗣 "And the report: the percentage of statements analyzed and an important warning. There are objects that no script creates,
the staging tables. That is **the data load**, which has to exist before, and we will do it in step five. This
is exported with Export and you give it to the client."

> **If you are running late:** skip 2.1 and show only the `05`.

---

### STEP 3 · CONVERT WITH OUR OWN RULES (10 min) · ⏰ min 13 → 23

📽 (Optional, 30 s) Slide *convert and compare*. 🗣 "Choose, convert and compare: the team approves each conversion." Go back to the
browser.

#### Step 3.1 · Launch the conversion (1 min)

🖱 In the live project, tick the boxes for `02_v_current_customer`, `03_m_load_usage_monthly` and
`05_sp_value_segmentation` → **Convert selected**.
🗣 "I convert a small batch, as you would in the first week of a project. Underneath, Genie Code launches agents
in parallel. Each one converts its file, **compiles it against Databricks**, compares the intent with the original and,
if something fails, it gets fixed. It takes a few minutes. Meanwhile, I'll show you one I left converted."

#### Step 3.2 · While it waits: the "before" without rules (2 min)

🖱 **Tab (5)** REHEARSAL (no skill) → click the converted `05_sp_value_segmentation`. The diff opens: red is the
original, green is what Genie proposes.
🗣 (pointing)
- "`QUANTILE(10, …)` has been turned into `ntile`, which does the same thing in Databricks."
- "The macro, in the `03`, becomes `CREATE PROCEDURE … LANGUAGE SQL`."
- "But look at the names: `EDW_MKT.SEGMENT_VALUE`, in **two parts**. In Unity Catalog that does not exist: I need a catalog, a schema and a table. The conversion is correct, but **it does not follow the client's standards**. That is what the skills are for."

#### Step 3.3 · Install the skill live (2 min)

🖱 Top right, **Genie Code** → ⚙ **Settings** → **Skills** → **+ Add skill** → in Finder choose
`<repo-folder>/skills/migration-teradata/SKILL.md` → **Open**.
✅ `migration-teradata` appears, **without** the YAML yellow warning.
⚠️ If the warning appears or it fails: in the terminal, `setup/skill_on.sh teradata`.
🗣 "I'm doing it from the command line, which is how it is done on a team."

🖱 Open the `SKILL.md` (click the skill, or show it in Finder with preview).
🗣 "A skill is a text file with rules.
- At the top, the `name` and the `description`: Genie decides **when** to use it by reading the description.
- Below, the rules: three-part names in `dwh_migration`, macro to procedure, volatile to subquery, UPDATE
  FROM to MERGE, QUANTILE to NTILE.

This is how you work on a project: you convert a sample, look at which errors repeat, write **one rule for each
error** and reconvert only what is affected. The skill is **the partner's knowledge** and is reused at every client."

#### Step 3.4 · Review what was converted live and reconvert (3 min)

🖱 Go back to the **live project**.
✅ The 3 files have finished.
⚠️ If they have not finished: 🖱 tab (4) BACKUP → `05`.
🗣 "This one is already with the skill."

🖱 Click the converted `05` → look at the diff → **Accept**.
🗣 "I read the proposal and judge it. The partner is the one who approves. If I do not press Accept, it is not applied."

🖱 Tick only `05_sp_value_segmentation` → **Convert selected**. Now it converts with the skill, in the background.

#### Step 3.5 · The "after" with rules (2 min)

🖱 **Tab (4)** BACKUP (with skill) → converted `05`.
✅ The names appear as `dwh_migration.edw_mkt.segment_value`.
🗣 "And this is how it looks with the skill: three parts and the client's standards applied in every file. Nobody has to remember
this: the tool applies it every time. What we are reconverting live will end up the same. Now we go to the hard case."

> **If you are running late:** skip 3.2 and show the BACKUP (3.5) directly after installing the skill.

---

### STEP 4 · REWRITE THE LOGIC ROW BY ROW (5 min) · ⏰ min 23 → 28

#### Step 4.1 · The original (1 min) · Tab (6)

🖱 **Tab (6)**: `11_pkg_loyalty_bonus.sql`. Point at `FOR r IN c_cust LOOP`.
🗣 "This is classic Oracle: a cursor that walks through the customers **one by one**. Inside there are three `SELECT … INTO` and
an UPDATE or INSERT per customer, four database round trips per customer, and a COMMIT every 500. In Oracle
it worked. On a distributed engine, going row by row is the worst thing you can do."

#### Step 4.2 · What Genie did with the Oracle skill (1 min) · Tab (7)

🖱 **Tab (7)**: diff of the project `CURSOR - Oracle bonus (with skill)`.
🗣 (pointing) "Genie did not translate it: it **rewrote** it.
- Some `WITH` blocks that compute the aggregates for all customers at once.
- A `CASE` with the same business rules, in the same order.
- **A single MERGE**.

It did it this way because the Oracle skill has a rule, 4.b, that requires it."

If you have the `cursor_no_skill.png` screenshot, show it.
🗣 "And this is what came out without the skill: with the loop."

#### Step 4.3 · Measure it (2.5 min) · Tab (8)

🖱 **Tab (8)**: `04_LIVE_DEMO.sql`.

🖱 Cursor in the `TRUNCATE` (STEP 1) → **Cmd+Shift+Enter**.
✅ 1 s.
🗣 "I empty the results of the literal version."

🖱 Cursor in the `CALL …_literal('202609', 10)` (STEP 2) → **Cmd+Shift+Enter**.
✅ **About 25 to 35 s.** Talk while it runs.
🗣 "This is the **literal translation**: the same loop, carried over as is to Databricks. It compiles and gives the right result.
But I only asked for **10 customers**. Each loop runs three queries and a MERGE, about 3 seconds per customer.
For the 4,550 customers it would be about **three hours**."

🖱 Cursor in the `CALL dwh_migration.dwh_core.pkg_bonus_p_recalc_bonus('202609')` (STEP 3) → **Cmd+Shift+Enter**.
✅ **About 3 to 6 s.**
🗣 "And this is the rewritten one, with **the 4,550 customers**: a few seconds."

🖱 Cursor in the `SELECT COUNT(*) AS customers_with_bonus_in_A…` (STEP 4) → **Cmd+Shift+Enter**.
✅ **Two equal numbers**, for example `6 | 6`.
🗣 "And it gives **exactly the same**."

#### Step 4.4 · Message (0.5 min)

🗣 "Same result, orders of magnitude of difference. In procedural Oracle **you do not translate it: you rewrite it in sets and test it again**. You turn it into a rule of the skill, and each PL/SQL package is reviewed and budgeted separately. It is exactly what we saw when we measured: billing goes in a later wave, with a pilot like this one."

> **If you are running late:** skip 4.2 and say it out loud while STEP 2 runs.

---

### STEP 5 · MOVE THE DATA AND TEST PARITY (8 min) · ⏰ min 28 → 36

📽 Slide: *Lakeflow Connect* (30 s)
🗣 "To move the data, in production you have Lakeflow Connect. It connects to the source database and replicates with CDC, in a managed way."

📽 Slide: *Federation* (30 s)
🗣 "And while source and target coexist, with Lakehouse Federation you query the source without moving anything. In the demo I do
the initial bulk load, which is what is always done at the start: the source exports files and I load them."

#### Step 5.1 · What arrived from the source (1 min) · Tab (9)

🖱 **Tab (9)**: `move/01_MOVE_LIVE.sql`. Cursor on `LIST '/Volumes/…'` (STEP 5.1) → **Cmd+Shift+Enter**.
✅ 5 folders: `campaign`, `customer_hist`, `campaign_contact`, `invoice`, `daily_usage`.

🖱 Cursor on `SELECT * FROM … extraction_manifest` → **Cmd+Shift+Enter**.
✅ 5 rows. For example, `daily_usage` has **243,060** rows.
🗣 "These are the extracts that Teradata left in the landing zone, and their **manifest**: rows, a control sum and a hash of all the rows, **calculated at the source** when exporting. It is what is going to tell me whether everything arrived."

#### Step 5.2 · Load into Delta (2 min)

🖱 With the mouse, **select** from `CREATE SCHEMA IF NOT EXISTS dwh_migration.edw_load` to the end of the last
`COPY INTO … invoice … ;`. Press **Cmd+Enter**: it runs only what is selected.
✅ Takes about **20 to 30 s** and finishes without error.
⚠️ If Cmd+Enter does not run everything that is selected: put the cursor on each statement and press **Cmd+Shift+Enter** one at a time.
There are 11 statements, about 3 s each.
🗣 (while it runs) "I create the target tables with the already converted DDL and load with `COPY INTO`, with explicit types.
One important thing: `COPY INTO` is **idempotent**. If I run it again, it does not duplicate, because it only loads the new files.
In a migration you rerun it a lot."

#### Step 5.3 · Load checks (1.5 min)

🖱 Cursor in the `CREATE OR REPLACE TABLE … load_controls` (STEP 5.3) → **Cmd+Shift+Enter**. About 5 s.

🖱 Cursor in the `SELECT * FROM … load_controls` → **Cmd+Shift+Enter**.
✅ 5 rows, all **OK**: the rows, the sums and the hash match the source.
🗣 "What is in Delta against what the source says: same number of rows, same sum and **same hash of all the rows**. Not only are there the same rows: they are **the same rows**, value by value."

#### Step 5.4 · Parity of the converted code (2.5 min) · Tab (10)

🖱 **Tab (10)**: `validation/03_reconciliation_teradata.sql` → **Run** (or Cmd+Shift+Enter inside the query).
✅ 10 rows: **9 `OK`** and **1 `OK (tolerance)`**, the one for `usage_monthly 202609: total GB` (120,914.8 vs
120,914.9).
🗣 "And now what really matters to the business: **is the result the same?** Each check compares a converted object with an independent calculation over the data: the current customer view, the campaign sales to the cent, the
value deciles…
- Nine are exact.
- One is within tolerance: a tenth of a GB, because the original rounds each customer to three decimals before
  summing.

The tolerances are **agreed with the business before converting, not after**. The tool validates that the code
compiles; **confidence comes from reconciling**."

#### Step 5.5 · The decision (0.5 min) · Tab (9)

🖱 Go back to **tab (9)**. Cursor on the last `SELECT COUNT(*) AS load_controls…` (STEP 5.5) →
**Cmd+Shift+Enter**.
✅ `5 | 5 | 0 | GO (if the parity from step 5.4 is 10/10)`.
🗣 "And that is how a first wave ends: with a decision based on evidence.
- **GO**: we scale up to the next domain.
- **ADJUST**: there is a KO with a known cause and the rule is fixed.
- **STOP**: there is a KO with no explanation and the source is not switched off.

This is what gets sold: a first wave with a decision at the end."

> **If you are running late:** skip 5.1 (say it out loud) and 5.5.

---

### What comes next and close (slides) (4 min) · ⏰ min 36 → 40

📽 Slide: *status table* (2 min)
🗣 "What is available and what is coming (status as of Dec 2, 2026; check it in the documentation before saying it).
- **Available**: the SQL conversion to Databricks SQL from seven data warehouses; Lakehouse Federation; and
  Lakeflow Connect, including the SQL Server, Oracle and Teradata connectors.
- **In Beta**: the analysis and the lineage we have seen, the target of PySpark notebooks, T-SQL to Lakeflow pipelines
  and Informatica PowerCenter.
- And **more ETL sources are coming**, with no date set."

📽 The three roadmap slides of the tool (20 s each)
🗣 "The waves, in the tool." · "Several input dialects and own skills." · "Converts, checks and reviews until it passes the checks."

📽 Slide: *three ideas* (1 min)
🗣 "If you keep three ideas:
- **one, no big bang**: measure, pick a bounded first wave and decide with evidence;
- **two, convert with your own rules**: the skills are your knowledge, reusable at every client;
- **and three, parity is proven**: checks on the data before scaling up.

Leave your questions in the chat and we'll see them now."

Open the floor for questions. The short answers are right below.

📽 When the questions are over, slide: *the demo kit* (public repository, 0.5 min)
🗣 "And the most important thing: everything you have seen is in a public repository,
github.com/antipodas/dwh-migration-databricks. I am pasting it into the chat now.

Take the full case with you: the source code in Teradata and in Oracle, the two example skills, the synthetic data and
the parity checks.

It is set up with one command, setup/rebuild_all.sh, in about twenty minutes. And DEMO_SCRIPT.md walks you through the demo
step by step, with what is said at each moment.

You need Unity Catalog, a serverless SQL warehouse, Genie Code with Migration Projects enabled and the Databricks CLI. And to
measure a real client's source, you have Lakebridge: databrickslabs.github.io/lakebridge.

Try it with one or two clients."

🖱 Paste in the chat: `https://github.com/antipodas/dwh-migration-databricks`

---

### Questions you will probably get (short answers)

| Question | Answer |
|---|---|
| Which sources does it support? | "Seven data warehouses: SQL Server, Synapse, Teradata, Oracle, Snowflake, Redshift and BigQuery. Informatica PowerCenter is in Beta." |
| Cloudera, Hadoop, Hive? | "Today it is not a source for Genie Migrate. What you can already do is measure it: Lakebridge's Analyzer reads Hive, Impala, Oozie, Pig and Sqoop. Most Hive workloads run on Databricks with little refactoring, and the metastore is upgraded to Unity Catalog or federated." |
| DataStage, SSIS, Alteryx? | "Converting them with Genie Migrate, not today. Measuring them, yes: Lakebridge's Analyzer reads them and gives the inventory and the complexity." |
| Lakebridge or Genie Migrate? | "Genie Migrate is the product: it is inside the workspace and it is supported. Lakebridge is open source, from Databricks Labs, with no SLA. It is mostly used at the start, to measure the source with the Analyzer and the Profiler." |
| How do you prove it gives the same result? | "With checks like these, which are in the kit: each converted object against an independent calculation, with rows, sums and hash. Tolerances are agreed with the business before converting. If you want something ready-made, Lakebridge also has a Reconcile, open source, which compares source and Databricks at schema, row and column level." |
| How much does a migration cost, or how do I estimate it? | "By measuring, not guessing: the source profile and the code inventory, with Lakebridge's Profiler and Analyzer; the lineage, in Genie Migrate; and a converted sample. With that you size the first wave and extrapolate the rest. For the target cost, you size it with the Databricks account team." |
| Can I repeat this demo? | "Yes: github.com/antipodas/dwh-migration-databricks, with the code, the skills, the synthetic data and the checks." |

---

## PART 5 · IF SOMETHING GOES WRONG

| What happens | What you do | What you say (if you are live) |
|---|---|---|
| **Migration project** does not appear in + New | Turn on the preview: avatar (top right) → **Settings** → **Previews** → search for `Migration Projects` → *Migration Projects Experimental Features* to **On** → reload the page (Cmd+R). If it still does not appear, do steps 1, 4 and 5 only with the SQL Editor, and steps 2 and 3 with screenshots | "I'll show you with the project already set up" |
| *Analyze* takes more than 3 min | Open tab (4) BACKUP → **Lineage** and **Report** | "While it finishes, I'll show you the one I prepared: it is exactly the same" |
| *Convert* queued for more than 4 min | Tab (4) BACKUP → open the converted `05` | "The first batch of the day takes a while to start; here you have it already converted" |
| A file turns red when converting | Click the file → read the reason → **Convert** that file again | "This also happens on real projects: read the reason, fix it and rerun" |
| YAML warning when uploading the skill | Use plan B: 💻 `setup/skill_on.sh teradata` | "I upload it from the command line, which is how it would be done on a team" |
| The skill is not applied | Settings → Skills: it must be on, with no warning, and the file must be named exactly `SKILL.md` | · |
| Error when running converted code | Press **Diagnose error** → **Accept** | "Genie Code proposes the fix and asks your permission before applying it" |
| `TRANSACTION_NOT_SUPPORTED` | 💻 `setup/run.sh setup/02_enable_catalog_commits.sql setup/04_bonus_catalog_commits.sql` | · |
| `TABLE_OR_VIEW_NOT_FOUND` (cannot find `dwh_migration.…`) | Is `rebuild_all.sh` running? Wait for it to finish. If it is not running, the catalog is missing: 💻 `setup/rebuild_all.sh --data-only` (15 to 20 min; keeps the projects) | · |
| `COPY INTO` says 0 rows | You have not reset. In the terminal: `setup/prepare_demo.sh`. Then repeat STEPS 5.2 and 5.3 in tab (9) | "Notice it does not duplicate: COPY INTO is idempotent" (take advantage of it!) |
| `read_files` fails in Measure | 🖱 `SELECT * FROM dwh_migration.source_meta.code_inventory;` (it was saved from the rehearsal) | · |
| The warehouse does not start | Use any other serverless warehouse in the workspace, or create one: SQL Warehouses → Create → Serverless, Small, with **Auto stop in 10 minutes** | "Give me a second, I'm starting the compute" |

**If on demo day the data is broken and you no longer have time to rebuild the projects:**

💻
```bash
setup/teardown.sh --data-only && setup/rebuild_all.sh --data-only
```
It does the same as PART 1, but **does not delete the folder or the projects**. It takes 15 to 20 min. Then run
`setup/prepare_demo.sh`.
