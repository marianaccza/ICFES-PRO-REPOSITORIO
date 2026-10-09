# Bitácora de uso de Inteligencia Artificial

**Proyecto:** Integración de datos ICFES — Panel longitudinal multi-cohorte Saber 11 → Saber Pro (2014–2025)  
**Curso:** Estadística Industrial · Universidad del Magdalena · Semestre 2026-II  
**Docente:** Enrique J. De La Hoz Domínguez  
**Herramienta:** Claude (Anthropic) — claude.ai  
**Repositorio:** INTEGRACION-DATOS-ICFES (GitHub Desktop)  
**Lenguaje:** R · paquetes principales: `data.table`, `arrow`, `yaml`, `stringi`, `stringr`

---

## Entrada 1

| Campo | Contenido |
|---|---|
| **Fecha y etapa** | Fase 2 — Exploración y comprensión |
| **Objetivo** | Planificar el inventario de variables a partir de los 38 archivos ICFES reales (Saber 11 y Saber Pro, 2014–2024). |
| **Prompt** | Tengo 38 archivos ICFES (Saber 11 y Saber Pro, 2014–2024). ¿Cómo debo organizar un inventario de variables que registre nombre exacto, prueba y archivo donde aparece, tipo aparente, número de valores distintos, % de faltantes y ejemplos de valores? |
| **Respuesta obtenida** | El modelo propuso un script R que recorriera cada archivo leyendo columnas con `data.table::fread(select=...)`, extrajera las métricas requeridas y exportara el resultado a `inventario_variables.csv`. |
| **Verificación aplicada** | Se ejecutó el script sobre los 38 archivos reales. Se confirmó que `inventario_variables.csv` capturaba correctamente nombre, tipo, n_validos, n_na, n_distinct, min, max y ejemplos de valores. Se contrastaron manualmente 10 variables contra los diccionarios oficiales (Saber 11 abr-2026 y Saber Pro jul-2025). Se estableció como regla de trabajo que ningún nombre de columna podía aceptarse sin verificación previa en este inventario, dado que el modelo fabrica nombres de variables ICFES con apariencia correcta. |
| **Resultado** | Aceptado con ajuste: se añadió la columna `archivo` al output para distinguir los dos archivos por año de Saber 11. El inventario quedó como fuente autoritativa de nombres reales frente a cualquier propuesta del modelo. |

---

## Entrada 2

| Campo | Contenido |
|---|---|
| **Fecha y etapa** | Fase 2 — Exploración y comprensión |
| **Objetivo** | Interpretar la ruptura estructural de Saber 11 en el periodo 20141 (138 columnas vs. 57 en periodos posteriores) y definir su tratamiento en la homologación. |
| **Prompt** | El archivo SB11_20141.txt tiene 138 columnas mientras los demás tienen 57. ¿Qué implica esto para la homologación? ¿Las variables recaf_punt_* son equivalentes a los puntajes estándar de periodos posteriores? |
| **Respuesta obtenida** | El modelo explicó que es una ruptura estructural por cambio de formulario. Sugirió tratar 20141 como caso especial con su propio bloque de homologación y priorizar las variables `recaf_punt_*` como equivalentes a los puntajes del nuevo esquema de 5 componentes. Advirtió que `punt_ingles` y `punt_matematicas` en 20141 corresponden a la escala anterior y no son directamente comparables. |
| **Verificación aplicada** | Se contrastó contra el diccionario oficial de Saber 11 (abr-2026) y contra los nombres reales en `inventario_variables.csv`. Se confirmó que las cinco variables recalificadas son `recaf_punt_c_naturales`, `recaf_punt_ingles`, `recaf_punt_lectura_critica`, `recaf_punt_matematicas` y `recaf_punt_sociales_ciudadanas`. Se verificó que `punt_ingles` y `punt_matematicas` de 20141 usan una escala incompatible con los periodos posteriores. |
| **Resultado** | Aceptado. En `homologacion_variables.csv` las cinco `recaf_punt_*` de 20141 se mapearon a sus equivalentes con sufijo `_s11` (ej. `puntaje_punt_c_naturales_s11`). `punt_ingles` y `punt_matematicas` de 20141 quedaron excluidos (columna `nombre_unificado` vacía). Las cinco variables recaf_ del periodo 20141 son la única excepción estructural documentada en el archivo de homologación. |

