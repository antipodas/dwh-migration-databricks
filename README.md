# Kit demo: Migrations Deep Dive (Genie Migrate)

Demo de **Genie Migrate** (Migration Projects) para migraciones de DWH a Databricks: un EDW de marketing en **Teradata**
(el caso directo) y un DWH de facturación en **Oracle PL/SQL** (el caso difícil, con un cursor fila a fila), con datos
sintéticos, *custom skills* por origen y scripts de reconciliación. La empresa es ficticia y los datos, sintéticos.

> **¿Cómo se corre la demo?** Todo, paso a paso, en **[GUION_DEMO.md](GUION_DEMO.md)**: borrar y montar de cero,
> preparar los proyectos, la demo de 40 minutos clic a clic con lo que se dice en cada momento, y qué hacer si algo falla.
>
> **¿Nunca has usado Databricks ni un data warehouse?** Empieza por la guía para principiantes:
> **[docs/GUIA_PARA_PRINCIPIANTES.md](docs/GUIA_PARA_PRINCIPIANTES.md)** (English: [docs/WALKTHROUGH_FOR_BEGINNERS.md](docs/WALKTHROUGH_FOR_BEGINNERS.md)).

## En resumen

1. **Requisitos**: activa la preview *Migration Projects Experimental Features* y comprueba Genie Code (abajo).
2. **Montaje** (~20 min, un comando): `setup/recrear_todo.sh`. Sube el kit al workspace, crea el catálogo
   `migracion_dwh` con datos sintéticos, despliega el código convertido, ejecuta las cadenas y comprueba los 20 controles.
3. **Preparación** (~45 min, en el navegador): crea los Migration Projects de respaldo (ENSAYO sin skill, BACKUP con
   skill, CURSOR sin y con skill) para no depender de los tiempos de conversión en directo.
4. **Demo en directo** (40 min), cinco pasos:
   - **Medir**: inventario y complejidad del código legacy más el log de consultas del origen → propuesta de oleadas.
     En un cliente real, esto lo da [Lakebridge](https://databrickslabs.github.io/lakebridge/) (open source, de
     Databricks Labs): el *Analyzer* mide el código y el *Profiler*, el uso del origen.
   - **Mapear**: Migration Project → *Analyze* (lineage, report).
   - **Convertir con reglas propias**: convertir, revisar el diff, instalar la skill `migracion-teradata` y reconvertir.
   - **Reescribir**: Genie reescribe un cursor fila a fila gracias a la skill `migracion-oracle`; se cronometra frente
     a la traducción literal (~30 s para 10 clientes frente a ~5 s para 4.550, mismo resultado).
   - **Mover y probar**: extractos del origen a Delta con `COPY INTO`, controles de carga (filas, suma y hash),
     10 controles de paridad y decisión GO / AJUSTAR / STOP.
