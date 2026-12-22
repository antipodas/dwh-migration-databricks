# Guion de la demo: migrar un DWH a Databricks con Genie Migrate

Guía paso a paso para montar, preparar y presentar la demo de este repositorio. La empresa es ficticia y todos los
datos son sintéticos.

En todo el documento:
- `<tu-usuario>` es tu usuario del workspace (p. ej. `nombre.apellido@empresa.com`);
- `<url-del-workspace>` es la URL de tu workspace;
- `<perfil>` es el perfil de la Databricks CLI;
- `<id-del-warehouse>` es el id de tu SQL warehouse serverless;
- `<carpeta-del-repo>` es donde has clonado este repositorio.

## EN QUÉ ORDEN HACES LAS COSAS

| Cuándo | Qué | Parte |
|---|---|---|
| **La víspera, lo primero** | Borrar todo y montarlo de cero (2 comandos, ~20 min) | **PARTE 1** |
| **La víspera, después** | Crear los proyectos en el navegador (~45 min) | **PARTE 2** |
| **El día de la demo, 30 min antes** | 1 comando y abrir las pestañas | **PARTE 3** |
| **Durante la demo (40 min)** | La demo | **PARTE 4** |
| Si algo falla | Qué hacer | **PARTE 5** |

Símbolos:
- 💻 = pega esto en la terminal del portátil;
- 🖱 = haz esto en el navegador;
- 📽 = pon esta slide;
- 🗣 = dilo;
- ✅ = esto es lo que tiene que salir;
- ⚠️ = si no sale.