---

## Entrada 3

| Campo | Contenido |
|---|---|
| **Fecha y etapa** | Fase 2 — Exploración y comprensión |
| **Objetivo** | Construir `matriz_presencia_variables.csv` (337 variables × años 2014–2025) para detectar cambios de estructura temporal. |
| **Prompt** | Quiero una matriz donde las filas sean las variables y las columnas sean los años, mostrando en cuántos archivos de ese año aparece cada variable. Tengo `inventario_variables.csv` con columnas prueba, anio, periodo, archivo, variable. ¿Cómo construirla en R con data.table? |
| **Respuesta obtenida** | El modelo generó código R usando `dcast()` de data.table para pivotear, con `fill=0` para los ausentes. |
| **Verificación aplicada** | Se ejecutó y produjo `matriz_presencia_variables.csv`: 337 variables (185 SABER11, 152 SABERPRO) × años, con SABER11 mostrando 2 archivos/año y SABERPRO 1 archivo/año sin datos en 2025. Se revisaron manualmente 15 variables que el diccionario menciona como cambiantes y el patrón de presencia coincidió. Se usó la matriz para marcar candidatos a cambios de estructura para contraste posterior con los diccionarios, sin asumir equivalencias automáticas. |
| **Resultado** | Aceptado sin modificaciones. La matriz sirvió de insumo directo para `clasificacion_variables.csv`. |

---

## Entrada 4

| Campo | Contenido |
|---|---|
| **Fecha y etapa** | Fase 2 — Exploración y comprensión |
| **Objetivo** | Generar `perfil_puntajes_muestra.csv` para construir los rangos válidos de validación. |
| **Prompt** | Tengo variables de puntaje identificadas por prefijos punt_, puntaje_, mod_, percentil_. Necesito un perfil con n_validos, min, max, media, sd por variable, prueba, año y periodo, exportado a `perfil_puntajes_muestra.csv`. ¿Cómo filtrarlo y resumirlo en data.table? |
| **Respuesta obtenida** | El modelo generó código con `grepl()` para filtrar variables de puntaje y un `lapply` sobre los archivos para calcular el perfil estadístico. También propuso rangos orientativos basados en su conocimiento general (Saber 11: 0–100 por área, Saber Pro: 0–300 por módulo). |
| **Verificación aplicada** | **Error parcial detectado.** Al contrastar el perfil empírico con los diccionarios oficiales, se encontraron variables con valores fuera del rango sugerido en los años 2014–2015, correspondientes a la escala anterior. Los rangos propuestos por el modelo no reflejaban esta variación histórica. Se construyó `rangos_validos.csv` directamente desde el perfil empírico contrastado con los diccionarios, con las columnas `anio_desde` y `anio_hasta` para diferenciar rangos por periodo. Para variables categóricas como `desempeno_desemp_ingles_s11` (dominio: A-, A1, A2, B+, B1) no se definió rango numérico sino validación por dominio. |
| **Resultado** | Corregido. Se estableció como criterio de equipo que los rangos válidos se definen exclusivamente contrastando perfiles empíricos con diccionarios oficiales, no a partir de recomendaciones del modelo. |

---

## Entrada 5

