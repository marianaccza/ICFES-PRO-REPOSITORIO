# Registro de decisiones metodológicas
 
**Proyecto 1 · Integración de datos ICFES · Estadística Industrial**
Universidad del Magdalena · Semestre 2026-II
Docente: Enrique J. De La Hoz Domínguez
Equipo: · Valentina Cabarcas De La Hoz
        · Mariana Carrillo Candanoza
        · Karol Margarita Freyle Alvear

---
 
## D1 · Ventana temporal y archivos efectivamente disponibles
 
**Fecha:** 21/08/2026.
**Etapa:** Fase 2 — exploración
 
**Decisión.** Se trabaja con los periodos efectivamente publicados en DataICFES
a la fecha de consulta:
 
| Prueba | Periodos disponibles | Archivos |
|---|---|---|
| Saber 11 | 2014-1 a 2025-2 | 24 (dos por año) |
| Saber Pro | 2014 a 2024 | 11 (uno por año, módulos de competencias genéricas) |
 
Fecha de consulta a DataICFES: Entre el 18/08/2026 y 19/08/2026
 
**Alternativas consideradas.** Asumir la ventana completa 2014–2025 para ambas
pruebas sin verificar la disponibilidad real.
 
**Justificación.** El enunciado exige confirmar la disponibilidad efectiva de
los microdatos y declararla explícitamente. Saber Pro no tiene publicación de
de los resultados del 2025 y el archivo oficial de cruce tampoco registra 
relaciones con ese año, de modo que declarar 2025 para Saber Pro habría supuesto
datos inexistentes.
 
**Consecuencia.**
1. Se realiza la respectiva modificación del archivo config con las fechas que
   sí se trabajaran para los resultados del Saber Pro (2014-2025).
2. El archivo de cruce contiene relaciones cuyo Saber 11 se remonta hasta el año
   2000. El estudio se restringe deliberadamente a 2014–2025 por definición del
   proyecto.
   
---

## D2 · Codificación y separador de los archivos fuente

**Fecha:** 21/08/2026.
**Etapa:** Fase 2 — exploración

**Decisión.** Se adopta la detección automática del separador por archivo,
verificada contra el número de columnas resultante, y se confirma `UTF-8` como
codificación de lectura para la totalidad de los archivos fuente. Los
parámetros de lectura se declaran en `config/config.yml`; ningún script del
flujo los fija internamente.

**Evidencia.** `docs/inventario_archivos.csv` registra, para cada uno de los 36
archivos, el separador detectado y la codificación empleada, junto con el número
de filas y columnas resultantes. El resultado es homogéneo:

| Atributo | Valor | Archivos |
|---|---|---:|
| Extensión | `.txt` | 36 de 36 |
| Separador | `;` | 36 de 36 |
| Codificación | `UTF-8` | 36 de 36 |

Ningún archivo presentó separador indeterminado ni resultó leído como columna
única, situación que sería la manifestación típica de un delimitador mal
detectado.

**Justificación.** El separador no se asumió: se determinó por conteo de
delimitadores candidatos sobre la primera línea de cada archivo y se validó
contra el número de columnas obtenido, que resulta coherente con la estructura
esperada de cada prueba (entre 57 y 138 columnas en Saber 11, entre 90 y 120 en
Saber Pro, y 4 en el archivo de cruce). La codificación se verificó sobre
variables de texto con caracteres acentuados y `ñ` —nombres de municipio,
colegio e institución—, sin detectarse caracteres de reemplazo ni secuencias mal
formadas.

**Consecuencia.** La homogeneidad del formato permite un tratamiento uniforme de
las tres fuentes, sin excepciones por archivo ni por periodo. Si una publicación
futura empleara otro delimitador o codificación, la detección automática lo
resolvería sin intervención; en caso contrario, bastaría ajustar los parámetros
de lectura en `config/config.yml` sin modificar código.
 
---

## D3 · Comparabilidad de puntajes a lo largo de la serie

**Fecha:** 22/08/2026
**Etapa:** Fase 2 — exploración

**Decisión.** Se conservan todos los puntajes en su escala original. No se
construye ninguna variable derivada ni se aplica transformación propia. La
situación de cada prueba es distinta:

1. **Saber 11.** Las escalas son estables en toda la ventana. Los puntajes son
   directamente comparables entre periodos.
2. **Saber Pro.** Existe una ruptura de escala entre 2015 y 2016 que impide
   comparar los módulos de competencias genéricas de 2014–2015 con los de
   2016–2024. Se conservan ambos tramos y la discontinuidad se declara como
   limitación del estudio.
3. Se conservan además los percentiles publicados por el ICFES, disponibles
   desde 2016 en ambas pruebas, por constituir una medida de posición relativa
   dentro de cada cohorte.