Necesitas: un workspace con Unity Catalog, un SQL warehouse serverless, permiso para crear un catálogo, la
Databricks CLI con un perfil del workspace y [`uv`](https://docs.astral.sh/uv/).

---

## PARTE 1 · BORRAR TODO Y EMPEZAR DE CERO (la víspera, lo primero · ~20 min)

Esto lo deja todo como nuevo. Borra **todo** lo de esta demo en el workspace:
- el catálogo `migracion_dwh` entero: datos, tablas, vistas, procedimientos y volúmenes;
- la carpeta `migracion-partners` entera: el kit, lo convertido y **los Migration Projects**;
- las skills `migracion-teradata` y `migracion-oracle`.

No toca nada que no sea de la demo: ni el warehouse, ni otros catálogos, ni otras carpetas.

**1.1** 💻 Abre una terminal y pega esto. Deja esta terminal abierta mientras preparas la demo:
```bash
cd <carpeta-del-repo> && export PROFILE=<perfil> WAREHOUSE=<id-del-warehouse>
```

**1.2** 💻 Borra todo:
```bash
setup/borrar_todo.sh
```
Te enseña lo que va a borrar y te pide confirmación. Escribe `BORRAR` y pulsa Enter.
✅ Salen estas líneas:
- `OK skills quitadas`
- `OK catalogo migracion_dwh borrado`
- `OK carpeta /Users/<tu-usuario>/migracion-partners borrada`
- `Hecho.`

Si alguna dice `-- … no existia`, también está bien: es que ya no estaba.

**1.3** 💻 Móntalo todo de cero:
```bash
setup/recrear_todo.sh
```
Tarda **15 a 20 min**. Va diciendo `=== [hora] 1/8 …` hasta `8/8`. En el `3/8` se queda unos 10 min sin decir nada: es
normal, no lo cortes.
⚠️ **Mientras corre, no toques nada de la demo en el navegador.**
✅ Al final salen 20 líneas que terminan en `OK` (una en `OK (tolerancia)`) y:
```
LISTO: 20 controles OK y 0 KO.
```
⚠️ Si sale `ATENCION`: abre el log que indica en la primera línea (`/tmp/recrear_demo_….log`), busca `FAILED`
y revisa el error.

Ya tienes datos, código y scripts. Lo único que falta son los proyectos, que se crean a mano en la PARTE 2.

---

## PARTE 2 · LA VÍSPERA: CREAR LOS PROYECTOS (~45 min, casi todo esperando)

### 2.1 · Comprobar el workspace · 2 min

🖱 Abre `<url-del-workspace>`.

🖱 Arriba a la derecha, clic en tu **avatar** → **Settings** → en el menú de la izquierda, **Previews** → en el buscador
escribe `Migration Projects`.
✅ *Migration Projects Experimental Features* está en **On**. Si está en Off, ponlo en On y recarga la página (Cmd+R).

🖱 Menú de la izquierda → **Workspace** → arriba a la izquierda, **+ New**.
✅ En el desplegable sale **Migration project**. Cierra el desplegable sin elegir nada (tecla Esc).

### 2.2 · Crear el proyecto ENSAYO (Teradata SIN skill) · ≈10 min

Sirve para enseñar el "antes": cómo convierte Genie cuando no le das reglas.

☐ 💻 Si no tienes la terminal abierta de antes, abre una y pega:
```bash
cd <carpeta-del-repo> && export PROFILE=<perfil> WAREHOUSE=<id-del-warehouse>
```

☐ 🖱 Comprueba que **no** hay ninguna skill activa:
1. arriba a la derecha, clic en el icono de **Genie Code** (el asistente);
2. en el panel que se abre, clic en ⚙ (**Settings**);
3. clic en **Skills**.

✅ La lista está **vacía**: no está `migracion-teradata` ni `migracion-oracle`.
⚠️ Si hay alguna, quítala desde la terminal:
```bash
setup/skill_off.sh
```
Cierra y vuelve a abrir Settings → Skills. Ahora la lista tiene que estar vacía.

☐ 🖱 Crea el proyecto:
1. en el menú de la izquierda, clic en **Workspace** (así empiezas desde la página del workspace);
2. arriba a la izquierda, clic en **+ New**;
3. en el desplegable, clic en **Migration project**. Se abre un diálogo.

☐ 🖱 Rellena el diálogo campo a campo:

| Campo | Qué haces exactamente |
|---|---|
| **Project name** | Borra lo que haya y escribe: `ENSAYO - Teradata EDW (sin skill)` |
| **Save project in** | Clic en el icono 📁 → `Users` → `<tu-usuario>` → `migracion-partners` → clic en `proyectos` → **Select** |
| **Source → Code type** | Abre el desplegable y elige `Teradata` |
| **Source → Files** | Clic en 📁 → `Users` → `<tu-usuario>` → `migracion-partners` → `source` → clic **una vez** en la **carpeta** `teradata_edw_marketing` (no entres dentro ni elijas un fichero) → **Select** |
| **Target → Code type** | Abre el desplegable y elige `DBSQL` (**no** Notebooks) |
| **Target → carpeta de salida** | Clic en 📁 → `Users` → `<tu-usuario>` → `migracion-partners` → `converted` → clic en `ensayo_td` → **Select** |

✅ Revisa antes de seguir: el nombre está bien escrito, Source = `Teradata` con la carpeta `teradata_edw_marketing`, Target =
`DBSQL` con la carpeta `converted/ensayo_td`.

☐ 🖱 Abajo a la derecha del diálogo, clic en **Create project**.
✅ Se abre el proyecto y en la lista salen 6 ficheros, de `01_ddl_edw_mkt.sql` a `06_v_kpi_campanas.sql`.

☐ 🖱 Dentro del proyecto, clic en **Analyze all**. Espera unos **1,5 a 2 min** sin tocar nada.
✅ Aparecen las vistas **Lineage** y **Report** con contenido.
⚠️ Si a los 4 min sigue igual, recarga la página (Cmd+R) y vuelve a entrar en el proyecto.

☐ 🖱 Clic en **Convert all**. Espera unos **5 a 8 min**. Puedes ir haciendo otra cosa en otra pestaña.
✅ Todos los ficheros de la lista pasan a convertidos (en verde o con check).
⚠️ Si alguno sale en rojo: clic en ese fichero → lee el motivo → clic en **Convert** solo para ese fichero.

☐ 🖱 En la lista de ficheros del proyecto, clic en `05_sp_segmentacion_valor.sql`. Se abre el **diff**: a la izquierda o en rojo está el
original, y a la derecha o en verde lo que propone Genie.
✅ Los nombres de tablas salen en **dos partes**, por ejemplo `EDW_MKT.SEGMENTO_VALOR`, sin `migracion_dwh.`
delante. Ése es el "antes". Si ya salen con `migracion_dwh.edw_mkt…`, no pasa nada: en directo dirás "esta vez ha
acertado, pero sin reglas no está garantizado".

☐ 🖱 **No pulses Accept** en este proyecto. Solo es para enseñarlo. Cierra el diff.

### 2.3 · Crear el proyecto BACKUP (Teradata CON skill) · ≈10 min

Es tu red de seguridad: si la conversión en directo tarda, enseñas esto.

☐ 💻 Si no tienes la terminal abierta de antes, abre una y pega:
```bash
cd <carpeta-del-repo> && export PROFILE=<perfil> WAREHOUSE=<id-del-warehouse>
```

☐ 💻 Activa la skill desde la terminal:
```bash
setup/skill_on.sh teradata
```
✅ La terminal dice `Skill migracion-teradata INSTALADA en /Users/<tu-usuario>/.assistant/skills/migracion-teradata/SKILL.md`.

☐ 🖱 Comprueba que Genie Code la ve:
1. arriba a la derecha, clic en el icono de **Genie Code**;
2. clic en ⚙ **Settings** → **Skills**. Si ya estaba abierto, ciérralo y ábrelo para que se refresque.

✅ Aparece `migracion-teradata` y **no** sale el aviso amarillo *"This skill's YAML frontmatter could not be parsed"*.

☐ 🖱 Crea el proyecto:
1. en el menú de la izquierda, clic en **Workspace** (así empiezas desde la página del workspace);
2. arriba a la izquierda, clic en **+ New**;
3. en el desplegable, clic en **Migration project**. Se abre un diálogo.

☐ 🖱 Rellena el diálogo campo a campo:

| Campo | Qué haces exactamente |
|---|---|
| **Project name** | Borra lo que haya y escribe: `BACKUP - Teradata EDW (con skill)` |
| **Save project in** | Clic en el icono 📁 → `Users` → `<tu-usuario>` → `migracion-partners` → clic en `proyectos` → **Select** |
| **Source → Code type** | Abre el desplegable y elige `Teradata` |
| **Source → Files** | Clic en 📁 → `Users` → `<tu-usuario>` → `migracion-partners` → `source` → clic **una vez** en la **carpeta** `teradata_edw_marketing` (no entres dentro ni elijas un fichero) → **Select** |
| **Target → Code type** | Abre el desplegable y elige `DBSQL` (**no** Notebooks) |
| **Target → carpeta de salida** | Clic en 📁 → `Users` → `<tu-usuario>` → `migracion-partners` → `converted` → clic en `backup_td` → **Select** |

✅ Revisa antes de seguir: el nombre está bien escrito, Source = `Teradata` con la carpeta `teradata_edw_marketing`, Target =
`DBSQL` con la carpeta `converted/backup_td`.

☐ 🖱 Abajo a la derecha del diálogo, clic en **Create project**.
✅ Se abre el proyecto y en la lista salen 6 ficheros, de `01_ddl_edw_mkt.sql` a `06_v_kpi_campanas.sql`.

☐ 🖱 Dentro del proyecto, clic en **Analyze all**. Espera unos **1,5 a 2 min** sin tocar nada.
✅ Aparecen las vistas **Lineage** y **Report** con contenido.
⚠️ Si a los 4 min sigue igual, recarga la página (Cmd+R) y vuelve a entrar en el proyecto.

☐ 🖱 Clic en **Convert all**. Espera unos **5 a 8 min**. Puedes ir haciendo otra cosa en otra pestaña.
✅ Todos los ficheros de la lista pasan a convertidos (en verde o con check).
⚠️ Si alguno sale en rojo: clic en ese fichero → lee el motivo → clic en **Convert** solo para ese fichero.

☐ 🖱 En la lista de ficheros del proyecto, clic en `05_sp_segmentacion_valor.sql`. Se abre el **diff**: a la izquierda o en rojo está el
original, y a la derecha o en verde lo que propone Genie.
✅ Los nombres salen en **tres partes**: `migracion_dwh.edw_mkt.segmento_valor`.
⚠️ Si salen en dos partes:
1. comprueba en Genie Code → ⚙ Settings → Skills que `migracion-teradata` está y sin aviso;
2. vuelve al proyecto, marca la casilla de `05_sp_segmentacion_valor.sql` → **Convert selected** → espera → ábrelo
   otra vez.

☐ 🖱 **No pulses Accept** aquí tampoco: es solo para enseñarlo. Cierra el diff.

☐ 🖱 Dentro del proyecto, clic en **Report** → **Conversion summary**.
✅ Sale el resumen de la conversión. Lo enseñarás en directo mientras esperas a la conversión en vivo.

☐ 💻 Apaga la skill:
```bash
setup/skill_off.sh
```
✅ La terminal dice `Skill … QUITADA …` y `Hecho.`

### 2.4 · Crear el proyecto CURSOR sin skill (el "antes") · ≈5 min

Hay dos versiones del cursor ya desplegadas en el catálogo:

| Versión | Procedimiento | Fichero |
|---|---|---|
| **A · literal** | `migracion_dwh.dwh_core.pkg_bonos_p_recalcula_bonos_literal` (bucle fila a fila) | `rewrite_oracle_cursor/01_traduccion_literal.sql` |
| **B · reescrita** | `migracion_dwh.dwh_core.pkg_bonos_p_recalcula_bonos` (en conjuntos, un `MERGE`) | `rewrite_oracle_cursor/02_reescritura_set_based.sql` |

Lo que buscas en la preparación es que la B sea **la que genere Genie con la skill**. Si no sale bien, usas la del repo y ya
está.


☐ 💻 Si no tienes la terminal abierta de antes, abre una y pega:
```bash
cd <carpeta-del-repo> && export PROFILE=<perfil> WAREHOUSE=<id-del-warehouse>
```

☐ 🖱 Comprueba que **no** hay ninguna skill activa:
1. arriba a la derecha, clic en el icono de **Genie Code** (el asistente);
2. en el panel que se abre, clic en ⚙ (**Settings**);
3. clic en **Skills**.

✅ La lista está **vacía**: no está `migracion-teradata` ni `migracion-oracle`.
⚠️ Si hay alguna, quítala desde la terminal:
```bash
setup/skill_off.sh
```
Cierra y vuelve a abrir Settings → Skills. Ahora la lista tiene que estar vacía.

☐ 🖱 Crea el proyecto:
1. en el menú de la izquierda, clic en **Workspace** (así empiezas desde la página del workspace);
2. arriba a la izquierda, clic en **+ New**;
3. en el desplegable, clic en **Migration project**. Se abre un diálogo.

☐ 🖱 Rellena el diálogo campo a campo:

| Campo | Qué haces exactamente |
|---|---|
| **Project name** | Borra lo que haya y escribe: `CURSOR - Oracle bonos (sin skill)` |
| **Save project in** | Clic en el icono 📁 → `Users` → `<tu-usuario>` → `migracion-partners` → clic en `proyectos` → **Select** |
| **Source → Code type** | Abre el desplegable y elige `Oracle` |
| **Source → Files** | Clic en 📁 → `Users` → `<tu-usuario>` → `migracion-partners` → `source` → clic **una vez** en la **carpeta** `oracle_cursor_reescritura` (no entres dentro ni elijas un fichero) → **Select** |
| **Target → Code type** | Abre el desplegable y elige `DBSQL` (**no** Notebooks) |
| **Target → carpeta de salida** | Clic en 📁 → `Users` → `<tu-usuario>` → `migracion-partners` → `converted` → clic en `cursor_sin_skill` → **Select** |

✅ Revisa antes de seguir: el nombre está bien escrito, Source = `Oracle` con la carpeta `oracle_cursor_reescritura`, Target =
`DBSQL` con la carpeta `converted/cursor_sin_skill`.

☐ 🖱 Abajo a la derecha del diálogo, clic en **Create project**.
✅ Se abre el proyecto con 1 fichero: `11_pkg_bonos_fidelizacion.sql`.

☐ 🖱 Clic en **Convert all**. Espera unos **2 a 4 min**. Puedes ir haciendo otra cosa en otra pestaña.
✅ Todos los ficheros de la lista pasan a convertidos (en verde o con check).
⚠️ Si alguno sale en rojo: clic en ese fichero → lee el motivo → clic en **Convert** solo para ese fichero.

☐ 🖱 En la lista de ficheros del proyecto, clic en `11_pkg_bonos_fidelizacion.sql`. Se abre el **diff**: a la izquierda o en rojo está el
original, y a la derecha o en verde lo que propone Genie.

☐ 🖱 **Solo mira** el código verde. ¿Genie ha generado un bucle? Busca con Cmd+F `FOR`, `WHILE` y `LOOP`.
- **Sí hay bucle** → haz una captura (Cmd+Shift+4 y arrastra sobre el bucle). Renómbrala en el escritorio como
  `cursor_sin_skill.png`. Es el "antes" que enseñarás.
- **No hay bucle** (ya ha hecho conjuntos) → no pasa nada. En directo dirás "a veces acierta sin reglas, pero no lo
  puedes dejar al azar en 400 paquetes".

☐ 🖱 **No pulses Accept** aquí. Cierra el diff.

### 2.5 · Crear el proyecto CURSOR con skill (el "después") · ≈5 min

☐ 💻 Activa la skill desde la terminal:
```bash
setup/skill_on.sh oracle
```
✅ La terminal dice `Skill migracion-oracle INSTALADA en /Users/<tu-usuario>/.assistant/skills/migracion-oracle/SKILL.md`.

☐ 🖱 Comprueba que Genie Code la ve:
1. arriba a la derecha, clic en el icono de **Genie Code**;
2. clic en ⚙ **Settings** → **Skills**. Si ya estaba abierto, ciérralo y ábrelo para que se refresque.

✅ Aparece `migracion-oracle` y **no** sale el aviso amarillo *"This skill's YAML frontmatter could not be parsed"*.

☐ 🖱 Crea el proyecto:
1. en el menú de la izquierda, clic en **Workspace** (así empiezas desde la página del workspace);
2. arriba a la izquierda, clic en **+ New**;
3. en el desplegable, clic en **Migration project**. Se abre un diálogo.

☐ 🖱 Rellena el diálogo campo a campo:

| Campo | Qué haces exactamente |
|---|---|
| **Project name** | Borra lo que haya y escribe: `CURSOR - Oracle bonos (con skill)` |
| **Save project in** | Clic en el icono 📁 → `Users` → `<tu-usuario>` → `migracion-partners` → clic en `proyectos` → **Select** |
| **Source → Code type** | Abre el desplegable y elige `Oracle` |
| **Source → Files** | Clic en 📁 → `Users` → `<tu-usuario>` → `migracion-partners` → `source` → clic **una vez** en la **carpeta** `oracle_cursor_reescritura` (no entres dentro ni elijas un fichero) → **Select** |
| **Target → Code type** | Abre el desplegable y elige `DBSQL` (**no** Notebooks) |
| **Target → carpeta de salida** | Clic en 📁 → `Users` → `<tu-usuario>` → `migracion-partners` → `converted` → clic en `cursor` → **Select** |

✅ Revisa antes de seguir: el nombre está bien escrito, Source = `Oracle` con la carpeta `oracle_cursor_reescritura`, Target =
`DBSQL` con la carpeta `converted/cursor`.

☐ 🖱 Abajo a la derecha del diálogo, clic en **Create project**.
✅ Se abre el proyecto con 1 fichero: `11_pkg_bonos_fidelizacion.sql`.

☐ 🖱 Clic en **Convert all**. Espera unos **2 a 4 min**. Puedes ir haciendo otra cosa en otra pestaña.
✅ Todos los ficheros de la lista pasan a convertidos (en verde o con check).
⚠️ Si alguno sale en rojo: clic en ese fichero → lee el motivo → clic en **Convert** solo para ese fichero.

☐ 🖱 En la lista de ficheros del proyecto, clic en `11_pkg_bonos_fidelizacion.sql`. Se abre el **diff**: a la izquierda o en rojo está el
original, y a la derecha o en verde lo que propone Genie.

☐ 🖱 Comprueba estas tres cosas en el código verde. Usa Cmd+F para buscar:
1. **no** hay `FOR … DO`, `WHILE` ni `LOOP`;
2. **sí** hay bloques `WITH`, un `CASE` y **un solo `MERGE`**;
3. el procedimiento se llama exactamente `migracion_dwh.dwh_core.pkg_bonos_p_recalcula_bonos`. Busca
   `CREATE OR REPLACE PROCEDURE`. Si tiene otro nombre, **apúntalo en un papel**.

⚠️ Si hay bucle aunque tenga la skill: **no** pulses Accept. Salta al final del paso 2.6, al punto "Genie generó un bucle".

☐ 🖱 Pulsa **Accept** en el diff. Así el fichero convertido se queda con el código de Genie.

### 2.6 · Desplegar el cursor de Genie y comprobar que da lo mismo · ≈5 min

☐ 🖱 Abre el fichero convertido en el SQL Editor:
1. menú de la izquierda → **Workspace**;
2. `Users` → `<tu-usuario>` → `migracion-partners` → `converted` → `cursor`;
3. clic en el fichero que hay dentro.

☐ 🖱 Arriba, en el desplegable de compute, elige **tu SQL warehouse serverless**. Después clic en **Run all**.

Esto **no calcula bonos**: solo crea o reemplaza el procedimiento con el código de Genie.
✅ Termina sin error en rojo.
⚠️ Si sale error:
1. clic en **Diagnose error**;
2. lee el arreglo que propone;
3. **Accept all**;
4. **Run all** otra vez.

☐ 🖱 Abre el script de la medición:
1. menú de la izquierda → **Workspace**;
2. `Users` → `<tu-usuario>` → `migracion-partners` → `rewrite_oracle_cursor`;
3. clic en `04_DEMO_EN_VIVO.sql`;
4. arriba, elige el warehouse **tu SQL warehouse serverless**.

☐ 🖱 Si en el paso 2.5 apuntaste un nombre de procedimiento distinto, cámbialo en la línea del **PASO 3**:
`CALL migracion_dwh.dwh_core.pkg_bonos_p_recalcula_bonos('202609');`. Guarda con Cmd+S.

☐ 🖱 Ejecuta los cuatro pasos uno a uno. Para cada uno, pon el cursor del ratón **dentro** de la sentencia y pulsa
**Cmd+Shift+Enter**:

| Qué sentencia | Qué tiene que salir |
|---|---|
| PASO 1 · `TRUNCATE TABLE …bono_fidelizacion_literal;` | Tarda 1 s |
| PASO 2 · `CALL …pkg_bonos_p_recalcula_bonos_literal('202609', 10);` | ✅ Tarda unos **25 a 35 s** |
| PASO 3 · `CALL …pkg_bonos_p_recalcula_bonos('202609');` | ✅ Tarda unos **3 a 6 s** |
| PASO 4 · `SELECT COUNT(*) AS clientes_con_bono_en_A …` | ✅ **Dos números iguales** (por ejemplo `6 | 6`) |

☐ Decide qué versión usas en la demo:
- **Los dos números son iguales** → perfecto. En la demo se ejecuta la versión de Genie.
- **Son distintos** → Genie ha cambiado la lógica. Restaura la versión buena del repo:
  1. 🖱 **Workspace** → `migracion-partners` → `rewrite_oracle_cursor` → `02_reescritura_set_based.sql`;
  2. elige el warehouse → **Run all**;
  3. vuelve a `04_DEMO_EN_VIVO.sql` y repite los PASOS 1 a 4. Ahora tienen que salir iguales.
  
  En la demo, si quieres, lo cuentas: "por esto siempre se reconcilia".
- **Genie generó un bucle incluso con la skill** → no despliegues lo de Genie:
  1. 🖱 **Workspace** → `migracion-partners` → `rewrite_oracle_cursor` → `02_reescritura_set_based.sql`;
  2. elige el warehouse → **Run all**;
  3. comprueba con los PASOS 1 a 4 de `04_DEMO_EN_VIVO.sql` que salen iguales.

☐ 💻 Apaga las skills (en directo pondrás la de Teradata):
```bash
setup/skill_off.sh
```
✅ La terminal dice `Skill … QUITADA …` y `Hecho.`

### 2.7 · Ensayo (si te da tiempo) · ~45 min

Haz la **PARTE 4** entera con el cronómetro del móvil, diciendo las frases en voz alta.

### 2.8 · Al terminar la preparación · 1 min

💻 En la terminal, para dejarlo listo para el día de la demo. Quita las skills y vacía lo que crea la demo:
```bash
setup/preparar_demo.sh
```
✅ Termina con `LISTO PARA EMPEZAR`.

🖱 Si hiciste el ensayo, borra el proyecto que creaste en vivo, `Migracion - EDW Marketing (Teradata a DBSQL) - vivo`:
1. **Workspace** → `Users` → `<tu-usuario>` → `migracion-partners` → `proyectos`;
2. clic derecho en ese proyecto → **Move to trash**.

**No** borres ENSAYO, BACKUP ni los dos CURSOR.


---

## PARTE 3 · EL DÍA DE LA DEMO, ANTES DE EMPEZAR

### 3.1 · 30 min antes · Dejarlo listo (1 comando)

☐ 🖱 Entra en el workspace.

☐ 💻 Ejecuta el script de preparación (≈1 min). Hace cuatro cosas:
- arranca el warehouse;
- quita las skills;
- vacía lo que crea el paso 5;
- comprueba que están los datos.

```bash
cd <carpeta-del-repo> && export PROFILE=<perfil> WAREHOUSE=<id-del-warehouse>
setup/preparar_demo.sh
```
✅ Seis líneas con valores (por ejemplo `clientes staging Oracle (5000) | 5000`) y al final `LISTO PARA EMPEZAR`.
⚠️ Si dice `ATENCION: falta algo` → `setup/recrear_todo.sh --solo-datos` (15 a 20 min) con tiempo.

☐ 🖱 Zoom del navegador al **125 %** (Cmd y +). Cierra el correo y Slack, o ponlos en No molestar.

### 3.2 · 15 min antes · Abrir las 10 pestañas

Abre estas pestañas **en este orden**. Así en la demo solo vas una a la derecha cada vez:

**Cómo se abre cada tipo de pestaña** (Cmd+T para una pestaña nueva y pega la URL del workspace,
`<url-del-workspace>`):
- **Un fichero `.sql` en el SQL Editor:**
  1. menú de la izquierda, **Workspace**;
  2. **Users** → `<tu-usuario>` → `migracion-partners` → la carpeta que toque (por ejemplo `medir`);
  3. clic en el fichero;
  4. se abre en el editor; arriba, en el desplegable de compute, elige **tu SQL warehouse serverless**.
- **Una carpeta:** menú de la izquierda, **Workspace** → **Users** → `<tu-usuario>` → `migracion-partners` → navega hasta la carpeta y quédate ahí sin abrir ningún fichero.
- **Un Migration Project:** **Workspace** → `migracion-partners` → `proyectos` → clic en el proyecto.

| Pestaña | Qué abres | Para qué paso |
|---|---|---|
| **(1)** | SQL Editor con `migracion-partners/medir/01_MEDIR_EN_VIVO.sql`. Arriba, warehouse = tu SQL warehouse serverless | Paso 1 |
| **(2)** | Workspace → carpeta `migracion-partners/source/teradata_edw_marketing` | Paso 2 |
| **(3)** | Workspace → carpeta `migracion-partners/proyectos` (aquí crearás el proyecto en vivo) | Paso 2 |
| **(4)** | Proyecto `BACKUP - Teradata EDW (con skill)` | Paso 3 |
| **(5)** | Proyecto `ENSAYO - Teradata EDW (sin skill)` | Paso 3 |
| **(6)** | Workspace → `source/oracle_cursor_reescritura/11_pkg_bonos_fidelizacion.sql` | Paso 4 |
| **(7)** | Proyecto `CURSOR - Oracle bonos (con skill)`, con el diff abierto | Paso 4 |
| **(8)** | SQL Editor con `rewrite_oracle_cursor/04_DEMO_EN_VIVO.sql`, warehouse elegido | Paso 4 |
| **(9)** | SQL Editor con `mover/01_MOVER_EN_VIVO.sql`, warehouse elegido | Paso 5 |
| **(10)** | SQL Editor con `validation/03_reconciliacion_teradata.sql`, warehouse elegido | Paso 5 |

Además, en el portátil:
- ☐ Finder abierto en `<carpeta-del-repo>/skills/migracion-teradata/`, para subir `SKILL.md` en directo.
- ☐ La captura `cursor_sin_skill.png` en el escritorio, si la hiciste.
- ☐ Una terminal con el `cd` y el `export` de la PARTE 1 (paso 1.1) ya hechos. Es tu plan B para la skill: `setup/skill_on.sh teradata`.

☐ **Calentamiento** (evita la primera consulta lenta):
- 🖱 en la pestaña (1), pon el cursor en el `SELECT` del PASO 1.3 y pulsa **Cmd+Shift+Enter**;
- ✅ sale una tabla de objetos con consultas;
- **no** ejecutes nada de las pestañas (8) ni (9).

---

## PARTE 4 · LA DEMO (40 min)

**Para ejecutar una sentencia SQL:** pon el cursor del ratón **dentro** de la sentencia y pulsa **Cmd+Shift+Enter**.
Así se ejecuta solo esa sentencia.

**Los estados de producto (GA, Beta) cuéntalos solo en la parte de roadmap**, y compruébalos antes en la
documentación de Databricks, porque cambian.

### Entrada (slides) (4 min) · ⏰ min 0 → 4

📽 Slide: *divisor "Una primera oleada de punta a punta"*
🗣 "Ahora vamos a ver una migración de verdad: una primera oleada de punta a punta, con código realista y datos
sintéticos. La empresa es ficticia, pero el código es como el que os vais a encontrar."

📽 Slide: *mapa de los cinco pasos*
🗣 "Lo vamos a hacer en cinco pasos, que son los mismos que haríais en un cliente:
- **uno, medir**: qué hay en el origen y qué va primero;
- **dos, mapear**: qué depende de qué;
- **tres, convertir** con las reglas del cliente;
- **cuatro, reescribir** lo que va fila a fila, que es donde se van los presupuestos;
- **y cinco, mover los datos y probar** que da lo mismo que el origen.

Hay dos orígenes: un EDW de marketing en **Teradata**, que es el caso fácil, y un DWH de facturación en **Oracle
PL/SQL**, que es el difícil."

📽 Slide: *equivalencias origen → Databricks*
🗣 "Antes de entrar, el mapa mental de dónde va cada cosa:
- las tablas, a Delta en Unity Catalog;
- el SQL, a Databricks SQL;
- las macros y los procedimientos, a procedimientos SQL;
- las tablas volátiles y los UPDATE FROM, a subconsultas y MERGE;
- los cursores, a SQL en conjuntos;
- y BTEQ y el scheduler de Oracle **no se convierten: se rediseñan como Lakeflow Jobs**."

📽 Slide: *planificar la migración*
🗣 "Y todo empieza por el assessment. Antes de convertir una sola línea hay que saber qué hay, cuánto pesa y en qué
orden se migra."

📽 Slide: *medir antes de convertir* (Lakebridge Analyzer y Profiler → Genie Migrate → plan de oleadas) · 1,5 min
🗣 "En un cliente real, esa medición no la empezáis de cero. Tenéis dos herramientas de Lakebridge, que es un proyecto
open source de Databricks Labs.
- **El Analyzer** lee el código exportado, sin conectarse a nada. Os da la complejidad de cada objeto, de baja a muy
  alta, el inventario y las dependencias. Lee más de treinta tecnologías, también herramientas de ETL como DataStage,
  SSIS o Talend.
- **El Profiler** sí se conecta al origen, a Teradata, Oracle, SQL Server, Synapse, Snowflake, Redshift o BigQuery, y
  lee su actividad: volúmenes, consultas y patrones de uso. Es la base para dimensionar y para calcular el TCO.
- Después, ya en el workspace, **Genie Migrate** analiza cada fichero, saca el linaje y propone lotes.
- Y lo que sale de todo esto es **el plan de oleadas**: qué va primero, qué se reescribe y qué se retira.

En la demo lo hago con SQL, para que veáis qué se mide y por qué. Vamos al workspace."

> **Sobre Lakebridge, por si preguntan:**
> - Es un proyecto de Databricks Labs: se ofrece tal cual (*AS-IS*), sin SLA ni soporte formal; las incidencias van a
>   GitHub Issues. Lo que tiene soporte es Genie Migrate. No lo presentes como parte de Genie Migrate.
> - El Profiler está marcado como *Experimental* en su documentación.
> - Instalación: `databricks labs install lakebridge`. Después, `databricks labs lakebridge analyze` para el Analyzer, y
>   `databricks labs lakebridge configure-database-profiler` y `execute-database-profiler` para el Profiler.
> - Documentación: https://databrickslabs.github.io/lakebridge/ (Assessment, Profiler, Analyzer y *Which tool do I
>   use?*). Comprueba allí los orígenes y el estado antes de la sesión, porque cambian.