| Campo | Contenido |
|---|---|
| **Fecha y etapa** | Fase 3 — Diseño de la estrategia de integración |
| **Objetivo** | Definir la llave de vinculación entre Saber 11 y Saber Pro y el tipo de unión a aplicar. |
| **Prompt** | El archivo de cruces tiene cuatro columnas: estu_consecutivo_sb11, periodo_sb11, estu_consecutivo_sbpro, periodo_sbpro. Los IDs son alfanuméricos (15–18 caracteres en S11, 14 fijos en Pro). ¿Es suficiente usar estu_consecutivo como llave? ¿Qué tipo de unión recomendás para un panel longitudinal? |
| **Respuesta obtenida** | El modelo indicó que `estu_consecutivo` es el identificador enmascarado oficial para vinculación y es suficiente. Recomendó inner join para garantizar que solo entren estudiantes con ambas pruebas en la ventana. Advirtió leer los IDs como `character` para preservar ceros iniciales. |
| **Verificación aplicada** | Se verificó en la documentación de DataICFES que `estu_consecutivo` es el identificador de vinculación oficial. Se ejecutó diagnóstico del archivo de cruces: 2.824.722 filas, 4 columnas, 0 faltantes, 0 duplicados, cardinalidad 1:1 al 100%. Se confirmaron las longitudes de los IDs (15–18 caracteres S11, 14 fijos Pro). Con la ventana 2014–2025 (S11) y 2014–2024 (Pro): 800.618 relaciones elegibles (28,34% del cruce). |
| **Resultado** | Aceptado. Se implementó inner join con llave doble (`estu_consecutivo_sb11` + `estu_consecutivo_sbpro`). La lectura como `character` se incorporó al `config.yml` (`colclasses_id: "character"`). |

---

## Entrada 6

| Campo | Contenido |
|---|---|
| **Fecha y etapa** | Fase 3 — Diseño de la estrategia de integración |
| **Objetivo** | Determinar cómo aplicar el filtro de ventana temporal y las reglas de consistencia temporal (Saber Pro estrictamente posterior a Saber 11). |
| **Prompt** | El cruce cubre S11 de 2000 a 2024 y Pro de 2012 a 2024. Los periodos de Pro usan subcódigos. ¿Cómo convierto periodo_sb11 y periodo_sbpro a fechas comparables para filtrar la ventana y detectar orden invertido? |
| **Respuesta obtenida** | El modelo propuso extraer el año con `substr()` y convertir los subcódigos de Saber Pro a semestres asumiendo **únicamente subcódigos 1 y 2** (primer y segundo semestre). |
| **Verificación aplicada** | **Error detectado.** Al comparar el código generado contra los valores reales del campo `periodo_sbpro` en los archivos descargados de DataICFES, se confirmó que los subcódigos van de **1 a 6**, representando distintas convocatorias dentro del año. La función propuesta habría clasificado incorrectamente los subcódigos 3 a 6. Se detectó antes de ejecutar sobre los datos completos. Se contaron 3.001 filas con orden invertido tras aplicar el filtro corregido, que se excluyen por la regla de consistencia temporal. |
| **Resultado** | Corregido. Se ajustó la función para extraer únicamente el año (`as.integer(substr(periodo, 1, 4))`) y comparar a nivel anual. Se documentó en el diccionario que la precisión de la comparación temporal es de año, no de semestre. |

---

## Entrada 7

| Campo | Contenido |
|---|---|
| **Fecha y etapa** | Fase 4 — Limpieza y estandarización |
| **Objetivo** | Diseñar la arquitectura de `config.yml` como única capa de parametrización del pipeline. |
| **Prompt** | Quiero un config.yml leído con `yaml::read_yaml` que centralice: años de Saber 11, años de Saber Pro, rutas a carpetas de datos crudos, nombre del archivo de cruces, y flags de modo (modo_muestra: true/false). ¿Cómo estructurarlo para que agregar el año 2026 sea solo cambiar una línea? |
| **Respuesta obtenida** | El modelo propuso una estructura YAML con bloques `anios_sb11`, `anios_sbpro`, `rutas` y `flags`. Incorporar un nuevo año requeriría añadirlo a la lista correspondiente. |
| **Verificación aplicada** | Se implementó y probó añadiendo un año ficticio (2099): el script lo procesó sin errores, lo saltó con advertencia registrada en el log al no encontrar archivos, confirmando robustez ante años sin datos. Se verificó que `modo_muestra: true` limita correctamente la lectura a 50.000 filas por archivo para desarrollo. Se confirmó que la ventana efectiva del panel es SABER11 20141–20252 (24 periodos) y SABERPRO 2014–2024 (11 años). |
| **Resultado** | Aceptado. Se añadió el flag `colclasses_id` —no incluido por el modelo— para forzar lectura de IDs como `character`. Esta estructura es la que permite la demostración del escenario 2026 requerida por la rúbrica A. |