5. **Antes de cada demo**: `setup/preparar_demo.sh`. **Para borrarlo todo**: `setup/borrar_todo.sh` (antes, `--dry-run` para ver qué queda; ver [Limpieza](#limpieza)).

## Requisitos del workspace (antes de nada)

1. **Activar la preview _Migration Projects Experimental Features_ (Beta).** Un admin del workspace:
   avatar (arriba a la derecha) → **Settings** → **Previews** → busca *Migration Projects Experimental Features* → **On**.
   Habilita, dentro de los Migration Projects: el **análisis y lineage** del código legacy (*Analyze*), el target
   **Notebooks (PySpark)** para orígenes SQL e **Informatica PowerCenter** como origen ETL. Sin ella, la demo pierde la
   parte de assessment (Analyze, Lineage, Report).
2. **Genie Code** activo en el workspace (la conversión agéntica corre sobre Genie Code). Si en **+ New** no aparece
   **Migration project**, revisa también en *Previews* que esté activada la conversión agéntica de Genie Code.
3. Un **SQL warehouse** (serverless recomendado) y permiso para **crear un catálogo** en Unity Catalog (`migracion_dwh`).
4. **Databricks CLI** configurada con un perfil del workspace y [`uv`](https://docs.astral.sh/uv/) para ejecutar los scripts de `setup/`.

## Antes de desplegar: permisos y coste

Todo corre con **tu usuario** (perfil de la Databricks CLI): no hace falta service principal ni admin de cuenta.

**Permisos que necesita el repo**

| Dónde | Qué necesitas | Para qué |
|---|---|---|
| Workspace (admin, una vez) | Previews *Migration Projects Experimental Features* y Genie Code activadas | Migration Projects y la conversión agéntica (ver *Requisitos* arriba) |
| Unity Catalog | Privilegio `CREATE CATALOG` en el metastore (o ser metastore admin) | `recrear_todo.sh` crea el catálogo `migracion_dwh`. Quien lo crea es su owner y tiene todo lo de dentro |
| Unity Catalog | Ser owner de `migracion_dwh` (o metastore admin) | `borrar_todo.sh` lo borra con `--force` |
| SQL warehouse | `CAN USE` para ejecutar consultas, y poder arrancarlo | `recrear_todo.sh` y `preparar_demo.sh` ejecutan `warehouses start`. Si no puedes arrancarlo, arráncalo tú desde la UI antes |
| Tu carpeta de usuario | Escritura en `/Users/<tu-usuario>/` | Sube el kit a `migracion-partners/` y las skills a `.assistant/skills/` |
| Skills del workspace (opcional) | Admin del workspace | Solo con `SCOPE=workspace setup/skill_on.sh ...` |
| Job de orquestación (opcional) | Permiso para crear jobs y un *run as* | Solo si despliegas a mano el job de `converted_backup/10_pkg_orquestacion_diaria.sql`. Los scripts no lo crean |

**Coste: qué factura y cómo evitarlo**

- **El SQL warehouse es lo que cuesta.** Factura mientras está encendido. La demo **no crea ni modifica** ningún warehouse:
  los scripts solo lo arrancan. Usa uno serverless con **Auto stop de 10 minutos** (o menos).
  `recrear_todo.sh` y `preparar_demo.sh` avisan si el tuyo tiene Auto stop en 0 (nunca se apaga) o por encima de 10 minutos.
  Para cambiarlo: configuración del warehouse en la UI.
- **Catálogo, tablas, vistas, procedimientos, volúmenes, carpeta y skills**: almacenamiento y metadatos, sin cómputo en reposo.
  Ojo: con Predictive Optimization activo, Databricks puede ejecutar mantenimiento de tablas y facturarlo.
- **Job de orquestación**: solo existe si lo despliegas. Programado (cron de las 04:30 en el YAML comentado), factura cada ejecución.
- **Recomendación**: pon un **presupuesto con alerta** en la consola de cuenta de Databricks (sección de presupuestos o *Budgets*)
  para que te avise si algo sigue facturando. Un aviso no apaga nada: si lo dejas desplegado, la limpieza sigue siendo tuya.

## Montarlo en tu workspace

```bash
export PROFILE=<perfil> WAREHOUSE=<id-del-warehouse>

setup/recrear_todo.sh     # monta todo de cero (~20 min); termina con "LISTO: 20 controles OK y 0 KO"
setup/preparar_demo.sh    # antes de cada demo: arranca el warehouse, quita las skills y resetea el paso 5
setup/borrar_todo.sh --dry-run   # solo lectura: qué queda de la demo y si factura (sin cambios)
setup/borrar_todo.sh      # borra TODO lo de la demo (pide escribir BORRAR o DELETE); ver Limpieza

# Skills de Genie Code (personales; o súbelas con Genie Code → Settings → Skills → Add skill)
setup/skill_on.sh teradata    # o: oracle | todas  ·  setup/skill_off.sh para quitarlas
```

Los Migration Projects solo se pueden crear desde la UI: ver [GUION_DEMO.md](GUION_DEMO.md), PARTE 2.

## Limpieza

Cuando termines, o si dejas la demo desplegada, esto es lo que hay que hacer:

1. **Comprobar qué queda** (solo lectura, no cambia nada):
   ```bash
   PROFILE=<perfil> WAREHOUSE=<id-del-warehouse> setup/borrar_todo.sh --dry-run
   ```
   Lista cada recurso de la demo que sigue existiendo y si factura en reposo. Con `WAREHOUSE` definido, dice también si el
   warehouse está encendido. Termina con `LIMPIO` si no queda nada. No necesita que el warehouse esté arrancado.

2. **Borrarlo todo**:
   ```bash
   PROFILE=<perfil> setup/borrar_todo.sh
   ```
   Enseña la lista, pide escribir `BORRAR` o `DELETE` y borra en este orden: el job (si existe), las skills
   `migracion-teradata` y `migracion-oracle`, el catálogo `migracion_dwh` (con sus tablas, vistas, procedimientos y volúmenes)
   y la carpeta `migracion-partners` (kit, conversiones y Migration Projects dentro de ella). Al final vuelve a comprobar
   y muestra lo que queda.
   - `--yes` borra sin preguntar.
   - `--solo-datos` borra catálogo, job y skills, pero conserva la carpeta y los Migration Projects.

   **No toca nunca** el warehouse (no lo crea la demo: apágalo tú desde la UI si no lo usas), otros catálogos, otras carpetas ni otras skills.

**Qué factura mientras la demo está desplegada**

| Recurso | ¿Factura en reposo? |
|---|---|
| SQL warehouse (tuyo, no lo crea la demo) | **Sí**, mientras esté encendido. Con Auto stop en 0 no se apaga nunca |
| Job de orquestación (solo si lo desplegaste) | No en reposo, pero **sí en cada ejecución** del cron |
| Catálogo, tablas, vistas, procedimientos, volúmenes | No hay cómputo en reposo, solo almacenamiento. Con Predictive Optimization activo puede haber mantenimiento facturado |
| Carpeta `migracion-partners`, kit y skills | No |
| Migration Projects | No se ha identificado coste en reposo; ejecutar una conversión sí consume |

Si dejas la demo desplegada, pon un **presupuesto con alerta** en la consola de cuenta de Databricks (sección de presupuestos o *Budgets*).

## Contenido

| Carpeta | Qué hay |
|---|---|
| `source/teradata_edw_marketing/` | 6 scripts Teradata SQL (DDL, vista con QUALIFY, MACRO, volátil + UPDATE FROM, SP con QUANTILE, KPIs) |
| `source/teradata_bteq_no_soportado/` | Cadena BTEQ (para enseñar lo que no convierte) |
| `source/oracle_dwh_facturacion/` | 10 scripts PL/SQL (paquetes, SCD2, CONNECT BY, DBMS_SCHEDULER/UTL_MAIL) |
| `source/oracle_cursor_reescritura/` | Paquete con cursor fila a fila (paso 4) |
| `source/tsql_backup/` | 3 scripts T-SQL por si piden otro dialecto |
| `skills/migracion-teradata/SKILL.md` | Skill de ejemplo para Teradata: nombres UC, tipos, MACRO, VOLATILE, UPDATE FROM, QUANTILE |
| `skills/migracion-oracle/SKILL.md` | Skill de ejemplo para Oracle PL/SQL (y T-SQL): nombres UC, paquetes, scheduler, cursores → conjuntos |
| `converted_backup/` | Salida de Genie Migrate para Oracle (ensayo 29-oct, con skill), desplegable tal cual |
| `converted_reference_teradata/` | Conversión de referencia Teradata → Databricks SQL (manual, desplegada y reconciliada) |
| `rewrite_oracle_cursor/` | Traducción literal vs reescritura set-based + benchmark |
| `medir/` | Paso 1 · Medir: log de consultas sintético del origen (90 días) y script en vivo de inventario, complejidad y oleadas |
| `mover/` | Paso 5 · Mover: extractos del origen con manifiesto y script en vivo de carga con `COPY INTO` y controles de carga |
| `setup/` | Datos sintéticos (Oracle y Teradata), catalog commits, runner `run.sh` (usa `PROFILE` y `WAREHOUSE`), `skill_on.sh` / `skill_off.sh`, y `recrear_todo.sh` / `preparar_demo.sh` / `borrar_todo.sh` |
| `validation/` | Cadenas de ejecución y reconciliaciones (10 controles Oracle, 10 Teradata) |
| `docs/` | Guía para principiantes, en español (`GUIA_PARA_PRINCIPIANTES.md`) y en inglés (`WALKTHROUGH_FOR_BEGINNERS.md`) |

Resultados medidos (nov-2026, Azure Databricks, catálogo `migracion_dwh`):
Oracle 22 objetos UC desplegados sin editar · 10/10 controles · Teradata 10/10 controles (1 con tolerancia) ·
cursor literal 115 s / 50 clientes vs set-based 4,6 s / 4.550 clientes, 25/25 idénticos.
Todo es ficticio y sintético.

## License

Apache License 2.0. See [LICENSE](LICENSE). Copyright 2026 Pedro Algaba.