**Evidencia.** `docs/perfil_puntajes_muestra.csv` — mínimo, máximo, media y
desviación estándar de cada variable de puntaje, por periodo, calculados sobre
una muestra de 5.000 registros por archivo.

### Saber 11 — escalas estables

| Variable | Escala observada | Media (rango entre periodos) |
|---|---|---|
| `punt_global` | 0–500 en los 23 periodos desde 20142 | 245 – 300 |
| Áreas (`punt_*`) | 0–100 en toda la serie | 46 – 68 |

No se observa ningún salto de escala. Las variaciones de media entre periodos
son atribuibles a la composición de la población evaluada, no al instrumento.

**Efecto de calendario.** Se observa una diferencia sistemática entre las dos
aplicaciones anuales: los periodos terminados en 1 presentan medias
consistentemente superiores a los terminados en 2. En `punt_global`, 20211
registra una media de 300,4 frente a 245,2 en 20212. La diferencia se repite en
los once años y en todas las áreas. No corresponde a un cambio de escala sino a
que ambas aplicaciones evalúan poblaciones distintas —calendario B y calendario
A—, con composición institucional diferente. Por esta razón se conserva el
periodo completo (`AAAAP`) y no únicamente el año.

**Validación de los recalificados de 2014-1.** El perfil confirma que las
variables recalificadas son compatibles con la serie vigente, mientras que los
puntajes originales de ese periodo no lo son:

| Variable en 20141 | Mín. | Máx. | Media | Desv. |
|---|---:|---:|---:|---:|
| `punt_matematicas` (original) | 0 | **109** | 50,05 | 13,71 |
| `recaf_punt_matematicas` | 0 | 100 | 55,04 | 12,38 |
| `punt_ingles` (original) | 0 | 100 | 54,39 | 19,56 |
| `recaf_punt_ingles` | 0 | 100 | 58,88 | 18,26 |

El puntaje original de matemáticas excede el máximo de 100 vigente en el resto
de la serie, lo que confirma que pertenece a otra escala. Las versiones
recalificadas se ajustan al rango 0–100 y presentan medias y desviaciones
consistentes con los periodos siguientes. Esta evidencia respalda la decisión
D1b de emplear los recalificados como fuente única de ese periodo.

### Saber Pro — ruptura de escala entre 2015 y 2016

| Módulo | 2014–2015 | 2016–2024 |
|---|---|---|
| Razonamiento cuantitativo | 0–17, media ≈ 10, desv. ≈ 1,0 | 0–300, media ≈ 155, desv. ≈ 32 |
| Lectura crítica | 0–15, media ≈ 10, desv. ≈ 1,0 | 0–300, media ≈ 158, desv. ≈ 31 |
| Competencias ciudadanas | 0–16, media ≈ 10, desv. ≈ 1,0 | 0–300, media ≈ 154, desv. ≈ 33 |
| Comunicación escrita | 7–14, media ≈ 9,8, desv. ≈ 1,0 | 0–300, media ≈ 147, desv. ≈ 40 |
| Inglés | 0–15, media ≈ 9,6, desv. ≈ 0,9 | 0–300, media ≈ 166, desv. ≈ 34 |

La discontinuidad es inequívoca y afecta a los cinco módulos simultáneamente.
Un puntaje de 2015 y uno de 2016 no son cantidades del mismo tipo.

`punt_global` de Saber Pro solo se publica desde 2016, por lo que no presenta
esta discontinuidad: toda su serie está en la escala vigente.

**Alternativas consideradas.**

1. *Conservar los puntajes originales y declarar la limitación.* Adoptada.
2. *Construir una medida estandarizada propia* (puntaje z o percentil calculado
   por el equipo dentro de cada periodo). Descartada: el ICFES ya publica
   percentiles oficiales desde 2016, y calcular una estandarización propia
   introduciría una transformación sin respaldo metodológico existiendo la
   medida oficial.
3. *Restringir la ventana de Saber Pro a 2016–2024.* Descartada. Su efecto
   práctico sería reducido —las columnas de Saber Pro de 2014 a 2017 aportan en
   conjunto 5.923 relaciones elegibles, el 0,74 % del total según
   `docs/diagnostico_cruces_periodos.csv`—, pero se prefiere conservar los
   registros y señalar la discontinuidad antes que eliminar observaciones
   válidas.

**Justificación.** El criterio rector es que conservar el valor original y
documentar la limitación es preferible a aplicar una transformación sin
fundamento. Las escalas se verificaron empíricamente sobre los datos, no se
asumieron a partir de la documentación.

**Consecuencia.**