---

### PASO 1 · MEDIR (4 min) · ⏰ min 4 → 8 · Pestaña (1)

🖱 Ve a la **pestaña (1)**: SQL Editor con `medir/01_MEDIR_EN_VIVO.sql`.

🗣 "Uso las mismas dos fuentes que acabáis de ver en la slide:
- **el código**, para ver cuánto hay y lo difícil que es. Es lo que mira el Analyzer;
- **el uso**, para ver qué se consulta de verdad y quién lo consulta. Es lo que mira el Profiler.

He subido el código legacy a un volumen de Unity Catalog y lo voy a analizar con SQL."

#### Paso 1.1 · Inventario del código (1 min)

🖱 Cursor dentro del `CREATE OR REPLACE TABLE … inventario_codigo` (debajo de `-- PASO 1.1`) → **Cmd+Shift+Enter**.
✅ Tarda unos **10 s** y no devuelve tabla.

🗣 (mientras corre) "Esto lee cada fichero de código con `read_files` y cuenta lo que encarece una migración:
- cursores y bucles;
- SQL dinámico;
- dependencias de sistema, como el scheduler o el envío de correos;
- sintaxis propietaria;
- comandos BTEQ."

🖱 Cursor dentro del `SELECT dialecto, fichero, lineas…` de justo debajo → **Cmd+Shift+Enter**.
✅ Sale una tabla de 21 ficheros. Señala estas filas con el ratón:
- `06_pkg_facturacion.sql`: **4** bucles o cursores, **3 · ALTA**;
- `11_pkg_bonos_fidelizacion.sql`: **4** bucles o cursores, **3 · ALTA**;
- `cadena_mensual_marketing.btq`: **11** comandos BTEQ, **4 · REDISENAR**;
- las de Teradata: casi todas **1 · BAJA** o **2 · MEDIA**.