---

## Entrada 8

| Campo | Contenido |
|---|---|
| **Fecha y etapa** | Fase 4 — Limpieza y estandarización |
| **Objetivo** | Construir `homologacion_variables.csv` expandiendo las variables CONSERVAR de `clasificacion_variables.csv` por año de aparición. |
| **Prompt** | Tengo `clasificacion_variables.csv` con variables marcadas CONSERVAR y sus `nombre_unificado_sugerido`. Necesito transformarlo a `homologacion_variables.csv` con una fila por cada combinación variable × año en que aparece. ¿Cómo cruzar con la matriz de presencia para expandir correctamente? |
| **Respuesta obtenida** | El modelo generó código R para hacer un merge con la matriz de presencia en formato largo y expandir mediante left join. |
| **Verificación aplicada** | **Error detectado.** El modelo usó nombres de columna distintos a los acordados: `variable` en lugar de `nombre_original` y `nombre_unificado` en lugar de `nombre_final`. Se detectó al revisar el CSV resultante contra el esquema del registro de decisiones. |
| **Resultado** | Corregido con `setnames()` de data.table. El equipo conservó la nomenclatura histórica de columnas (`prueba`, `periodo`, `variable`, `nombre_unificado`) para no reescribir referencias existentes; la discrepancia quedó documentada en el registro de decisiones. El archivo final usa delimitador `;`, BOM UTF-8 y CRLF; 1.398 filas, 50 `nombre_unificado` únicos no vacíos. |

---

## Entrada 9

| Campo | Contenido |
|---|---|
| **Fecha y etapa** | Fase 4 — Limpieza y estandarización |
| **Objetivo** | Rescatar dos variables adicionales que estaban marcadas DESCARTAR tras revisión manual de `CLASIFICACIÓN_DME_VARIABLES.xlsx`. |
| **Prompt** | Tras revisar manualmente el archivo de clasificación, identificamos que `desemp_ingles` (S11) y `mod_competen_ciudada_pgref` (Pro) deben conservarse. ¿Cómo añado esas filas a `homologacion_variables.csv` y actualizo `variables_objetivo.csv` en consecuencia? |
| **Respuesta obtenida** | El modelo sugirió leer ambos archivos, añadir las filas con `rbind()` y sobreescribir con `fwrite()`. Generó también el código para actualizar `variables_objetivo.csv`. |
| **Verificación aplicada** | Se verificó que `variables_objetivo.csv` quedó en 50 filas con distribución de tipos: 5 cod, 7 chr, 8 int, 30 num. La variable rescatada de S11 quedó registrada como `desempeno_desemp_ingles_s11` (tipo chr). Se confirmó que los `nombre_final` de `variables_objetivo.csv` coinciden 50/50 con los `nombre_unificado` no vacíos de `homologacion_variables.csv`. |
| **Resultado** | Aceptado sin modificaciones. |

---

## Entrada 10