1. Los puntajes se declaran en `config/homologacion_variables.csv` sin
   transformación, y los percentiles oficiales de ambas pruebas se conservan
   junto a ellos.
2. Los registros de Saber Pro de 2014 y 2015 se conservan. La discontinuidad
   afecta al uso analítico de esos valores, no a su inclusión en la base.
3. Queda pendiente registrar la advertencia sobre la escala de 2014–2015 en el
   diccionario de la base final, y declararla en la sección de limitaciones del
   informe.
4. Un análisis longitudinal de Saber Pro que abarque 2014–2015 deberá
   segmentarse por tramo de escala o restringirse a los percentiles.

---

## D4 · Presentaciones múltiples en ambas pruebas desde el archivo de cruces

**Fecha:** 22/08/2026
**Etapa:** Fase 2 — exploración

**Hallazgo.** El archivo de cruce no contiene presentaciones múltiples. La
relación entre ambas pruebas es biyectiva.

**Evidencia** — `docs/diagnostico_cruces.txt` y
`docs/diagnostico_cruces_cardinalidad.csv`:

| Indicador | Valor |
|---|---:|
| Pares del archivo de cruce | 2.824.722 |
| Cardinalidad 1:1 | 100 % |
| Consecutivos S11 asociados a más de un Pro | 0 |
| Consecutivos Pro asociados a más de un S11 | 0 |
| Duplicados exactos de las cuatro columnas | 0 |
| Consecutivos asociados a más de un periodo | 0 |

Cada presentación de Saber 11 se vincula con una única presentación de Saber
Pro y viceversa.

**Decisión.** No se requiere definir una regla de selección de presentaciones
para el insumo actual. El criterio a aplicar en caso de multiplicidad se
definirá y documentará en la fase de integración.

**Justificación.** El ICFES entrega el emparejamiento ya resuelto. Establecer
un criterio de selección sobre un insumo biyectivo sería inocuo pero engañoso:
sugeriría que se descartaron presentaciones cuando el archivo no las contiene.

**Consecuencia.**

1. La resolución de presentaciones múltiples no condiciona el diseño de la
   integración con el archivo actual.
2. La biyección del insumo implica que el ICFES resolvió previamente el
   emparejamiento. Un estudiante con dos presentaciones de Saber 11 figura con
   dos consecutivos distintos, sin que el archivo permita identificarlos como
   la misma persona. La unicidad queda garantizada a nivel de par, no de
   persona física; se declara como limitación.

---

## D5 · Unidad de medida del rezago

**Fecha:** 22/08/2026
**Etapa:** Fase 3 — estrategia de integración

**Decisión.** El rezago se calcula como diferencia de **años calendario** entre
el periodo de Saber Pro y el de Saber 11, no como fracción de año.

**Evidencia.** Los periodos registrados en el archivo de cruce muestran que el
quinto dígito no representa un semestre:

- Saber 11: subcódigos 1 y 2.
- Saber Pro: subcódigos 1, 2, 3, 4, 5 y 6.

**Justificación.** El quinto dígito es un código de aplicación, no una fracción
de año, por lo que no admite conversión a decimal. Interpretarlo como semestre
habría producido años calculados erróneos: el periodo `20196` habría dado
2019,5 en lugar de 2019.

**Consecuencia.** Las comparaciones temporales se realizan sobre el entero
`AAAAP` completo y el rezago sobre los cuatro primeros dígitos. Se conservan
los periodos originales de ambas pruebas como variables independientes, según
exige el enunciado.

---
 
## D6 · Convenciones de nomenclatura de la base final

**Fecha:** 23/08/2026.
**Etapa:** Fase 3 — diseño

**Decisión.** Las variables seleccionadas para conservar se homologan mediante
un nombre unificado registrado en `config/homologacion_variables.csv`. Este
nombre conserva una referencia al nombre original de la variable, incorpora un
prefijo que identifica el bloque de información y añade un sufijo que permite
reconocer la prueba de origen.

De acuerdo con los nombres definidos en `homologacion_variables.csv`, se
utilizan las siguientes convenciones:

| Bloque | Prefijo utilizado | Ejemplo |
|---|---|---|
| Llaves y periodo | `llave_` | `llave_estu_consecutivo_s11`, `llave_periodo_Pro` |
| Puntajes | `puntaje_` | `puntaje_punt_matematicas_s11`, `puntaje_mod_razona_cuantitat_punt_Pro` |
| Desempeños | `desempeno_` | `desempeno_desemp_matematicas_s11` |
| Percentiles | `percentil_` | `percentil_percentil_global_s11` |
| Colegio | `colegio_` | `colegio_cole_codigo_icfes_s11` |
| Institución de educación superior | `institucion_` | `institucion_inst_cod_institucion_Pro` |
| Programa académico | `programa_` | `programa_estu_prgm_academico_Pro` |
| Geografía | `geografia_` | `geografia_estu_depto_presentacion_s11` |
| Información del estudiante | `estudiante_` | `estudiante_estu_genero_s11` |