🗣 "La complejidad **se mide, no se opina**. Estos pesos son orientativos y se ajustan con el cliente, pero son la base
para presupuestar: no es lo mismo una vista que un paquete con cuatro cursores."

#### Paso 1.2 · Por dialecto (0,5 min)

🖱 Cursor en el `SELECT dialecto, COUNT(*) AS ficheros…` (debajo de `-- PASO 1.2`) → **Cmd+Shift+Enter**.
✅ ORACLE PL/SQL tiene una puntuación de unos **104**; TERADATA, de unos **14**.

🗣 "Primera lección: **no todos los orígenes cuestan lo mismo**. El Oracle procedural pesa unas siete veces más que el
Teradata, con más o menos el triple de líneas."

#### Paso 1.3 · Uso real (1 min)

🖱 Cursor en el `SELECT plataforma, objeto, consumidor…` (debajo de `-- PASO 1.3`) → **Cmd+Shift+Enter**.
✅ Arriba del todo sale `EDW_MKT.V_CLIENTE_VIGENTE`, con unas **26.000** consultas y **140** usuarios (BI, Power BI).

🗣 "Esto son 90 días del log de consultas del origen. En un cliente lo sacáis con el Profiler, o a mano: de DBQL en
Teradata, de AWR o V$SQL en Oracle, o de `query_history` en Snowflake. Fijaos: las vistas de marketing las consulta el BI todo el día, con 140
usuarios. Eso es valor visible."

