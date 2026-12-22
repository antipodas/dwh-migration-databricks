# Guía para principiantes: migrar un data warehouse a Databricks (demo)

> Para personas sin experiencia en Databricks ni en almacenes de datos. Si ya conoces los términos, ve directamente a
> [Cómo se ejecuta](#6-cómo-se-ejecuta).
>
> Versión en inglés, con el mismo contenido: [WALKTHROUGH_FOR_BEGINNERS.md](WALKTHROUGH_FOR_BEGINNERS.md).
> Para la presentación clic a clic: [GUION_DEMO.md](../GUION_DEMO.md). Para el repositorio y los scripts: [README](../README.md).

## 1. Qué es esta demo

Una empresa **ficticia** de telefonía (todos los nombres y datos son inventados) tiene dos almacenes de datos antiguos:

- **Marketing**: un almacén de datos en **Teradata** con clientes, uso de datos, campañas y respuestas.
- **Facturación**: un almacén de datos en **Oracle**, con programas guardados dentro de la base de datos, escritos en
  **Oracle PL/SQL**, que calculan cada día el tráfico, las facturas y los bonos.

Los dos sistemas funcionan, pero son caros de mantener y cada vez hay menos personas que sepan cambiarlos. La demo enseña
cómo pasarlos a **Databricks** con la herramienta **Genie Migrate**, que ayuda a convertir el código, y cómo comprobar que los resultados
son los mismos que antes.

## 2. Por qué le importa a un negocio

- **Coste**: licencias, máquinas y personal de sistemas antiguos. Migrar reduce ese gasto, pero solo si la migración no
  rompe nada.
- **Riesgo**: si una cifra de facturación cambia sin que nadie lo note, el problema llega a los clientes o a contabilidad.
  Por eso la demo no se queda en "el código se convierte": comprueba que los números coinciden.
- **Ritmo**: no se migra todo a la vez. Primero se mira qué se usa de verdad y qué es sencillo, y se avanza por **oleadas**
  (grupos de objetos que se migran juntos).

## 3. Qué crea la demo

Para que se entienda lo que verás después, esto es lo que aparece en tu workspace:

- Un **catálogo** llamado `migracion_dwh`, con esquemas dentro (por ejemplo `dwh_core` o `edw_mkt`).
- Dentro de esos esquemas, **tablas** con datos sintéticos, **vistas** (consultas guardadas que se usan como tablas) y
  **procedimientos** (programas guardados en la base de datos).
- Dos **volúmenes** (carpetas de Unity Catalog para guardar ficheros).
- Una carpeta `migracion-partners` con el código de origen, las conversiones y los proyectos de migración.
- Dos **skills** (ficheros de reglas para el asistente), que instalas o quitas con un comando.

Todo esto se borra con un solo comando (ver [Cómo limpiar](#7-cómo-limpiar)).

## 4. Glosario

Solo los términos que usa esta guía:

- **Almacén de datos (data warehouse, DWH o EDW)**: base de datos grande donde una empresa guarda datos históricos para
  sus informes. "EDW" es "almacén de datos corporativo".
- **Teradata**: sistema de almacén de datos de empresa. Aquí, el origen de marketing.
- **Oracle PL/SQL**: lenguaje de programación de la base de datos Oracle. Aquí, el origen de facturación.
- **Procedimiento**: programa guardado dentro de la base de datos que se ejecuta con una orden `CALL`.
- **Cursor**: forma de recorrer una tabla fila a fila. Es fácil de escribir y lento con muchas filas.
- **Migrar**: llevar datos y su código de un sistema a otro, y comprobar que el resultado es el mismo.
- **Databricks**: plataforma en la nube para guardar, transformar y analizar datos. Es el destino de la migración.
- **Workspace**: tu espacio de trabajo de Databricks, con su dirección web.
- **Unity Catalog**: la parte de Databricks que organiza y protege los datos, en tres niveles: **catálogo**, **esquema**
  y **tabla**.
- **Vista**: consulta guardada que se usa como si fuera una tabla.
- **Volumen**: carpeta de Unity Catalog para guardar ficheros.
- **SQL warehouse**: el motor que ejecuta las consultas SQL. Es lo que más cuesta si se queda encendido.
- **Genie Migrate (Migration Project)**: herramienta de Databricks que analiza código antiguo y lo convierte. Un
  *Migration Project* es un trabajo de migración dentro de ella.
- **Genie Code**: el asistente de IA de Databricks que hace las conversiones.
- **Skill**: fichero de instrucciones (`SKILL.md`) con tus reglas de nombres y tipos. El asistente lo lee antes de convertir.
- **Analyze y lineage**: análisis del código, y mapa de qué objeto usa a cuál.
- **Controles**: consultas que comparan dos cálculos para comprobar que dan lo mismo. Usan sumas y **hash** (un número que
  resume el contenido de una tabla para detectar cualquier cambio).
- **Delta**: formato de tablas de Databricks que guarda el historial de cambios.
- **COPY INTO**: orden SQL que carga ficheros en una tabla.
- **Serverless**: modo en el que Databricks gestiona la máquina por ti, y pagas por lo que usas.
- **Diff**: comparación lado a lado de dos versiones de un fichero.
- **CLI de Databricks**: programa de terminal para manejar Databricks. Un **perfil** es la configuración de conexión
  con tu usuario.
- **Job**: tarea de Databricks que se ejecuta sola, por ejemplo cada día a una hora fija.
- **Auto stop**: minutos sin uso tras los cuales el SQL warehouse se apaga solo.
- **Presupuesto con alerta**: límite de gasto en la consola de cuenta de Databricks que avisa cuando se acerca.

## 5. Qué verás paso a paso

El presentador hace estos pasos en directo; tú puedes repetirlos. Los nombres de menús pueden cambiar según la versión
de Databricks: si no lo encuentras, busca el texto con el buscador de la página.

**Paso 0. Comprobar el workspace**

1. Abre la dirección de tu workspace en el navegador.
2. Arriba a la derecha, pulsa tu avatar, luego **Settings** y después **Previews**. Busca `Migration Projects`. La opción
   *Migration Projects Experimental Features* tiene que estar en **On**. Lo activa un administrador.
3. En el menú de la izquierda, pulsa **Workspace** y luego **+ New**. Debe aparecer **Migration project**. Si no aparece,
   la preview no está activa o Genie Code no está activado. Cierra el desplegable sin elegir nada.

**Paso 1. Medir: qué hay y qué se usa**

Abre `medir/01_MEDIR_EN_VIVO.sql` en el **SQL Editor** (el editor de consultas). Cada bloque es una consulta: pon el cursor
dentro y ejecútala (en Mac, Cmd+Shift+Enter).

- Qué ves: una tabla con las líneas de código, los procedimientos, los bucles o cursores y las dependencias del sistema.
- Qué significa: lo que tiene más cursores y dependencias cuesta más migrarlo. Lo que se usa mucho y es sencillo va en la
  primera oleada.

**Paso 2. Mapear: crear un Migration Project**

En **+ New**, elige **Migration project** y rellena:

- **Project name**: un nombre que diga qué es, por ejemplo `ENSAYO - Teradata EDW (sin skill)`.
- **Source → Files**: la carpeta de código de origen. Eliges la carpeta, no un fichero.
- **Target**: la carpeta de salida, donde quedará lo convertido.

Pulsa **Analyze**. Después puedes abrir **Lineage** (qué objeto usa a cuál) y **Report** (resumen de complejidad).

**Paso 3. Convertir con reglas propias**

- Marca algunos ficheros y pulsa **Convert selected**. Genie Code convierte cada fichero, lo compila contra Databricks y
  compara el resultado con el original.
- Al terminar, abre un fichero convertido. Verás un **diff** (comparación lado a lado): en rojo, el original; en verde, la propuesta.
- Sin skill, los nombres salen en dos partes, como `EDW_MKT.SEGMENTO_VALOR`, que en Unity Catalog no es válido. Con la skill
  activa, salen en tres partes (catálogo, esquema, tabla), como manda la skill. La conversión sin skill es correcta, pero no
  sigue las reglas del cliente.
- Para activar la skill desde la terminal: `setup/skill_on.sh teradata`. Comprueba en **Settings** y **Skills** que aparece
  sin avisos.

**Paso 4. Reescribir un cursor**

El paquete de bonos de Oracle recorre los clientes fila a fila. Su traducción literal funciona, pero es muy lenta. Con la
skill de Oracle, Genie la reescribe como una sola operación sobre conjuntos. La demo compara las dos versiones con el mismo
resultado. Los tiempos exactos dependen del warehouse y de cada ejecución.

**Paso 5. Mover los datos y comprobar que coinciden**

- Los extractos del origen llegan a un volumen (`aterrizaje.extractos_teradata`). Con `COPY INTO` se cargan en tablas
  Delta, y repetir la carga no duplica filas.
- **Controles de carga**: para cada tabla se comparan filas, suma y hash entre el origen y el destino. Deben salir **OK**.
- **Controles de paridad** (`validation/03_reconciliacion_teradata.sql`): 10 filas. Lo esperado son 9 `OK` y 1
  `OK (tolerancia)`. La tolerancia (una décima de GB por redondeo) se acuerda con negocio antes de convertir, no después.
- **Decisión**: **GO** si todo está OK, **AJUSTAR** si hay algún KO con causa conocida, **STOP** si hay un KO sin explicar.

Cuando montas la demo entera con `setup/recrear_todo.sh`, el resultado tiene que incluir la línea
`LISTO: 20 controles OK y 0 KO.`

## 6. Cómo se ejecuta

**Lo que necesitas**

1. Un workspace de Databricks con Unity Catalog, un SQL warehouse serverless y permiso para crear un catálogo.
2. La Databricks CLI y [`uv`](https://docs.astral.sh/uv/) instalados en tu ordenador.
3. Revisar la sección *Antes de desplegar: permisos y coste* del [README](../README.md).

**Pasos**

1. Descarga el repositorio y entra en su carpeta:
   ```bash
   git clone https://github.com/antipodas/dwh-migration-databricks.git
   cd dwh-migration-databricks
   ```
2. Crea un perfil de la CLI con tu workspace (solo la primera vez). Se abre el navegador para que entres:
   ```bash
   databricks auth login --host <url-del-workspace> --profile <perfil>
   ```
3. Define tus datos. El id del warehouse lo ves en la página del warehouse, dentro de SQL Warehouses:
   ```bash
   export PROFILE=<perfil> WAREHOUSE=<id-del-warehouse>
   ```
4. Monta la demo. Tarda entre 15 y 20 minutos; no lo canceles:
   ```bash
   setup/recrear_todo.sh
   ```
5. Crea los Migration Projects desde la UI. Los pasos están en [GUION_DEMO.md](../GUION_DEMO.md), PARTE 2.
6. Antes de cada demo, deja listo el warehouse y el paso 5:
   ```bash
   setup/preparar_demo.sh
   ```

Si el warehouse no tiene **Auto stop** de 10 minutos o menos, los scripts lo avisan. Ajústalo en la configuración del
warehouse, en la UI.

## 7. Cómo limpiar

Haz esto cuando termines, o si vas a dejar la demo desplegada.

1. **Comprueba qué queda.** Este comando no cambia nada. Lista cada recurso de la demo que sigue existiendo y si factura
   en reposo. Termina con `LIMPIO` si no queda nada:
   ```bash
   PROFILE=<perfil> WAREHOUSE=<id-del-warehouse> setup/borrar_todo.sh --dry-run
   ```
2. **Bórralo todo.** El script te enseña la lista y te pide escribir `BORRAR` o `DELETE`:
   ```bash
   PROFILE=<perfil> setup/borrar_todo.sh
   ```
   Borra el job (si existe), las skills, el catálogo `migracion_dwh` con todo lo que tiene dentro, y la carpeta
   `migracion-partners`. Al final vuelve a comprobar y muestra lo que queda.
3. **El warehouse no lo borra la demo**, porque no lo creó. Si no lo usas, apágalo desde la UI.
4. **Si lo dejas desplegado**, pon un **presupuesto con alerta** en la consola de cuenta de Databricks (sección de
   presupuestos o *Budgets*), para que te avise si algo sigue facturando.

Lo que más cuesta es el SQL warehouse, si se queda encendido. El catálogo, las tablas, los volúmenes y los ficheros no
consumen cómputo mientras nadie los usa.

## 8. Si algo falla

| Qué ves | Qué hacer |
|---|---|
| No aparece **Migration project** en **+ New** | Activa la preview en **Settings**, **Previews**, y recarga la página. |
| `TABLE_OR_VIEW_NOT_FOUND` con `migracion_dwh` | Espera a que termine `recrear_todo.sh`, o vuelve a ejecutarlo. |
| `recrear_todo.sh` termina con `ATENCION` | Abre el log que indica la primera línea, busca `FAILED` y lee el error. |
| El warehouse no arranca | Usa otro warehouse serverless del workspace, o pide a un administrador que lo arranque. |
| `COPY INTO` carga 0 filas | No se ha reseteado el paso 5. Ejecuta `setup/preparar_demo.sh` y repite la carga. |

Este repositorio no incluye capturas de pantalla: los pasos describen los nombres de los menús tal como aparecen en la demo.