Las variables procedentes de Saber 11 terminan en `_s11` (minúscula) y las
procedentes de Saber Pro en `_Pro`. Todos los nombres están en minúscula, sin
tildes, sin espacios y sin `ñ`, conforme a la convención general del proyecto.

**Corrección aplicada.** Una versión anterior de la tabla de homologación usaba
los sufijos `_S11` y `_Pro` con mayúscula inicial en ambos. Al verificar
contra los archivos procesados se detectó inconsistencia: `_S11` no seguía la
convención de minúscula declarada. Se estandarizó a `_s11` para Saber 11
manteniendo `_Pro` para Saber Pro. El cambio se aplicó directamente en
`config/homologacion_variables.csv` sin modificar código.

El identificador `estu_consecutivo` se conserva con su nombre original en
ambas fuentes sin prefijo ni sufijo, dado que el cruce opera sobre los
archivos antes de la homologación y el `config.yml` lo referencia por su
nombre original (`col_id_en_s11: "estu_consecutivo"`).

En algunos periodos, variables con nombres originales diferentes fueron
asignadas al mismo `nombre_unificado` cuando correspondían a la misma variable
que se decidió homologar. Estas equivalencias quedan registradas explícitamente
por periodo en `config/homologacion_variables.csv`.

**Alternativas consideradas.** Conservar únicamente los nombres originales del
ICFES sin establecer una nomenclatura unificada.

**Justificación.** La nomenclatura definida permite mantener la trazabilidad
entre el nombre original y el nombre utilizado posteriormente en el proceso de
integración, distinguir claramente la prueba de procedencia y organizar las
variables según el tipo de información al que pertenecen. Además, al registrar
la equivalencia por prueba y periodo en una tabla externa, las reglas de
homologación quedan explícitas y pueden ser aplicadas reproduciblemente por el
código.

**Consecuencia.** La correspondencia entre `prueba`, `periodo`, `variable`
original y `nombre_unificado` queda registrada en
`config/homologacion_variables.csv`. La decisión previa sobre cuáles variables
se conservan o se descartan queda documentada en
`docs/clasificacion_variables.csv`.

---


## D7 · Llave de vinculación Saber 11 ↔ Saber Pro
 
**Fecha:** 23/08/2026
**Etapa:** Fase 3 — estrategia de integración

**Decisión.** Se adopta el archivo oficial de cruce del ICFES
(*Cruce Examen Saber 11 - Examen Saber Pro.txt*) como tabla puente. La
vinculación se realiza mediante el par de identificadores
`estu_consecutivo_sb11` ↔ `estu_consecutivo_sbpro`, que corresponden a la
columna `estu_consecutivo` de los microdatos de cada prueba.

El identificador se conserva con su nombre original `estu_consecutivo` en
ambas fuentes, sin prefijo ni sufijo. En `config/config.yml`, los parámetros
`col_id_en_s11` y `col_id_en_pro` se declaran como `"estu_consecutivo"`, dado
que el cruce opera sobre los consolidados antes de la homologación de nombres.

**Evidencia** — `docs/diagnostico_cruces.txt`,
`docs/diagnostico_cruces_resumen.csv`, `docs/diagnostico_cruces_cardinalidad.csv`:

| Indicador | Valor |
|---|---:|
| Filas del archivo de cruce | 2.824.722 |
| Consecutivos Saber 11 únicos | 2.824.722 |
| Consecutivos Saber Pro únicos | 2.824.722 |
| Pares únicos | 2.824.722 |
| Cardinalidad 1:1 | 100 % |
| Consecutivos S11 asociados a más de un Pro | 0 |
| Consecutivos Pro asociados a más de un S11 | 0 |
| Duplicados exactos | 0 |
| Faltantes en los cuatro campos | 0 % |
| Consecutivos asociados a más de un periodo | 0 |
| Periodos con formato inválido | 0 |
| Relaciones con Saber Pro estrictamente posterior | 2.821.721 (99,89 %) |
| Relaciones elegibles para la ventana del proyecto | 800.618 (28,34 %) |

El archivo constituye una biyección exacta entre presentaciones de ambas pruebas.

**Verificación de correspondencia con los microdatos.** Se contrastó el formato
de los identificadores, no únicamente su nombre:

| Fuente | Formato observado |
|---|---|
| `estu_consecutivo_sb11` (cruce) | 15–18 caracteres, alfanumérico |
| `estu_consecutivo` (microdatos Saber 11) | prefijo `SB11` + periodo + secuencia |
| `estu_consecutivo_sbpro` (cruce) | 14 caracteres fijos, alfanumérico |
| `estu_consecutivo` (microdatos Saber Pro) | prefijo `EK` + año + código de aplicación + secuencia |

Ambos identificadores incorporan el periodo de aplicación dentro del propio
código, lo que confirma que el archivo de cruce y los microdatos provienen de
la misma numeración.

**Alternativas descartadas.**

- *Cruce por nombre del estudiante.* Los microdatos están anonimizados.
- *Cruce por número de documento.* Tampoco disponible en microdatos anonimizados.
- *Cruce probabilístico por atributos comunes* (colegio, fecha de nacimiento,
  municipio). Exige supuestos sobre la estabilidad de esos atributos entre
  pruebas, produce emparejamientos no verificables y no permite auditar el
  resultado. Se descarta por trazabilidad.

**Consecuencia sobre la base final.**

1. El universo queda limitado a los estudiantes presentes en el archivo de
   cruce. Un estudiante que presentó ambas pruebas pero no figura en el puente
   no puede vincularse.
2. El techo teórico de emparejamiento es de **800.618 relaciones**. Toda
   diferencia por debajo de esa cifra al final del flujo constituye pérdida
   atribuible al procedimiento propio, no al insumo.
3. El cruce se realiza exclusivamente por `estu_consecutivo`, nunca por
   periodo: la convención de periodo del nombre de archivo (1, 2) no coincide
   con el código de aplicación que registran los microdatos y el identificador
   (1, 2, 3, 4).

**Limitación derivada.** La biyección implica que el ICFES resolvió
previamente el emparejamiento. Un estudiante con dos presentaciones de Saber 11
aparece con dos consecutivos distintos, sin que el archivo permita
identificarlos como la misma persona. La unicidad queda garantizada a nivel de
par, no de persona física. Se documenta en la sección de limitaciones del
informe.

---


## D8 · Identificadores de Saber 11 con formato extendido

**Fecha:** 23/08/2026
**Etapa:** Fase 2 — exploración

**Hallazgo.** El inventario detectó dos longitudes en el identificador
`estu_consecutivo` de Saber 11: el formato estándar de 16 caracteres
(`SB11` + periodo + secuencia) y un formato extendido de 21, en el que el
periodo aparece repetido. El archivo de cruce reporta identificadores de 15 a
18 caracteres, por lo que los registros del formato extendido podrían no estar
representados en la tabla puente.

**Verificación.** Se ejecutó `R/2A-VERIFICARIDSs.R` sobre la columna completa
de los 24 archivos, sin muestreo. Resultado
(`docs/verificacion_ids_s11.csv`, `docs/verificacion_ids_s11_matriz.csv`):

| Periodo | Registros | Formato de 21 caracteres |
|---|---:|---:|
| 20162 | 525.053 | 8 |
| 20172 | 519.399 | 2 |
| 20202 | 483.082 | 2 |
| Los 21 periodos restantes | — | 0 |
| **Total Saber 11** | **6.623.516** | **12** |

El formato extendido afecta a 12 registros, el 0,0002 % del total. Ningún
registro carece de identificador en ninguno de los 24 archivos.

**Decisión.** No se aplica tratamiento especial. Los registros con formato
extendido se procesan igual que los demás; si no encuentran contraparte en el
archivo de cruce, quedan fuera de la base final por la misma vía que cualquier
registro no emparejado, sin regla adicional.

**Alternativas descartadas.**

- *Normalizar el identificador extendido eliminando el periodo repetido.*
  Se descarta: supondría reconstruir un identificador que el ICFES no publica
  en esa forma, sin garantía de que el resultado corresponda al mismo
  examinado. El volumen afectado no justifica el riesgo.
- *Excluir explícitamente esos registros.* Innecesario: si no están en el
  puente no se emparejan de todos modos.

**Consecuencia.** El riesgo identificado en la exploración queda acotado y
descartado como fuente de pérdida relevante. La verificación confirma que
6.623.504 de 6.623.516 identificadores de Saber 11 son compatibles en formato
con el archivo de cruce. Una eventual brecha entre las 800.618 relaciones
elegibles previstas y el resultado de la integración no será atribuible a este
factor.

---

## D9 · Tipificación de variables según los diccionarios oficiales

**Fecha:** 23/08/2026
**Etapa:** Fase 3 — configuración