#### Paso 1.4 · Oleadas por dominio (1 min)

🖱 Cursor en la `WITH obj AS (…` larga (debajo de `-- PASO 1.4`) → **Cmd+Shift+Enter**.
✅ Dos filas:
- `Teradata · EDW marketing` | 0 ficheros de complejidad alta | **OLEADA 1 · convertir con skill y probar paridad** | Redisenar como Lakeflow Jobs
- `Oracle · DWH facturacion` | 4 ficheros de complejidad alta | **OLEADA 2+ · piloto de reescritura (cursor)…** | Redisenar como Lakeflow Jobs

🗣 "Y aquí cruzo código y uso:
- **Marketing en Teradata** no tiene nada de complejidad alta y lo usa mucha gente: es la **primera oleada**. Valor
  rápido y poco riesgo.
- **Facturación en Oracle** tiene cuatro ficheros con lógica procedural: va después. Antes hago un **piloto con el
  patrón más difícil**, el cursor, que veremos en el paso cuatro.
- **La orquestación**, en los dos casos, se rediseña. No se convierte."

#### Paso 1.5 · Lo que no se migra (0,5 min)

🖱 Cursor en el último `SELECT i.dialecto, o AS objeto…` (debajo de `-- PASO 1.5`) → **Cmd+Shift+Enter**.
✅ Una fila: `EDW_MKT.V_TOP_CAMPANAS_CANAL`.

🗣 "Y esta vista no la ha consultado nadie en 90 días. **Lo que nadie usa, no se migra**: se retira. Cada objeto que
quitáis es dinero que el cliente se ahorra. Vale, ya sé qué va en la primera oleada. Ahora quiero ver sus
dependencias, y eso ya lo hago dentro de Genie Migrate."

> **Si vas tarde:** sáltate el 1.2 y el 1.5. Dilo de palabra. El PASO 1 tiene 4 min, porque la slide de Lakebridge se
> lleva 1,5.

---

### PASO 2 · MAPEAR (5 min) · ⏰ min 8 → 13 · Pestañas (2) y (3)