| Campo | Contenido |
|---|---|
| **Fecha y etapa** | Fase 4 — Limpieza y estandarización |
| **Objetivo** | Verificar si los huecos de variables en años específicos de SABERPRO son errores de lectura o ausencias reales. |
| **Prompt** | La matriz de presencia muestra que `estu_semestrecursa` no aparece en 2018 y que `estu_repite`, `mod_razona_cuantitat_desem` y `percentil_nbc` no aparecen en 2021. ¿Son errores de lectura o ausencias reales? |
| **Respuesta obtenida** | El modelo sugirió verificar directamente en los archivos con `fread(..., select=nombres_todas_variables)` y comparar los nombres de columnas devueltos con los esperados. |
| **Verificación aplicada** | Se ejecutó la verificación directa sobre los archivos de 2018 y 2021. Se confirmó que las ausencias son reales: los archivos no contienen esas columnas. Se contrastó contra las notas de versión del ICFES en el portal, que registran cambios metodológicos en esos años. |
| **Resultado** | Aceptado. Las cuatro ausencias se registraron en `faltantes_no_preguntado.csv` con la distinción "no preguntado en ese año", diferenciándolas de "no respondido". Esto cumple el requisito explícito de la rúbrica sobre distinción de tipos de faltante. |

---

## Entrada 11

| Campo | Contenido |
|---|---|
| **Fecha y etapa** | Fase 4 — Limpieza y estandarización |
| **Objetivo** | Definir la columna `tipo` en `variables_objetivo.csv` y su efecto sobre el motor de limpieza. |
| **Prompt** | Necesito que la columna `tipo` en `variables_objetivo.csv` controle automáticamente la limpieza: preservar ceros a la izquierda en identificadores y códigos, respetar coma decimal en numéricos, aplicar mayúsculas y homologa categorías en texto. ¿Qué valores de tipo propones? |
| **Respuesta obtenida** | El modelo propuso cuatro valores: `cod`, `num`, `int`, `chr`, con comportamientos similares a los requeridos. |
| **Verificación aplicada** | Se contrastó la propuesta contra los requisitos del proyecto. Se confirmó que `cod` (texto, preserva ceros) cubre todos los identificadores y códigos DANE/SNIES/ICFES; `chr` cubre variables de texto libre y categóricas; `num` e `int` cubren los puntajes. Se verificó la distribución final sobre las 50 variables objetivo: 5 cod, 7 chr, 8 int, 30 num. |
| **Resultado** | Aceptado. La columna `tipo` quedó como el único punto de control del motor de limpieza, eliminando lógica condicional dispersa en el código. |

---

## Entrada 12

| Campo | Contenido |
|---|---|
| **Fecha y etapa** | Fase 4 — Limpieza y estandarización |
| **Objetivo** | Definir la estructura de `homologacion_categorias.csv` para variables chr que requieren equivalencias más allá de la normalización automática. |
| **Prompt** | El motor ya normaliza mayúsculas, tildes y espacios. ¿Para qué casos necesito `homologacion_categorias.csv` y qué columnas debe tener? |
| **Respuesta obtenida** | El modelo explicó que el archivo es necesario solo para equivalencias que la normalización no resuelve: abreviaturas, errores tipográficos persistentes, categorías renombradas entre años. Propuso columnas `variable_final`, `valor_original`, `valor_final`. |
| **Verificación aplicada** | Se revisaron las 7 variables chr del inventario para identificar casos que la normalización automática no resuelve. Se confirmó que los casos a cubrir son renombres de categorías entre años en variables de jornada, naturaleza del colegio y modalidad del programa. |
| **Resultado** | Aceptado. La estructura de tres columnas es consistente con el diseño del resto de tablas de configuración en `config/`. |

---

## Entrada 13

| Campo | Contenido |
|---|---|
| **Fecha y etapa** | Fase 5 — Validación |
| **Objetivo** | Construir la matriz de cobertura de cohortes (año S11 × año Pro) y calcular tasas de vinculación desagregadas. |
| **Prompt** | Tengo la base consolidada con `periodo_sb11` y `periodo_sbpro`. Necesito una tabla cruzada contando estudiantes emparejados por cada combinación y la tasa de vinculación (emparejados / total con ese S11 en el cruce). ¿Cómo generarla en data.table y exportarla? |
| **Respuesta obtenida** | El modelo generó código con `dcast()` para la tabla cruzada y un join con el total por `periodo_sb11` para calcular la tasa. Propuso exportar tabla de conteos y tabla de tasas por separado. |
| **Verificación aplicada** | Se verificó que la suma total coincidía con el conteo de la base final. Se revisó el patrón de cobertura: cohortes S11 2014–2016 muestran cobertura baja (truncamiento por izquierda); cohortes S11 2021–2024 muestran cobertura baja o cero (censura por derecha); cohortes S11 2016–2020 muestran la zona de observación plena. El patrón es consistente con los tres regímenes anticipados en el diseño. |
| **Resultado** | Aceptado. La interpretación de los tres regímenes (truncamiento, zona plena, censura) se documentó en la sección 5 del informe técnico. |