**Decisión.** Cada variable conservada se tipifica contrastando su definición
en el diccionario oficial del ICFES (Saber 11, actualización abril 2026; Saber
Pro, actualización julio 2025), no por inspección de los datos. El tipo
controla la limpieza que el motor aplica: `cod` preserva ceros a la izquierda,
`num` respeta la coma decimal, `int` convierte a entero, `chr` normaliza
mayúsculas, tildes y espacios.

**Correcciones aplicadas tras contrastar con el diccionario.**

| Variable | Tipo anterior | Tipo correcto | Fundamento |
|---|---|---|---|
| `desempeno_desemp_c_naturales_s11` | chr | int | Numérica [1, 4] |
| `desempeno_desemp_lectura_critica_s11` | chr | int | Numérica [1, 4] |
| `desempeno_desemp_matematicas_s11` | chr | int | Numérica [1, 4] |
| `desempeno_desemp_sociales_ciudadanas_s11` | chr | int | Numérica [1, 4] |
| `desempeno_mod_competen_ciudada_desem_pro` | chr | int | Numérica [1, 4] |
| `desempeno_mod_comuni_escrita_desem_pro` | chr | int | Numérica [1, 4] |
| `desempeno_mod_lectura_critica_desem_pro` | chr | int | Numérica [1, 4] |
| `desempeno_mod_razona_cuantitat_desem_pro` | chr | int | Numérica [1, 4] |

**Excepciones documentadas.**

Los desempeños de inglés en ambas pruebas se conservan como `chr`:

- Saber 11 (`desempeno_desemp_ingles_s11`): escala `A-`, `A1`, `A2`, `B+`, `B1`
- Saber Pro (`desempeno_mod_ingles_desem_pro`): escala `-A1`, `A1`, `A2`, `B1`, `B2`

Las escalas no son idénticas entre pruebas y no se homologan entre sí.

Las siguientes variables se declaran como `cod` aunque el diccionario las marque
como *Numérica*, para preservar los ceros a la izquierda:

| Variable | Descripción |
|---|---|
| `estu_consecutivo` | Identificador del estudiante (ambas pruebas) |
| `periodo` | Periodo de presentación (ambas pruebas) |
| `programa_estu_snies_prgmacademico_pro` | Código SNIES del programa académico |

La categoría `NO APLICA` de `institucion_inst_caracter_academico_pro` no es un
faltante sino una categoría legítima del diccionario oficial. Debe excluirse de
la lista de centinelas para esa variable en la limpieza.

**Consecuencia.** `config/variables_objetivo.csv` quedó con 50 filas y los
8 cambios de tipo verificados contra los diccionarios, aplicados antes de la
Etapa 4.

---

## D10 · Script `R/4-CODIGO PARA RENOMBRAR.R`

**Fecha:** 25/08/2026
**Etapa:** Fase 3 — configuración

**Tarea.** Crear un script en R que leyera cada archivo de microdatos de Saber
11 y Saber Pro, renombrara las columnas según `config/homologacion_variables.csv`
y descartara las que no tuvieran regla declarada. El resultado son archivos
procesados con los nombres finales unificados listos para la integración.

**Descripción del script.** `R/4-CODIGO PARA RENOMBRAR.R` ejecuta los
siguientes pasos para cada archivo:

1. Detecta el periodo a partir del nombre del archivo (formato `AAAA` o `AAAAP`).
2. Detecta la prueba (`SABER11` o `SABERPRO`) a partir del nombre del archivo.
3. Filtra las reglas de homologación exactamente para ese periodo y prueba.
4. Renombra las columnas al `nombre_unificado` declarado en la homologación.
5. Descarta las columnas sin regla.
6. Guarda el resultado conservando el nombre original del archivo.

Genera además `_log_renombrado.csv`  con el resumen de
columnas conservadas, descartadas y no encontradas por archivo.

**Resultado.** Las bases procesadas quedaron con las siguientes columnas:

- **Saber 11:** 20 variables con nombres finales unificados.
- **Saber Pro:** 30 variables con nombres finales unificados.

**Problemas encontrados y correcciones aplicadas.**