#### Paso 2.1 · El código legacy (1 min)

🖱 **Pestaña (2)**: carpeta `source/teradata_edw_marketing`. Abre `01_ddl_edw_mkt.sql`.
🗣 "Esto es Teradata de verdad: `MULTISET`, `FALLBACK`, `PRIMARY INDEX`, `PARTITION BY RANGE_N`, `COLLECT STATISTICS`."

🖱 Vuelve atrás y abre `03_m_carga_uso_mensual.sql`.
🗣 "Una **macro** con parámetros, `ZEROIFNULL`, y fechas con `FORMAT`."

🖱 Vuelve atrás y abre `05_sp_segmentacion_valor.sql`.
🗣 "Un procedimiento con `QUANTILE`, `ACTIVITY_COUNT` y un `EXIT HANDLER`."

#### Paso 2.2 · Crear el proyecto (1 min)

🖱 **Pestaña (3)** → arriba a la izquierda, **+ New** → **Migration project**. Rellena:

| Campo | Qué pones |
|---|---|
| Project name | `Migracion - EDW Marketing (Teradata a DBSQL) - vivo` |
| Save project in | 📁 `migracion-partners` → `proyectos` |
| Source → Code type | `Teradata` |
| Source → Files | 📁 `migracion-partners` → `source` → **carpeta** `teradata_edw_marketing` |
| Target → Code type | `DBSQL` |
| Target → carpeta | 📁 `converted` → `vivo_td` |

🗣 (mientras rellenas) "Le digo de dónde viene el código, que es Teradata, y adónde va, que es Databricks SQL. Fijaos en
lo que dice el diálogo: *your source files never change*. El código original no se toca nunca."

🖱 **Create project**.
✅ Se abre el proyecto con los 6 ficheros.

#### Paso 2.3 · Analyze (1,5 min)

🖱 **Analyze all**.
🗣 (mientras espera, 1 a 1,5 min) "Ahora parsea cada sentencia: mira qué objetos crea cada script, cuáles lee, calcula
las dependencias y propone un orden de migración. Es lo que antes hacía un equipo a mano con un Excel durante
semanas."

⚠️ Si a los 2 min no ha terminado: 🖱 **pestaña (4)** BACKUP → **Lineage**.
🗣 "Os lo enseño en el que tengo preparado, es lo mismo."

#### Paso 2.4 · Lineage y Report (1,5 min)

🖱 Abre **Lineage**.
🗣 (señalando) "El `01`, que son las tablas, alimenta a todo. El `02`, la vista de cliente vigente, lo leen el `03` y el
`05`. El `06` lee el `04`. Esto es el input del plan de oleadas: **qué se migra junto y en qué orden**."

🖱 Abre **Report**.
🗣 "Y el informe: el porcentaje de sentencias analizadas y un aviso importante. Hay objetos que no crea ningún script,
las tablas de staging. Eso es **la carga de datos**, que tiene que existir antes, y la haremos en el paso cinco. Esto
se exporta con Export y se lo lleváis al cliente."

> **Si vas tarde:** sáltate el 2.1 y enseña solo el `05`.

---

### PASO 3 · CONVERTIR CON REGLAS PROPIAS (10 min) · ⏰ min 13 → 23

📽 (Opcional, 30 s) Slide de *convertir y comparar*. 🗣 "Elegir, convertir y comparar: el equipo aprueba cada conversión." Vuelve al
navegador.

#### Paso 3.1 · Lanzar la conversión (1 min)

🖱 En el proyecto en vivo, marca las casillas de `02_v_cliente_vigente`, `03_m_carga_uso_mensual` y
`05_sp_segmentacion_valor` → **Convert selected**.
🗣 "Convierto un lote pequeño, como haríais en la primera semana de un proyecto. Por debajo, Genie Code lanza agentes
en paralelo. Cada uno convierte su fichero, lo **compila contra Databricks**, compara la intención con el original y,
si algo falla, se corrige. Tarda unos minutos. Mientras, os enseño uno que dejé convertido."

#### Paso 3.2 · Mientras espera: el "antes" sin reglas (2 min)

🖱 **Pestaña (5)** ENSAYO (sin skill) → clic en el `05_sp_segmentacion_valor` convertido. Se abre el diff: rojo es el
original, verde lo que propone Genie.
🗣 (señalando)
- "`QUANTILE(10, …)` lo ha pasado a `ntile`, que es lo que hace lo mismo en Databricks."
- "La macro, en el `03`, pasa a `CREATE PROCEDURE … LANGUAGE SQL`."
- "Pero mirad los nombres: `EDW_MKT.SEGMENTO_VALOR`, en **dos partes**. En Unity Catalog eso no existe: necesito
  catálogo, esquema y tabla. La conversión es correcta, pero **no sigue los estándares del cliente**. Para eso están
  las skills."

#### Paso 3.3 · Instalar la skill en directo (2 min)

🖱 Arriba a la derecha, **Genie Code** → ⚙ **Settings** → **Skills** → **+ Add skill** → en el Finder elige
`<carpeta-del-repo>/skills/migracion-teradata/SKILL.md` → **Abrir**.
✅ Aparece `migracion-teradata`, **sin** aviso amarillo de YAML.
⚠️ Si sale el aviso o falla: en la terminal, `setup/skill_on.sh teradata`.
🗣 "Lo digo por línea de comandos, que es como se hace en un equipo."

🖱 Abre el `SKILL.md` (clic en la skill, o enséñalo en el Finder con la vista previa).
🗣 "Una skill es un fichero de texto con reglas.
- Arriba, el `name` y la `description`: Genie decide **cuándo** usarla leyendo la descripción.
- Debajo, las reglas: nombres de tres partes en `migracion_dwh`, macro a procedimiento, volátil a subconsulta, UPDATE
  FROM a MERGE, QUANTILE a NTILE.

Cómo se trabaja en un proyecto: conviertes una muestra, miras qué errores se repiten, escribes **una regla por cada
error** y reconviertes solo lo afectado. La skill es **el conocimiento del partner** y se reutiliza en cada cliente."

#### Paso 3.4 · Revisar lo convertido en vivo y reconvertir (3 min)

🖱 Vuelve al **proyecto en vivo**.
✅ Los 3 ficheros han terminado.
⚠️ Si no han terminado: 🖱 pestaña (4) BACKUP → `05`.
🗣 "Este ya está con la skill."

🖱 Clic en el `05` convertido → mira el diff → **Accept**.
🗣 "Leo la propuesta y la juzgo. El partner es quien aprueba. Si no pulso Accept, no se aplica."

🖱 Marca solo `05_sp_segmentacion_valor` → **Convert selected**. Ahora se convierte con la skill, en segundo plano.

#### Paso 3.5 · El "después" con reglas (2 min)

🖱 **Pestaña (4)** BACKUP (con skill) → `05` convertido.
✅ Los nombres salen como `migracion_dwh.edw_mkt.segmento_valor`.
🗣 "Y así queda con la skill: tres partes y los estándares del cliente aplicados en cada fichero. Esto no lo tiene que
recordar nadie: lo aplica la herramienta siempre. Lo que estamos reconvirtiendo en vivo quedará igual. Ahora vamos al
caso difícil."

> **Si vas tarde:** sáltate el 3.2 y enseña directamente el BACKUP (3.5) después de instalar la skill.

---

### PASO 4 · REESCRIBIR LA LÓGICA FILA A FILA (5 min) · ⏰ min 23 → 28

#### Paso 4.1 · El original (1 min) · Pestaña (6)