---

## Entrada 14

| Campo | Contenido |
|---|---|
| **Fecha y etapa** | Fase 6 — Automatización y cierre |
| **Objetivo** | Diseñar validaciones automáticas que detengan la ejecución ante datos inesperados. |
| **Prompt** | Quiero que el script falle ruidosamente si aparece una categoría chr no registrada en `homologacion_categorias.csv` o un puntaje fuera del rango de `rangos_validos.csv`. ¿Cómo implementar con `stop()` y mensajes que identifiquen variable, valor y archivo de origen? |
| **Respuesta obtenida** | El modelo generó funciones `validar_categorias()` y `validar_rangos()` que leen los archivos de configuración, comparan con los datos procesados y llaman a `stop()` con mensaje informativo. |
| **Verificación aplicada** | Se introdujeron deliberadamente una categoría falsa y un puntaje de 999 en datos de prueba. Ambas funciones detuvieron la ejecución con mensajes claros que identificaban variable, valor y archivo. Se verificó que sobre los datos reales no se disparó ningún `stop()`, confirmando consistencia entre la limpieza y las tablas de configuración. |
| **Resultado** | Aceptado. Las funciones se integraron en `5-LIMPIEZA_RANGOS.R`, último script de limpieza antes de la exportación final. Esto cubre el requisito de "validaciones que fallen ruidosamente" de la rúbrica A. |

---

## Entrada 15

| Campo | Contenido |
|---|---|
| **Fecha y etapa** | Fase 6 — Automatización y cierre |
| **Objetivo** | Migrar rutas absolutas a estructura relativa y verificar reproducibilidad en sesión limpia. |
| **Prompt** | El pipeline tiene rutas absolutas en varios scripts. ¿Cómo migrarlo a rutas relativas con el paquete `here` de R para que funcione en cualquier máquina sin modificar código? Dame también un checklist de reproducibilidad para verificar antes de la entrega. |
| **Respuesta obtenida** | El modelo explicó el uso de `here::here()` como referencia al directorio raíz del proyecto y generó un checklist de 8 puntos: rutas relativas en todos los scripts, `sessionInfo()` exportada, `set.seed()` declarado, `.gitignore` con `data/raw/`, `README.md` con instrucciones de descarga de DataICFES, ejecución desde `rm(list=ls())`, verificación de ausencia de archivos generados antes de correr, y prueba de transferencia a otro equipo. |
| **Verificación aplicada** | Se ejecutó el flujo completo desde una sesión con `rm(list=ls())` y sin ningún archivo en `data/processed/`. El flujo completó sin errores. Se confirmó que todos los entregables se regeneraron con resultados idénticos (mismo número de filas, mismo hash MD5 del CSV final). El proyecto está configurado con GitHub Desktop sin línea de comandos. |
| **Resultado** | Aceptado. El checklist se incorporó al `README.md`. La migración a `here` eliminó las rutas absolutas y la corrección se distribuyó entre `4-CODIGO PARA RENOMBRAR.R` y `5-LIMPIEZA_RANGOS.R`. |

---

*Nota metodológica: esta bitácora registra las interacciones con impacto directo sobre el código o las decisiones metodológicas. Las entradas 4, 6 y 8 documentan errores del modelo detectados y corregidos antes de afectar la base de datos. Como regla general del equipo, ningún nombre de variable, rango de puntaje ni categoría propuesto por el modelo fue aceptado sin verificación previa en los archivos fuente o en los diccionarios oficiales del ICFES.*