*Problema 1 — Rutas absolutas con barras invertidas de Windows.* Las versiones
iniciales del script declaraban las rutas con la convención de Windows (`\`),
que R interpreta como caracteres de escape y lanza el error:
`'\U' used without hex digits in character string`.

Corrección: la versión definitiva usa el paquete `here`, que construye las
rutas relativas al archivo `.Rproj` del proyecto, sin importar en qué
computador o carpeta esté clonado el repositorio:

```r
RUTA_HOMOLOG <- here("config", "homologacion_variables.csv")
RUTA_RAW_S11 <- here("data", "raw", "saber11")
```

Esto hace el script completamente portátil: corre igual en el computador de
cualquier integrante sin modificar ninguna ruta.

*Problema 2 — Colisión falsa por choque de nombres en `data.table`.* La
variable local `periodo` tenía el mismo nombre que la columna `periodo` de la
tabla de homologación. `data.table` interpretaba la comparación como
`periodo == periodo` —siempre verdadero—, cargando las reglas de todos los
periodos simultáneamente y generando colisiones falsas.

Corrección: renombrar la columna interna a `periodo_hom` y la variable local
a `p_exacto`, de modo que el filtro quedara como `periodo_hom == p_exacto`
sin ambigüedad.


**Evidencia.** `data/processed/_log_renombrado.csv` — resumen por archivo de
columnas originales, conservadas, descartadas y objetivo sin dato.

**Limitación detectada.** El script depende de que el nombre del archivo
contenga el periodo en formato `AAAA` o `AAAAP`. Archivos con nombre distinto
son omitidos con aviso en consola.

---

## D11 · Variables calculadas en Saber Pro: desempeños, percentiles y puntaje global

**Fecha:** 29/08/2026
**Etapa:** Fase 3 — construcción de variables (`3-CALCULO_DE_VARIABLES.R`)

**Decisión.** Se calculan e incorporan a cada archivo procesado de Saber Pro
únicamente las variables que no vienen precalculadas en la fuente para ese año,
identificadas contrastando la tabla de disponibilidad del diccionario oficial
(julio 2025) con el contenido real de cada archivo. Los nombres de las variables
calculadas conservan exactamente los nombres originales del diccionario ICFES
con sufijo `_pro`.

**Disponibilidad real por año — variables que NO vienen en la fuente:**

| Variable | 2014 | 2015 | 2016 | 2017 | 2018 | 2021 |
|---|:---:|:---:|:---:|:---:|:---:|:---:|
| `puntaje_punt_global_pro` | ✓ | ✓ | − | − | − | − |
| `desempeno_mod_competen_ciudada_desem_pro` | ✓ | ✓ | − | − | − | − |
| `desempeno_mod_lectura_critica_desem_pro` | ✓ | ✓ | − | − | − | − |
| `desempeno_mod_razona_cuantitat_desem_pro` | ✓ | ✓ | − | − | − | ✓ |
| `desempeno_mod_comuni_escrita_desem_pro` | ✓ | ✓ | ✓ | ✓ | ✓ | − |
| `percentil_mod_competen_ciudada_pnal_pro` | ✓ | ✓ | − | − | − | − |
| `percentil_mod_lectura_critica_pnal_pro` | ✓ | ✓ | − | − | − | − |
| `percentil_mod_razona_cuantitativo_pnal_pro` | ✓ | ✓ | − | − | − | − |
| `percentil_mod_ingles_pnal_pro` | ✓ | ✓ | − | − | − | − |
| `percentil_mod_comuni_escrita_pnal_pro` | ✓ | ✓ | ✓ | ✓ | ✓ | − |
| `percentil_percentil_global_pro` | ✓ | ✓ | − | − | − | − |
| `percentil_mod_competen_ciudada_pnbc_pro` | ✓ | ✓ | ✓ | ✓ | ✓ | − |
| `percentil_mod_lectura_critica_pnbc_pro` | ✓ | ✓ | ✓ | ✓ | ✓ | − |
| `percentil_mod_razona_cuantitativo_pnbc_pro` | ✓ | ✓ | ✓ | ✓ | ✓ | − |
| `percentil_mod_ingles_pnbc_pro` | ✓ | ✓ | ✓ | ✓ | ✓ | − |
| `percentil_mod_comuni_escrita_pnbc_pro` | ✓ | ✓ | ✓ | ✓ | ✓ | − |
| `percentil_percentil_nbc_pro` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |

**Nota sobre 2016-2018:** `desempeno_mod_comuni_escrita_desem_pro` y
`percentil_mod_comuni_escrita_pnal_pro` no figuran en la tabla de disponibilidad
del diccionario para esos años (confirmado sobre el archivo fuente). Se calculan
desde el puntaje crudo igual que en 2014-2015. Los demás desempeños (LC, RQ, CC)
y percentiles nacionales (LC, RQ, CC, ING) sí vienen en la fuente para 2016-2018
y no se recalculan.

**Fórmulas y umbrales aplicados.**

*Puntaje global* (2014-2015 únicamente): promedio simple de los cinco módulos
genéricos, redondeado al entero más próximo. Escala resultante 0-300. No se
calcula para años posteriores porque `punt_global` ya viene en la fuente.

```r
puntaje_punt_global_pro = round((LC + RQ + CC + CE + ING) / 5)
```

*Niveles de desempeño*: umbrales oficiales verificados en los documentos
técnicos publicados por el ICFES (agosto 2024). Cuatro niveles, escala 1-4.

| Módulo | Nivel 1 | Nivel 2 | Nivel 3 | Nivel 4 |
|---|---|---|---|---|
| Lectura Crítica (LC) | 0–124 | 125–157 | 158–199 | 200–300 |
| Razonamiento Cuantitativo (RQ) | 0–125 | 126–153 | 154–202 | 203–300 |
| Competencias Ciudadanas (CC) | 0–124 | 125–156 | 157–199 | 200–300 |
| Comunicación Escrita (CE) | 0–115 | 116–149 | 150–183 | 184–300 |

Inglés no tiene nivel numérico 1-4. Su desempeño es categórico (`-A1`, `A1`,
`A2`, `B1`, `B2`) y viene directamente en `mod_ingles_desem` en todos los años.
No se calcula.

*Percentil nacional* (`pnal`): rango del evaluado sobre el total de presentantes
válidos del mismo periodo, calculado con `rank(..., ties.method = "max")`
dividido entre n, redondeado al entero. Equivalente metodológico al percentil
nacional publicado por el ICFES.

*Percentil por NBC* (`pnbc`): mismo cálculo de rango restringido al subconjunto
de evaluados con el mismo valor en `estu_nucleo_pregrado`. No viene en la fuente
para ninguno de los años trabajados; se calcula siempre.

*Limpieza previa al cálculo*: los puntajes con valor fuera del rango 0-300 se
anulan (`NA`) antes de cualquier operación. Los registros afectados quedan sin
dato en todas las variables derivadas de ese módulo.

**Justificación de la diferenciación por año.**

Para 2014-2015 los archivos fuente contienen únicamente los cinco puntajes
crudos de módulo; ningún percentil, desempeño ni puntaje global viene
precalculado. La ruptura de escala documentada en D3 (puntajes 2014-2015 en
escala aproximada 0-17) implica que esos valores no son comparables en magnitud
con los de años posteriores, pero los niveles de desempeño y los percentiles sí
son comparables entre cohortes porque se construyen de forma relativa dentro de
cada periodo; por eso se calculan para todos los años.

Para 2016-2018 los archivos incluyen desempeños de LC, RQ y CC, percentiles
nacionales de LC, RQ, CC e inglés, y el puntaje global; no incluyen el desempeño
ni el percentil nacional de Comunicación Escrita, ni ningún percentil por NBC.

Para 2021 el archivo trae prácticamente todo; solo faltan el desempeño de RQ y
el percentil por NBC del puntaje global.

**Consecuencia.**

1. Todos los archivos procesados (`SaberPro_AAAA_procesado.csv`) quedan con las
   17 variables calculadas presentes en todas las filas, lo que permite
   tratamiento uniforme en las etapas siguientes.
2. Los puntajes crudos de 2014-2015 se conservan sin transformación, conforme
   a D3. Las variables calculadas sobre ellos son coherentes dentro de su
   cohorte pero no comparables en escala con 2016-2024.
3. Las variables que ya vienen en la fuente no se recalculan ni se sobreescriben;
   se usan directamente tal como las publica el ICFES.

---

## D12 · Limpieza y validación de rangos (`R/5-LIMPIEZA_RANGOS.R`)

**Fecha:** 29/08/2026
**Etapa:** Fase 3 — configuración

**Decisión.** Se creó el script `R/5-LIMPIEZA_RANGOS.R` para aplicar
validaciones de rango sobre las variables numéricas de los archivos procesados,
marcar valores fuera de rango y verificar los dominios de variables de texto.

**Funcionamiento.**

1. Lee los archivos de `data/processed icfes/` y `data/processed pro/`.
2. Contrasta cada variable numérica contra `config/rangos_validos.csv`.
3. Los valores fuera de rango se marcan como `NA` con registro en el log;
   no se eliminan registros.
4. Aplica los dominios de categorías textuales: `desempeno_desemp_ingles_s11`
   acepta `A-`, `A1`, `A2`, `B+`, `B1`; `desempeno_mod_ingles_desem_pro`
   acepta `-A1`, `A1`, `A2`, `B1`, `B2`.
5. Verifica los nombres finales contra `config/homologacion_variables.csv`
   para detectar desajustes entre versiones.
6. Guarda los archivos limpios en `data/clean icfes/` y `data/clean pro/`.

**Consecuencia.** Los archivos en `data/clean/` son los insumos directos de
la integración. Cualquier valor que supere los rangos declarados queda
registrado antes de llegar a la base final, cumpliendo el requisito de la
rúbrica A de validaciones que detienen o alertan ante datos inesperados.

---