🖱 **Pestaña (6)**: `11_pkg_bonos_fidelizacion.sql`. Señala `FOR r IN c_cli LOOP`.
🗣 "Esto es Oracle de toda la vida: un cursor que recorre los clientes **uno a uno**. Dentro hay tres `SELECT … INTO` y
un UPDATE o INSERT por cliente, cuatro viajes a la base de datos por cliente, y un COMMIT cada 500. En Oracle
funcionaba. En un motor distribuido, ir fila a fila es lo peor que se puede hacer."

#### Paso 4.2 · Lo que hizo Genie con la skill de Oracle (1 min) · Pestaña (7)

🖱 **Pestaña (7)**: diff del proyecto `CURSOR - Oracle bonos (con skill)`.
🗣 (señalando) "Genie no lo ha traducido: lo ha **reescrito**.
- Unos `WITH` que calculan de golpe los agregados de todos los clientes.
- Un `CASE` con las mismas reglas de negocio, en el mismo orden.
- **Un único MERGE**.

Lo ha hecho así porque la skill de Oracle tiene una regla, la 4.b, que lo obliga."

Si tienes la captura `cursor_sin_skill.png`, enséñala.
🗣 "Y así salió sin la skill: con el bucle."

#### Paso 4.3 · Medirlo (2,5 min) · Pestaña (8)

🖱 **Pestaña (8)**: `04_DEMO_EN_VIVO.sql`.

🖱 Cursor en el `TRUNCATE` (PASO 1) → **Cmd+Shift+Enter**.
✅ 1 s.
🗣 "Vacío los resultados de la versión literal."

🖱 Cursor en el `CALL …_literal('202609', 10)` (PASO 2) → **Cmd+Shift+Enter**.
✅ **Unos 25 a 35 s.** Habla mientras.
🗣 "Ésta es la **traducción literal**: el mismo bucle, pasado tal cual a Databricks. Compila y da el resultado bueno.
Pero solo le he pedido **10 clientes**. Cada vuelta lanza tres consultas y un MERGE, unos 3 segundos por cliente.
Para los 4.550 clientes serían unas **tres horas**."

🖱 Cursor en el `CALL migracion_dwh.dwh_core.pkg_bonos_p_recalcula_bonos('202609')` (PASO 3) → **Cmd+Shift+Enter**.
✅ **Unos 3 a 6 s.**
🗣 "Y ésta es la reescrita, con **los 4.550 clientes**: unos segundos."

🖱 Cursor en el `SELECT COUNT(*) AS clientes_con_bono_en_A…` (PASO 4) → **Cmd+Shift+Enter**.
✅ **Dos números iguales**, por ejemplo `6 | 6`.
🗣 "Y da **exactamente lo mismo**."

#### Paso 4.4 · Mensaje (0,5 min)

🗣 "Mismo resultado, órdenes de magnitud de diferencia. En Oracle procedural **no se traduce: se reescribe en
conjuntos y se vuelve a probar**. Lo convertís en una regla de la skill, y cada paquete PL/SQL se revisa y se
presupuesta aparte. Es justo lo que vimos al medir: facturación va en una oleada posterior, con un piloto como éste."

> **Si vas tarde:** sáltate el 4.2 y cuéntalo de palabra mientras corre el PASO 2.

---

### PASO 5 · MOVER LOS DATOS Y PROBAR LA PARIDAD (8 min) · ⏰ min 28 → 36

📽 Slide: *Lakeflow Connect* (30 s)
🗣 "Para mover los datos, en producción tenéis Lakeflow Connect. Se conecta a la base de datos de origen y replica con
CDC, de forma gestionada."

📽 Slide: *Federation* (30 s)
🗣 "Y mientras conviven origen y destino, con Lakehouse Federation consultáis el origen sin mover nada. En la demo hago
la carga masiva inicial, que es lo que se hace siempre al principio: el origen exporta ficheros y yo los cargo."

#### Paso 5.1 · Lo que ha llegado del origen (1 min) · Pestaña (9)

🖱 **Pestaña (9)**: `mover/01_MOVER_EN_VIVO.sql`. Cursor en `LIST '/Volumes/…'` (PASO 5.1) → **Cmd+Shift+Enter**.
✅ 5 carpetas: `campana`, `cliente_hist`, `contacto_campana`, `factura`, `uso_diario`.

🖱 Cursor en `SELECT * FROM … manifiesto_extraccion` → **Cmd+Shift+Enter**.
✅ 5 filas. Por ejemplo, `uso_diario` tiene **243.060** filas.
🗣 "Son los extractos que ha dejado Teradata en la zona de aterrizaje, y su **manifiesto**: filas, una suma de control
y un hash de todas las filas, **calculados en el origen** al exportar. Es lo que me va a decir si ha llegado todo."

#### Paso 5.2 · Carga a Delta (2 min)

🖱 Con el ratón, **selecciona** desde `CREATE SCHEMA IF NOT EXISTS migracion_dwh.edw_carga` hasta el final del último
`COPY INTO … factura … ;`. Pulsa **Cmd+Enter**: ejecuta solo lo seleccionado.
✅ Tarda unos **20 a 30 s** y termina sin error.
⚠️ Si Cmd+Enter no ejecuta todo lo seleccionado: pon el cursor en cada sentencia y pulsa **Cmd+Shift+Enter** una a una.
Son 11 sentencias, de unos 3 s cada una.
🗣 (mientras corre) "Creo las tablas destino con el DDL ya convertido y cargo con `COPY INTO`, con los tipos explícitos.
Una cosa importante: `COPY INTO` es **idempotente**. Si lo relanzo, no duplica, porque solo carga los ficheros nuevos.
En una migración se relanza mucho."

#### Paso 5.3 · Controles de carga (1,5 min)

🖱 Cursor en el `CREATE OR REPLACE TABLE … controles_carga` (PASO 5.3) → **Cmd+Shift+Enter**. Unos 5 s.

🖱 Cursor en el `SELECT * FROM … controles_carga` → **Cmd+Shift+Enter**.
✅ 5 filas, todas **OK**: las filas, las sumas y el hash coinciden con el origen.
🗣 "Lo que hay en Delta contra lo que dice el origen: mismo número de filas, misma suma y **mismo hash de todas las
filas**. No solo hay las mismas filas: son **las mismas filas**, valor a valor."

#### Paso 5.4 · Paridad del código convertido (2,5 min) · Pestaña (10)

🖱 **Pestaña (10)**: `validation/03_reconciliacion_teradata.sql` → **Run** (o Cmd+Shift+Enter dentro de la consulta).
✅ 10 filas: **9 `OK`** y **1 `OK (tolerancia)`**, la de `uso_mensual 202609: GB totales` (120.914,8 frente a
120.914,9).
🗣 "Y ahora lo que de verdad le importa al negocio: **¿da lo mismo?**. Cada control compara un objeto convertido con
un cálculo independiente sobre los datos: la vista de cliente vigente, las ventas de campañas al céntimo, los
deciles…
- Nueve son exactos.
- Uno está dentro de tolerancia: una décima de GB, porque el original redondea cada cliente a tres decimales antes de
  sumar.

Las tolerancias se **pactan con negocio antes de convertir**, no después. La herramienta valida que el código
compila; **la confianza la da reconciliar**."

#### Paso 5.5 · La decisión (0,5 min) · Pestaña (9)

🖱 Vuelve a la **pestaña (9)**. Cursor en el último `SELECT COUNT(*) AS controles_carga…` (PASO 5.5) →
**Cmd+Shift+Enter**.
✅ `5 | 5 | 0 | GO (si la paridad del paso 5.4 es 10/10)`.
🗣 "Y así termina una primera oleada: con una decisión basada en evidencia.
- **GO**: escalamos al siguiente dominio.
- **AJUSTAR**: hay un KO con causa conocida y se corrige la regla.
- **STOP**: hay un KO sin explicar y no se apaga el origen.

Esto es lo que se vende: una primera oleada con una decisión al final."

> **Si vas tarde:** sáltate el 5.1 (dilo de palabra) y el 5.5.

---

### Lo que viene y cierre (slides) (4 min) · ⏰ min 36 → 40

📽 Slide: *tabla de estados* (2 min)
🗣 "Lo que está disponible y lo que viene (estado a 2-dic-2026; compruébalo en la documentación antes de contarlo).
- **Disponible**: la conversión de SQL a Databricks SQL desde siete data warehouses; Lakehouse Federation; y
  Lakeflow Connect, incluidos los conectores de SQL Server, Oracle y Teradata.
- **En Beta**: el análisis y el linaje que hemos visto, el destino a notebooks PySpark, T-SQL a pipelines de Lakeflow
  e Informatica PowerCenter.
- Y **vienen más orígenes de ETL**, sin fecha."

📽 Las tres slides de roadmap de la herramienta (20 s cada una)
🗣 "Las oleadas, en la herramienta." · "Varios dialectos de entrada y skills propias." · "Convierte, comprueba y
revisa hasta pasar los controles."

📽 Slide: *tres ideas* (1 min)
🗣 "Si os quedáis con tres ideas:
- **uno, sin big bang**: medir, elegir una primera oleada acotada y decidir con evidencia;
- **dos, convertir con reglas propias**: las skills son vuestro conocimiento, reutilizable en cada cliente;
- **y tres, la paridad se demuestra**: controles sobre los datos antes de escalar.

Dejad las preguntas en el chat y las vemos ahora."

Abre el turno de preguntas. Las respuestas cortas están justo debajo.

📽 Al terminar las preguntas, slide: *el kit de la demo* (repositorio público, 0,5 min)
🗣 "Y lo más importante: todo lo que habéis visto está en un repositorio público,
github.com/antipodas/dwh-migration-databricks. Os lo pego ahora en el chat.

Trae el caso completo: el código de origen en Teradata y en Oracle, las dos skills de ejemplo, los datos sintéticos y
los controles de paridad.

Se monta con un comando, setup/recrear_todo.sh, en unos veinte minutos. Y el GUION_DEMO.md os cuenta la demo paso a
paso, con lo que se dice en cada momento.

Necesitáis Unity Catalog, un SQL warehouse serverless, Genie Code con los Migration Projects habilitados y la
Databricks CLI. Y para medir el origen de un cliente real, tenéis Lakebridge: databrickslabs.github.io/lakebridge.

Probadla con uno o dos clientes."

🖱 Pega en el chat: `https://github.com/antipodas/dwh-migration-databricks`

---

### Preguntas que probablemente te hagan (respuestas cortas)

| Pregunta | Respuesta |
|---|---|
| ¿Qué orígenes soporta? | "Siete data warehouses: SQL Server, Synapse, Teradata, Oracle, Snowflake, Redshift y BigQuery. Informatica PowerCenter está en Beta." |
| ¿Cloudera, Hadoop, Hive? | "Hoy no es un origen de Genie Migrate. Lo que sí podéis hacer ya es medirlo: el Analyzer de Lakebridge lee Hive, Impala, Oozie, Pig y Sqoop. La mayoría de las cargas de Hive corren en Databricks con poca refactorización, y el metastore se actualiza a Unity Catalog o se federa." |
| ¿DataStage, SSIS, Alteryx? | "Convertirlos con Genie Migrate, hoy no. Medirlos, sí: el Analyzer de Lakebridge los lee y da el inventario y la complejidad." |
| ¿Lakebridge o Genie Migrate? | "Genie Migrate es el producto: está dentro del workspace y tiene soporte. Lakebridge es open source, de Databricks Labs, sin SLA. Se usa sobre todo al principio, para medir el origen con el Analyzer y el Profiler." |
| ¿Cómo se prueba que da lo mismo? | "Con controles como estos, que están en el kit: cada objeto convertido contra un cálculo independiente, con filas, sumas y hash. Las tolerancias se pactan con negocio antes de convertir. Si queréis algo hecho, Lakebridge tiene también un Reconcile, open source, que compara origen y Databricks a nivel de esquema, fila y columna." |
| ¿Cuánto cuesta migrar o cómo estimo? | "Midiendo, no opinando: el perfil del origen y el inventario del código, con el Profiler y el Analyzer de Lakebridge; el linaje, en Genie Migrate; y una muestra convertida. Con eso se dimensiona la primera oleada y se extrapola el resto. Para el coste de destino, se dimensiona con el equipo de cuenta de Databricks." |
| ¿Puedo repetir esta demo? | "Sí: github.com/antipodas/dwh-migration-databricks, con el código, las skills, los datos sintéticos y los controles." |

---

## PARTE 5 · SI ALGO FALLA

| Qué pasa | Qué haces | Qué dices (si estás en directo) |
|---|---|---|
| No aparece **Migration project** en + New | Activa la preview: avatar (arriba a la derecha) → **Settings** → **Previews** → busca `Migration Projects` → *Migration Projects Experimental Features* en **On** → recarga la página (Cmd+R). Si sigue sin salir, haz los pasos 1, 4 y 5 solo con el SQL Editor, y los pasos 2 y 3 con capturas | "Os lo enseño con el proyecto ya preparado" |
| *Analyze* tarda más de 3 min | Abre la pestaña (4) BACKUP → **Lineage** y **Report** | "Mientras termina, os lo enseño en el que dejé preparado: es exactamente lo mismo" |
| *Convert* en cola más de 4 min | Pestaña (4) BACKUP → abre el `05` convertido | "El primer lote del día tarda en arrancar; aquí lo tenéis ya convertido" |
| Un fichero sale en rojo al convertir | Clic en el fichero → lee el motivo → **Convert** de ese fichero otra vez | "Esto también pasa en proyectos reales: lee el motivo, corrige y relanza" |
| Aviso de YAML al subir la skill | Usa el plan B: 💻 `setup/skill_on.sh teradata` | "La subo por línea de comandos, que es como se haría en un equipo" |
| La skill no se aplica | Settings → Skills: debe estar activada, sin aviso, y el fichero debe llamarse exactamente `SKILL.md` | · |
| Error al ejecutar código convertido | Pulsa **Diagnose error** → **Accept** | "Genie Code propone el arreglo y te pide permiso antes de aplicarlo" |
| `TRANSACTION_NOT_SUPPORTED` | 💻 `setup/run.sh setup/02_activar_catalog_commits.sql setup/04_bonos_catalog_commits.sql` | · |
| `TABLE_OR_VIEW_NOT_FOUND` (no encuentra `migracion_dwh.…`) | ¿Está corriendo `recrear_todo.sh`? Espera a que termine. Si no está corriendo, falta el catálogo: 💻 `setup/recrear_todo.sh --solo-datos` (15 a 20 min; conserva los proyectos) | · |
| `COPY INTO` dice 0 filas | No has reseteado. En la terminal: `setup/preparar_demo.sh`. Después repite en la pestaña (9) los PASOS 5.2 y 5.3 | "Fijaos que no duplica: COPY INTO es idempotente" (¡aprovéchalo!) |
| `read_files` falla en Medir | 🖱 `SELECT * FROM migracion_dwh.origen_meta.inventario_codigo;` (quedó guardada del ensayo) | · |
| El warehouse no arranca | Usa cualquier otro warehouse serverless del workspace, o crea uno: SQL Warehouses → Create → Serverless, Small, con **Auto stop en 10 minutos** | "Dadme un segundo, arranco la computación" |

**Si el día de la demo se han roto los datos y ya no tienes tiempo de rehacer los proyectos:**

💻
```bash
setup/borrar_todo.sh --solo-datos && setup/recrear_todo.sh --solo-datos
```
Hace lo mismo que la PARTE 1, pero **no borra la carpeta ni los proyectos**. Tarda 15 a 20 min. Después ejecuta
`setup/preparar_demo.sh`.
