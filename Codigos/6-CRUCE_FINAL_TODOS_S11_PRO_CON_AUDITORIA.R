# =============================================================================
# 6-CRUCE_FINAL_TODOS_S11_PRO.R
# Integración longitudinal completa Saber 11 -> Saber Pro
#
# REGLAS DEL PROYECTO
#   1) Lee TODOS los archivos disponibles en:
#        data/clean icfes
#        data/clean pro
#   2) Usa como puente:
#        data/raw/cruces/Cruce Examen Saber 11 - Examen Saber Pro
#   3) Saber Pro debe ser ESTRICTAMENTE posterior a Saber 11.
#   4) Presentaciones múltiples:
#        - conservar el Saber 11 MÁS RECIENTE de cada estudiante;
#        - conservar el PRIMER Saber Pro posterior a ese Saber 11.
#   5) La base final debe tener UN SOLO REGISTRO POR ESTUDIANTE.
#   6) No usa rutas absolutas del computador.
#   7) Procesa los microdatos archivo por archivo para reducir uso de memoria.
#
# SALIDAS
#   output/base_final.csv
#   docs/reporte_cruce_final.csv
#   docs/reporte_archivos_cruce_final.csv
#   docs/auditoria_cruce/ (reporte completo de validación)
# =============================================================================

suppressPackageStartupMessages({
  library(data.table)
})

RUTA_BASE <- getwd()
CARPETA_S11    <- file.path(RUTA_BASE, "clean")
CARPETA_PRO    <- file.path(RUTA_BASE, "clean")
CARPETA_CRUCES <-file.path(RUTA_BASE)

CARPETA_OUTPUT <- file.path(RUTA_BASE, "bases")
CARPETA_DOCS   <- file.path(RUTA_BASE, "bases")

RUTA_SALIDA <- file.path(CARPETA_OUTPUT, "base_final.csv")
RUTA_REPORTE <- file.path(CARPETA_DOCS, "reporte_cruce_final.csv")
RUTA_REPORTE_ARCHIVOS <- file.path(CARPETA_DOCS, "reporte_archivos_cruce_final.csv")

# Configuraciones usadas para la auditoría final.
RUTA_HOMOLOG <- file.path(RUTA_BASE,"homologacion_variables.csv")
RUTA_HOMOLOG <- file.path(RUTA_BASE,"rangos_validos.csv")

# Carpeta automática del reporte de validación exigido por el profesor.
CARPETA_AUDITORIA <- file.path(CARPETA_DOCS, "auditoria_cruce")

RUTA_RESUMEN_BASE       <- file.path(CARPETA_AUDITORIA, "01_resumen_base_final.csv")
RUTA_MATRIZ_LONG        <- file.path(CARPETA_AUDITORIA, "02_matriz_cobertura_cohortes_long.csv")
RUTA_MATRIZ_WIDE        <- file.path(CARPETA_AUDITORIA, "03_matriz_cobertura_cohortes.csv")
RUTA_TASAS_COHORTE      <- file.path(CARPETA_AUDITORIA, "04_tasas_vinculacion_cohorte.csv")
RUTA_REGIMENES          <- file.path(CARPETA_AUDITORIA, "05_lectura_tres_regimenes.csv")
RUTA_REZAGO             <- file.path(CARPETA_AUDITORIA, "06_distribucion_rezago.csv")
RUTA_REZAGO_RESUMEN     <- file.path(CARPETA_AUDITORIA, "07_resumen_rezago.csv")
RUTA_FALTANTES          <- file.path(CARPETA_AUDITORIA, "08_faltantes_por_variable.csv")
RUTA_RANGOS_AUDITORIA   <- file.path(CARPETA_AUDITORIA, "09_auditoria_rangos.csv")
RUTA_CONTROL_UNICIDAD   <- file.path(CARPETA_AUDITORIA, "10_control_unicidad_temporal.csv")

dir.create(CARPETA_OUTPUT, recursive = TRUE, showWarnings = FALSE)
dir.create(CARPETA_DOCS, recursive = TRUE, showWarnings = FALSE)
dir.create(CARPETA_AUDITORIA, recursive = TRUE, showWarnings = FALSE)

# =============================================================================
# 3. Nombres actuales de las llaves
# =============================================================================
# En los archivos homologados de Saber 11 y Saber Pro:
LLAVE_S11_ORIG   <- "estu_consecutivo"
PERIODO_S11_ORIG <- "periodo"

LLAVE_PRO_ORIG   <- "estu_consecutivo"
PERIODO_PRO_ORIG <- "periodo"

# Dentro de la base integrada deben diferenciarse:
LLAVE_S11   <- "estu_consecutivo_s11"
PERIODO_S11 <- "periodo_s11"

LLAVE_PRO   <- "estu_consecutivo_pro"
PERIODO_PRO <- "periodo_pro"

ID_PERSONA <- "id_estudiante_cruce"

# =============================================================================
# 4. Utilidades de archivos
# =============================================================================
detectar_separador <- function(ruta) {
  primera <- readLines(
    ruta,
    n = 1L,
    warn = FALSE,
    encoding = "UTF-8"
  )

  candidatos <- c(",", ";", "\t", "|")

  conteos <- vapply(
    candidatos,
    function(s) {
      m <- gregexpr(s, primera, fixed = TRUE)[[1]]
      if (identical(m[1], -1L)) 0L else length(m)
    },
    integer(1)
  )

  if (max(conteos) == 0L) {
    stop("No se pudo detectar el separador de: ", basename(ruta))
  }

  candidatos[which.max(conteos)]
}

leer_tabla <- function(ruta) {
  sep <- detectar_separador(ruta)

  dt <- fread(
    ruta,
    sep = sep,
    colClasses = "character",
    encoding = "UTF-8",
    na.strings = c("", "NA"),
    showProgress = FALSE
  )

  setnames(dt, trimws(names(dt)))
  dt
}

buscar_archivo_cruce <- function() {
  archivos <- list.files(
    CARPETA_CRUCES,
    full.names = TRUE,
    recursive = FALSE,
    ignore.case = TRUE
  )

  encontrados <- archivos[
    grepl(
      "^Cruce Examen Saber 11 - Examen Saber Pro(\\.|$)",
      basename(archivos),
      ignore.case = TRUE
    )
  ]

  if (length(encontrados) == 0L) {
    stop(
      "No se encontró Cruce Examen Saber 11 - Examen Saber Pro en data/raw/cruces."
    )
  }

  if (length(encontrados) > 1L) {
    stop(
      "Se encontró más de un archivo de cruces con ese nombre:\n- ",
      paste(basename(encontrados), collapse = "\n- ")
    )
  }

  encontrados[1]
}

listar_microdatos <- function(carpeta, tipo) {
  if (!dir.exists(carpeta)) {
    stop("No existe la carpeta de ", tipo, ": ", carpeta)
  }

  archivos <- list.files(
    carpeta,
    full.names = TRUE,
    recursive = FALSE,
    ignore.case = TRUE
  )

  if (tipo == "Saber 11") {
    archivos <- archivos[
      grepl("^Examen_Saber_11_[0-9]", basename(archivos), ignore.case = TRUE)
    ]
  } else {
    archivos <- archivos[
      grepl(
        "^Examen_Saber_Pro_Genericas_[0-9]",
        basename(archivos),
        ignore.case = TRUE
      )
    ]
  }

  if (length(archivos) == 0L) {
    stop("No se encontraron archivos de ", tipo, " en: ", carpeta)
  }

  sort(archivos)
}

requerir_columnas <- function(dt, requeridas, nombre_tabla) {
  faltan <- setdiff(requeridas, names(dt))

  if (length(faltan) > 0L) {
    stop(
      "Faltan en ", nombre_tabla, ": ",
      paste(faltan, collapse = ", "),
      "\nRevisa que el archivo haya sido renombrado/homologado correctamente."
    )
  }
}

normalizar_llave <- function(x) {
  x <- trimws(as.character(x))
  x[x == ""] <- NA_character_
  x
}

# =============================================================================
# 5. Funciones de periodo
# =============================================================================
# Ejemplos:
# 20141 -> 2014, aplicación 1
# 20142 -> 2014, aplicación 2
# 2021  -> 2021, aplicación 0
#
# Se usa un índice año*100 + aplicación para garantizar orden temporal.
extraer_anio <- function(x) {
  x <- gsub("[^0-9]", "", as.character(x))
  suppressWarnings(as.integer(substr(x, 1, 4)))
}

extraer_aplicacion <- function(x) {
  x <- gsub("[^0-9]", "", as.character(x))

  ifelse(
    nchar(x) >= 5,
    suppressWarnings(as.integer(substr(x, 5, nchar(x)))),
    0L
  )
}

indice_periodo <- function(x) {
  anio <- extraer_anio(x)
  apl  <- extraer_aplicacion(x)
  anio * 100L + apl
}

# =============================================================================
# 6. Nombres EXACTOS de las columnas del archivo de cruces
# =============================================================================
# Según la estructura actual de:
#   data/raw/cruces/Cruce Examen Saber 11 - Examen Saber Pro
#
# El archivo puente contiene:
#   estu_consecutivo_sb11
#   periodo_sb11
#   estu_consecutivo_sbpro
#   periodo_sbpro
#
# En los microdatos ya homologados, la llave interna sigue llamándose:
#   estu_consecutivo
# y el periodo:
#   periodo

COLUMNA_CRUCE_S11     <- "estu_consecutivo_sb11"
COLUMNA_PERIODO_S11   <- "periodo_sb11"

COLUMNA_CRUCE_PRO     <- "estu_consecutivo_sbpro"
COLUMNA_PERIODO_PRO   <- "periodo_sbpro"


# =============================================================================
# 7. Leer y preparar el archivo de cruces
# =============================================================================

# =============================================================================
ARCHIVO_CRUCE <- buscar_archivo_cruce()

cat("\n============================================\n")
cat("CRUCE LONGITUDINAL COMPLETO SABER 11 -> PRO\n")
cat("============================================\n")
cat("Archivo puente:", basename(ARCHIVO_CRUCE), "\n")

cat("\nLeyendo archivo de cruces...\n")
cruces <- leer_tabla(ARCHIVO_CRUCE)

cat("
Columnas encontradas en el archivo de cruces:
")
print(names(cruces))

COLUMNAS_CRUCE_REQUERIDAS <- c(
  COLUMNA_CRUCE_S11,
  COLUMNA_PERIODO_S11,
  COLUMNA_CRUCE_PRO,
  COLUMNA_PERIODO_PRO
)

faltan_cruce <- setdiff(
  COLUMNAS_CRUCE_REQUERIDAS,
  names(cruces)
)

if (length(faltan_cruce) > 0L) {
  stop(
    "Faltan estas columnas en el archivo de cruces: ",
    paste(faltan_cruce, collapse = ", "),
    "
Columnas disponibles:
- ",
    paste(names(cruces), collapse = "
- ")
  )
}

cat("
Columnas del puente confirmadas:
")
cat("  Saber 11 consecutivo:", COLUMNA_CRUCE_S11, "
")
cat("  Saber 11 periodo    :", COLUMNA_PERIODO_S11, "
")
cat("  Saber Pro consecutivo:", COLUMNA_CRUCE_PRO, "
")
cat("  Saber Pro periodo    :", COLUMNA_PERIODO_PRO, "
")

# Conservar los periodos del archivo puente como variables auxiliares.
# Sirven para auditoría; la consistencia temporal final se verifica
# con los periodos que vienen en los propios microdatos.
cruces[, periodo_cruce_s11 := trimws(as.character(get(COLUMNA_PERIODO_S11)))]
cruces[, periodo_cruce_pro := trimws(as.character(get(COLUMNA_PERIODO_PRO)))]

# Crear nombres internos consistentes para las dos llaves de enlace.
setnames(
  cruces,
  old = c(COLUMNA_CRUCE_S11, COLUMNA_CRUCE_PRO),
  new = c(LLAVE_S11, LLAVE_PRO)
)

cruces[, (LLAVE_S11) := normalizar_llave(get(LLAVE_S11))]
cruces[, (LLAVE_PRO) := normalizar_llave(get(LLAVE_PRO))]

n_cruces_original <- nrow(cruces)

# Solo parejas completas. Para el enlace se necesitan únicamente las dos llaves.
# Los periodos definitivos se toman de los microdatos Saber 11 y Saber Pro.
cruces <- cruces[
  !is.na(get(LLAVE_S11)) &
  !is.na(get(LLAVE_PRO)),
  .SD,
  .SDcols = c(LLAVE_S11, LLAVE_PRO)
]

cruces <- unique(
  cruces,
  by = c(LLAVE_S11, LLAVE_PRO)
)

cat("Filas originales del cruce:", format(n_cruces_original, big.mark = "."), "\n")
cat("Parejas únicas completas:", format(nrow(cruces), big.mark = "."), "\n")

if (nrow(cruces) == 0L) {
  stop("El archivo de cruces no contiene parejas completas de llaves.")
}

# =============================================================================
# 8. Construir un identificador único de estudiante desde el puente
# =============================================================================
# Una persona puede tener varias presentaciones de S11 y/o Pro.
# Por ello, una sola llave de examen NO siempre representa a la persona.
#
# Aquí se identifican los componentes conectados del grafo bipartito:
#   S11_A -- PRO_X
#   S11_A -- PRO_Y
#   S11_B -- PRO_Y
# pertenecen a la MISMA persona.
#
# El algoritmo propaga la menor etiqueta dentro de cada componente.

cat("\nConstruyendo identificador único de estudiante desde el puente...\n")

nodos_s11 <- unique(cruces[, .(llave = get(LLAVE_S11))])
nodos_pro <- unique(cruces[, .(llave = get(LLAVE_PRO))])

nodos_s11[, nodo := paste0("S11|", llave)]
nodos_pro[, nodo := paste0("PRO|", llave)]

nodos <- unique(rbindlist(list(
  nodos_s11[, .(nodo)],
  nodos_pro[, .(nodo)]
)))

setorder(nodos, nodo)
nodos[, etiqueta := .I]

map_s11 <- merge(
  nodos_s11,
  nodos,
  by = "nodo",
  all.x = TRUE,
  sort = FALSE
)[, .(llave, etiqueta_s11 = etiqueta)]

setnames(map_s11, "llave", LLAVE_S11)

map_pro <- merge(
  nodos_pro,
  nodos,
  by = "nodo",
  all.x = TRUE,
  sort = FALSE
)[, .(llave, etiqueta_pro = etiqueta)]

setnames(map_pro, "llave", LLAVE_PRO)

edges <- merge(cruces, map_s11, by = LLAVE_S11, sort = FALSE)
edges <- merge(edges, map_pro, by = LLAVE_PRO, sort = FALSE)

# Etiqueta inicial por nodo.
labels <- copy(nodos[, .(nodo, etiqueta)])
setkey(labels, nodo)

edges[, nodo_s11 := paste0("S11|", get(LLAVE_S11))]
edges[, nodo_pro := paste0("PRO|", get(LLAVE_PRO))]

max_iter <- 50L
iter <- 0L
cambios <- TRUE

while (cambios && iter < max_iter) {
  iter <- iter + 1L

  # Etiquetas actuales de ambos extremos.
  es <- labels[edges, on = .(nodo = nodo_s11), etiqueta]
  ep <- labels[edges, on = .(nodo = nodo_pro), etiqueta]

  minimo_arista <- pmin(es, ep)

  cand_s11 <- data.table(nodo = edges$nodo_s11, etiqueta = minimo_arista)
  cand_pro <- data.table(nodo = edges$nodo_pro, etiqueta = minimo_arista)

  candidatos <- rbindlist(list(cand_s11, cand_pro))[
    , .(etiqueta_nueva = min(etiqueta)),
    by = nodo
  ]

  labels[candidatos, on = "nodo", etiqueta_nueva := i.etiqueta_nueva]

  cambios <- labels[etiqueta_nueva < etiqueta, .N] > 0L

  labels[
    !is.na(etiqueta_nueva) & etiqueta_nueva < etiqueta,
    etiqueta := etiqueta_nueva
  ]

  labels[, etiqueta_nueva := NULL]

  cat("  Iteración", iter, "| cambios:", if (cambios) "sí" else "no", "\n")
}

if (cambios) {
  stop(
    "La identificación de componentes no convergió en ", max_iter,
    " iteraciones. Revisa la estructura del archivo de cruces."
  )
}

# Compactar las etiquetas a IDs 1..N para no guardar números dispersos.
ids_componentes <- unique(labels[, .(etiqueta)])[order(etiqueta)]
ids_componentes[, id_estudiante_cruce := .I]

labels <- merge(labels, ids_componentes, by = "etiqueta", sort = FALSE)

mapa_s11_persona <- merge(
  nodos_s11[, .(llave, nodo)],
  labels[, .(nodo, id_estudiante_cruce)],
  by = "nodo",
  sort = FALSE
)[, .(
  llave,
  id_estudiante_cruce
)]

setnames(mapa_s11_persona, "llave", LLAVE_S11)

mapa_pro_persona <- merge(
  nodos_pro[, .(llave, nodo)],
  labels[, .(nodo, id_estudiante_cruce)],
  by = "nodo",
  sort = FALSE
)[, .(
  llave,
  id_estudiante_cruce
)]

setnames(mapa_pro_persona, "llave", LLAVE_PRO)

n_personas_puente <- uniqueN(labels$id_estudiante_cruce)

cat("Estudiantes únicos identificados en el puente:",
    format(n_personas_puente, big.mark = "."), "\n")

# Liberar objetos auxiliares grandes que ya no se necesitan.
rm(nodos_s11, nodos_pro, nodos, map_s11, map_pro, edges, labels, ids_componentes)
gc(verbose = FALSE)

# =============================================================================
# 8. Listar TODOS los microdatos
# =============================================================================
archivos_s11 <- listar_microdatos(CARPETA_S11, "Saber 11")
archivos_pro <- listar_microdatos(CARPETA_PRO, "Saber Pro")

cat("\nArchivos Saber 11 encontrados:", length(archivos_s11), "\n")
cat("Archivos Saber Pro encontrados:", length(archivos_pro), "\n")

cat("\nSaber 11:\n- ", paste(basename(archivos_s11), collapse = "\n- "), "\n", sep = "")
cat("\nSaber Pro:\n- ", paste(basename(archivos_pro), collapse = "\n- "), "\n", sep = "")

# Registro de procesamiento por archivo.
log_archivos <- list()

# =============================================================================
# 9. Seleccionar el Saber 11 MÁS RECIENTE de cada estudiante
# =============================================================================
cat("\n============================================\n")
cat("ETAPA 1: SABER 11 MÁS RECIENTE POR ESTUDIANTE\n")
cat("============================================\n")

mejor_s11 <- NULL

for (ruta in archivos_s11) {
  nombre <- basename(ruta)
  cat("\nProcesando:", nombre, "...")

  dt <- leer_tabla(ruta)

  requerir_columnas(dt, c(LLAVE_S11_ORIG, PERIODO_S11_ORIG), nombre)

  # Los archivos homologados usan "estu_consecutivo" y "periodo".
  # Se renombran SOLO dentro de la integración para distinguir S11 de Pro.
  setnames(
    dt,
    old = c(LLAVE_S11_ORIG, PERIODO_S11_ORIG),
    new = c(LLAVE_S11, PERIODO_S11)
  )

  dt[, (LLAVE_S11) := normalizar_llave(get(LLAVE_S11))]

  n_leidas <- nrow(dt)

  # Solo estudiantes que aparecen en el puente.
  dt <- mapa_s11_persona[
    dt,
    on = LLAVE_S11,
    nomatch = 0
  ]

  n_en_puente <- nrow(dt)

  if (n_en_puente == 0L) {
    cat(" 0 coincidencias con el puente")

    log_archivos[[length(log_archivos) + 1L]] <- data.table(
      prueba = "SABER11",
      archivo = nombre,
      filas_leidas = n_leidas,
      filas_en_puente = 0L,
      filas_candidatas_validas = 0L
    )

    rm(dt)
    gc(verbose = FALSE)
    next
  }

  dt[, periodo_s11_num := indice_periodo(get(PERIODO_S11))]

  # Sin periodo no se puede controlar la secuencia temporal.
  dt <- dt[!is.na(periodo_s11_num)]

  # Dentro del mismo archivo, conservar la presentación más reciente por estudiante.
  setorderv(
    dt,
    c(ID_PERSONA, "periodo_s11_num", LLAVE_S11),
    c(1L, -1L, -1L),
    na.last = TRUE
  )

  dt <- unique(dt, by = ID_PERSONA)

  n_candidatas <- nrow(dt)

  # Mantener en memoria únicamente la presentación Saber 11 más reciente hallada hasta ahora.
  if (is.null(mejor_s11)) {
    mejor_s11 <- dt
  } else {
    mejor_s11 <- rbindlist(
      list(mejor_s11, dt),
      use.names = TRUE,
      fill = TRUE
    )

    setorderv(
      mejor_s11,
      c(ID_PERSONA, "periodo_s11_num", LLAVE_S11),
      c(1L, -1L, -1L),
      na.last = TRUE
    )

    mejor_s11 <- unique(mejor_s11, by = ID_PERSONA)
  }

  cat(
    " ", format(n_leidas, big.mark = "."), " leídas |",
    format(n_en_puente, big.mark = "."), " en puente |",
    format(n_candidatas, big.mark = "."), " candidatas"
  )

  log_archivos[[length(log_archivos) + 1L]] <- data.table(
    prueba = "SABER11",
    archivo = nombre,
    filas_leidas = n_leidas,
    filas_en_puente = n_en_puente,
    filas_candidatas_validas = n_candidatas
  )

  rm(dt)
  gc(verbose = FALSE)
}

if (is.null(mejor_s11) || nrow(mejor_s11) == 0L) {
  stop("No se encontró ningún Saber 11 utilizable mediante el archivo de cruces.")
}

cat("\n\nEstudiantes con Saber 11 seleccionado:",
    format(nrow(mejor_s11), big.mark = "."), "\n")

# Verificación de unicidad S11.
if (anyDuplicated(mejor_s11[[ID_PERSONA]]) > 0L) {
  stop("Error interno: quedaron estudiantes duplicados después de seleccionar Saber 11.")
}

# =============================================================================
# 10. Seleccionar el PRIMER Saber Pro posterior al Saber 11 elegido
# =============================================================================
cat("\n============================================\n")
cat("ETAPA 2: PRIMER SABER PRO POSTERIOR\n")
cat("============================================\n")

# Tabla mínima para validar el periodo Pro sin duplicar las columnas S11.
periodos_s11 <- mejor_s11[, .(
  id_estudiante_cruce,
  periodo_s11_num
)]
setkey(periodos_s11, id_estudiante_cruce)

mejor_pro <- NULL
n_pro_descartados_temporal <- 0L
n_pro_sin_periodo <- 0L

for (ruta in archivos_pro) {
  nombre <- basename(ruta)
  cat("\nProcesando:", nombre, "...")

  dt <- leer_tabla(ruta)

  requerir_columnas(dt, c(LLAVE_PRO_ORIG, PERIODO_PRO_ORIG), nombre)

  # Los archivos homologados usan "estu_consecutivo" y "periodo".
  # Se renombran SOLO dentro de la integración para distinguir S11 de Pro.
  setnames(
    dt,
    old = c(LLAVE_PRO_ORIG, PERIODO_PRO_ORIG),
    new = c(LLAVE_PRO, PERIODO_PRO)
  )

  dt[, (LLAVE_PRO) := normalizar_llave(get(LLAVE_PRO))]

  n_leidas <- nrow(dt)

  # Vincular la presentación Pro con la persona identificada por el puente.
  dt <- mapa_pro_persona[
    dt,
    on = LLAVE_PRO,
    nomatch = 0
  ]

  n_en_puente <- nrow(dt)

  if (n_en_puente == 0L) {
    cat(" 0 coincidencias con el puente")

    log_archivos[[length(log_archivos) + 1L]] <- data.table(
      prueba = "SABERPRO",
      archivo = nombre,
      filas_leidas = n_leidas,
      filas_en_puente = 0L,
      filas_candidatas_validas = 0L
    )

    rm(dt)
    gc(verbose = FALSE)
    next
  }

  dt[, periodo_pro_num := indice_periodo(get(PERIODO_PRO))]

  n_sin_periodo_arch <- dt[is.na(periodo_pro_num), .N]
  n_pro_sin_periodo <- n_pro_sin_periodo + n_sin_periodo_arch

  dt <- dt[!is.na(periodo_pro_num)]

  # Solo estudiantes para los cuales efectivamente encontramos Saber 11.
  dt <- periodos_s11[
    dt,
    on = ID_PERSONA,
    nomatch = 0
  ]

  n_antes_temporal <- nrow(dt)

  # REGLA CENTRAL: Pro estrictamente posterior a S11.
  dt <- dt[periodo_pro_num > periodo_s11_num]

  n_desc_arch <- n_antes_temporal - nrow(dt)
  n_pro_descartados_temporal <- n_pro_descartados_temporal + n_desc_arch

  if (nrow(dt) == 0L) {
    cat(
      " ", format(n_leidas, big.mark = "."), " leídas |",
      format(n_en_puente, big.mark = "."), " en puente | 0 válidas temporalmente"
    )

    log_archivos[[length(log_archivos) + 1L]] <- data.table(
      prueba = "SABERPRO",
      archivo = nombre,
      filas_leidas = n_leidas,
      filas_en_puente = n_en_puente,
      filas_candidatas_validas = 0L
    )

    rm(dt)
    gc(verbose = FALSE)
    next
  }

  # Una presentación Pro candidata por estudiante dentro de este archivo.
  setorderv(
    dt,
    c(ID_PERSONA, "periodo_pro_num", LLAVE_PRO),
    c(1L, 1L, 1L),
    na.last = TRUE
  )

  dt <- unique(dt, by = ID_PERSONA)
  n_candidatas <- nrow(dt)

  # Mantener únicamente el primer Pro posterior encontrado hasta el momento.
  if (is.null(mejor_pro)) {
    mejor_pro <- dt
  } else {
    mejor_pro <- rbindlist(
      list(mejor_pro, dt),
      use.names = TRUE,
      fill = TRUE
    )

    setorderv(
      mejor_pro,
      c(ID_PERSONA, "periodo_pro_num", LLAVE_PRO),
      c(1L, 1L, 1L),
      na.last = TRUE
    )

    mejor_pro <- unique(mejor_pro, by = ID_PERSONA)
  }

  cat(
    " ", format(n_leidas, big.mark = "."), " leídas |",
    format(n_en_puente, big.mark = "."), " en puente |",
    format(n_candidatas, big.mark = "."), " Pro posteriores candidatos"
  )

  log_archivos[[length(log_archivos) + 1L]] <- data.table(
    prueba = "SABERPRO",
    archivo = nombre,
    filas_leidas = n_leidas,
    filas_en_puente = n_en_puente,
    filas_candidatas_validas = n_candidatas
  )

  rm(dt)
  gc(verbose = FALSE)
}

if (is.null(mejor_pro) || nrow(mejor_pro) == 0L) {
  stop("No se encontró ningún Saber Pro posterior a los Saber 11 seleccionados.")
}

cat("\n\nEstudiantes con Saber Pro posterior seleccionado:",
    format(nrow(mejor_pro), big.mark = "."), "\n")

if (anyDuplicated(mejor_pro[[ID_PERSONA]]) > 0L) {
  stop("Error interno: quedaron estudiantes duplicados después de seleccionar Saber Pro.")
}

# periodo_s11_num estaba en mejor_pro solo como variable auxiliar del filtro.
if ("periodo_s11_num" %in% names(mejor_pro)) {
  mejor_pro[, periodo_s11_num := NULL]
}

# =============================================================================
# 11. Preparar columnas repetidas y construir la base final
# =============================================================================
# La mayoría de variables ya tienen sufijo _S11 o _Pro.
# Si existe algún nombre común (por ejemplo periodo_origen), se distingue
# automáticamente para evitar que una columna sobrescriba a la otra.
comunes <- intersect(names(mejor_s11), names(mejor_pro))
comunes <- setdiff(comunes, ID_PERSONA)

if (length(comunes) > 0L) {
  nuevos_s11 <- paste0(comunes, "_S11")
  nuevos_pro <- paste0(comunes, "_Pro")

  setnames(mejor_s11, comunes, nuevos_s11)
  setnames(mejor_pro, comunes, nuevos_pro)
}

# Recuperar los nombres de auxiliares si fueron renombrados por coincidencia.
aux_s11 <- if ("periodo_s11_num_S11" %in% names(mejor_s11)) {
  "periodo_s11_num_S11"
} else {
  "periodo_s11_num"
}

aux_pro <- if ("periodo_pro_num_Pro" %in% names(mejor_pro)) {
  "periodo_pro_num_Pro"
} else {
  "periodo_pro_num"
}

setkeyv(mejor_s11, ID_PERSONA)
setkeyv(mejor_pro, ID_PERSONA)

base_final <- merge(
  mejor_s11,
  mejor_pro,
  by = ID_PERSONA,
  all = FALSE,
  sort = FALSE
)

# =============================================================================
# 12. Variables derivadas de rezago
# =============================================================================
# Aseguramos nuevamente los periodos desde las variables finales originales.
# Las llaves de periodo S11 y Pro tienen nombres distintos, por lo que no chocan.
base_final[, periodo_s11_control := indice_periodo(get(PERIODO_S11))]
base_final[, periodo_pro_control := indice_periodo(get(PERIODO_PRO))]

base_final[, rezago_anios :=
  extraer_anio(get(PERIODO_PRO)) - extraer_anio(get(PERIODO_S11) > 1)
]

base_final[, rezago_periodos_indice :=
  periodo_pro_control - periodo_s11_control
]

# Marcación, NO eliminación, de rezagos que merecen revisión.
# El documento del proyecto pide justificarlos; no impone eliminarlos.
base_final[, rezago_implausible :=
  !is.na(rezago_anios) & (rezago_anios < 3 | rezago_anios > 12)
]

# =============================================================================
# 13. CONTROLES FINALES OBLIGATORIOS
# =============================================================================
cat("\n============================================\n")
cat("CONTROLES FINALES\n")
cat("============================================\n")

# 13.1 Consistencia temporal: CERO invertidos o iguales.
n_temporal_invalido <- base_final[
  is.na(periodo_s11_control) |
  is.na(periodo_pro_control) |
  periodo_pro_control <= periodo_s11_control,
  .N
]

cat("Registros con orden temporal inválido:", n_temporal_invalido, "\n")

if (n_temporal_invalido != 0L) {
  stop(
    "CONTROL FALLIDO: la base final contiene ", n_temporal_invalido,
    " registros donde Saber Pro no es estrictamente posterior a Saber 11."
  )
}

# 13.2 Un registro por estudiante: CERO duplicados.
n_duplicados_persona <- sum(duplicated(base_final[[ID_PERSONA]]))

cat("Registros duplicados por estudiante:", n_duplicados_persona, "\n")

if (n_duplicados_persona != 0L) {
  stop(
    "CONTROL FALLIDO: la base final contiene ", n_duplicados_persona,
    " estudiantes duplicados."
  )
}

# 13.3 Cada estudiante debe tener ambas llaves.
n_sin_s11 <- base_final[is.na(get(LLAVE_S11)) | get(LLAVE_S11) == "", .N]
n_sin_pro <- base_final[is.na(get(LLAVE_PRO)) | get(LLAVE_PRO) == "", .N]

cat("Registros finales sin llave Saber 11:", n_sin_s11, "\n")
cat("Registros finales sin llave Saber Pro:", n_sin_pro, "\n")

if (n_sin_s11 != 0L || n_sin_pro != 0L) {
  stop("CONTROL FALLIDO: existen registros finales sin una de las dos llaves.")
}

# 13.4 Comprobación de las reglas de selección de presentaciones.
# Cada componente/persona ya quedó reducido a una fila.
cat("Un registro por estudiante: OK\n")
cat("Saber Pro estrictamente posterior a Saber 11: OK\n")

# Quitar variables técnicas de control que no hacen falta en la base entregable.
columnas_tecnicas <- intersect(
  c(
    aux_s11,
    aux_pro,
    "periodo_s11_control",
    "periodo_pro_control"
  ),
  names(base_final)
)

if (length(columnas_tecnicas) > 0L) {
  base_final[, (columnas_tecnicas) := NULL]
}

# Ordenar por estudiante para reproducibilidad.
setorderv(base_final, ID_PERSONA)

# =============================================================================
# 14. Reportes de calidad
# =============================================================================
resumen <- data.table(
  indicador = c(
    "filas_originales_archivo_cruces",
    "parejas_unicas_completas_cruce",
    "estudiantes_unicos_identificados_puente",
    "archivos_saber11_procesados",
    "archivos_saberpro_procesados",
    "estudiantes_con_saber11_seleccionado",
    "estudiantes_con_pro_posterior_seleccionado",
    "pro_descartados_por_orden_temporal",
    "pro_sin_periodo_descartados",
    "registros_finales",
    "variables_finales",
    "registros_temporalmente_invalidos_final",
    "duplicados_estudiante_final",
    "rezagos_marcados_implausibles"
  ),
  valor = c(
    n_cruces_original,
    nrow(cruces),
    n_personas_puente,
    length(archivos_s11),
    length(archivos_pro),
    nrow(mejor_s11),
    nrow(mejor_pro),
    n_pro_descartados_temporal,
    n_pro_sin_periodo,
    nrow(base_final),
    ncol(base_final),
    n_temporal_invalido,
    n_duplicados_persona,
    base_final[rezago_implausible == TRUE, .N]
  )
)

reporte_archivos <- rbindlist(log_archivos, use.names = TRUE, fill = TRUE)

# =============================================================================
# 15. AUDITORÍA COMPLETA DE LA BASE FINAL
# =============================================================================
# Esta sección genera automáticamente los controles mínimos de la Fase 5:
#   - tamaño de la base;
#   - matriz de cobertura S11 x Pro;
#   - tasas de vinculación por cohorte;
#   - lectura de los tres regímenes de la ventana;
#   - distribución del rezago;
#   - unicidad y consistencia temporal;
#   - faltantes distinguiendo "no preguntado" de "no respondido";
#   - verificación de rangos contra config/rangos_validos.csv.
#
# NOTA:
# Para la tasa sobre la cohorte fuente, el denominador disponible en el flujo
# son los REGISTROS S11 leídos por año. También se reporta una segunda tasa
# condicionada a los registros S11 que aparecen en el archivo puente.
# =============================================================================

cat("\n============================================\n")
cat("AUDITORÍA FINAL DE LA BASE\n")
cat("============================================\n")

# -----------------------------------------------------------------------------
# 15.1 Año de cada medición
# -----------------------------------------------------------------------------
anio_s11_final <- extraer_anio(base_final[[PERIODO_S11]])
anio_pro_final <- extraer_anio(base_final[[PERIODO_PRO]])

# -----------------------------------------------------------------------------
# 15.2 Número de registros y variables
# -----------------------------------------------------------------------------
resumen_base <- data.table(
  indicador = c(
    "numero_registros",
    "numero_variables",
    "estudiantes_unicos",
    "duplicados_residuales",
    "orden_temporal_invalido_residual",
    "casos_rezago_implausible_marcados",
    "pro_invertidos_o_iguales_detectados_y_excluidos"
  ),
  valor = c(
    nrow(base_final),
    ncol(base_final),
    uniqueN(base_final[[ID_PERSONA]]),
    n_duplicados_persona,
    n_temporal_invalido,
    base_final[rezago_implausible == TRUE, .N],
    n_pro_descartados_temporal
  )
)

# -----------------------------------------------------------------------------
# 15.3 Matriz de cobertura de cohortes
# -----------------------------------------------------------------------------
matriz_cobertura_long <- data.table(
  anio_s11 = anio_s11_final,
  anio_pro = anio_pro_final
)[
  !is.na(anio_s11) & !is.na(anio_pro),
  .(estudiantes_emparejados = .N),
  by = .(anio_s11, anio_pro)
][
  order(anio_s11, anio_pro)
]

if (nrow(matriz_cobertura_long) > 0L) {
  matriz_cobertura_wide <- dcast(
    matriz_cobertura_long,
    anio_s11 ~ anio_pro,
    value.var = "estudiantes_emparejados",
    fill = 0
  )
} else {
  matriz_cobertura_wide <- data.table(
    anio_s11 = integer()
  )
}

# -----------------------------------------------------------------------------
# 15.4 Tasa de vinculación por cohorte Saber 11
# -----------------------------------------------------------------------------
# Extraer año del nombre del archivo para obtener el universo leído.
extraer_anio_nombre <- function(x) {
  m <- regmatches(
    x,
    regexpr("(19|20)[0-9]{2}", x)
  )
  suppressWarnings(as.integer(m))
}

reporte_archivos_audit <- copy(reporte_archivos)
reporte_archivos_audit[, anio_archivo := extraer_anio_nombre(archivo)]

universo_s11 <- reporte_archivos_audit[
  prueba == "SABER11" & !is.na(anio_archivo),
  .(
    registros_s11_fuente = sum(filas_leidas, na.rm = TRUE),
    registros_s11_en_puente = sum(filas_en_puente, na.rm = TRUE)
  ),
  by = .(anio_s11 = anio_archivo)
]

emparejados_s11 <- data.table(
  anio_s11 = anio_s11_final
)[
  !is.na(anio_s11),
  .(estudiantes_emparejados_final = .N),
  by = anio_s11
]

tasas_cohorte <- merge(
  universo_s11,
  emparejados_s11,
  by = "anio_s11",
  all = TRUE,
  sort = TRUE
)

for (v in c(
  "registros_s11_fuente",
  "registros_s11_en_puente",
  "estudiantes_emparejados_final"
)) {
  tasas_cohorte[is.na(get(v)), (v) := 0]
}

tasas_cohorte[, tasa_vinculacion_sobre_fuente_pct :=
  fifelse(
    registros_s11_fuente > 0,
    round(100 * estudiantes_emparejados_final / registros_s11_fuente, 3),
    NA_real_
  )
]

tasas_cohorte[, tasa_vinculacion_condicional_puente_pct :=
  fifelse(
    registros_s11_en_puente > 0,
    round(100 * estudiantes_emparejados_final / registros_s11_en_puente, 3),
    NA_real_
  )
]

# Según el lineamiento del profesor, aproximadamente 2021 en adelante
# corresponde a censura por la derecha. Las cohortes anteriores se leen
# dentro de la zona con mayor posibilidad de observación.
tasas_cohorte[, regimen_ventana :=
  fifelse(
    anio_s11 >= 2021,
    "censura_por_la_derecha",
    "zona_de_observacion_plena"
  )
]

tasas_cohorte[, lectura_regimen :=
  fifelse(
    regimen_ventana == "censura_por_la_derecha",
    paste0(
      "Cohorte reciente: una tasa baja puede ser estructural porque ",
      "parte de estos estudiantes todavía no ha llegado a Saber Pro ",
      "dentro de la ventana disponible."
    ),
    paste0(
      "Cohorte dentro de la zona con mayor observación potencial: ",
      "la tasa es más informativa sobre la capacidad real de vinculación."
    )
  )
]

# -----------------------------------------------------------------------------
# 15.5 Lectura explícita de los TRES regímenes
# -----------------------------------------------------------------------------
universo_pro <- reporte_archivos_audit[
  prueba == "SABERPRO" & !is.na(anio_archivo),
  .(
    registros_pro_fuente = sum(filas_leidas, na.rm = TRUE)
  ),
  by = .(anio_pro = anio_archivo)
]

pro_final_anio <- data.table(
  anio_pro = anio_pro_final
)[
  !is.na(anio_pro),
  .(emparejados_final = .N),
  by = anio_pro
]

# Truncamiento por izquierda: Pro 2014-2016.
n_pro_fuente_izq <- universo_pro[
  anio_pro %in% 2014:2016,
  sum(registros_pro_fuente, na.rm = TRUE)
]

n_pro_match_izq <- pro_final_anio[
  anio_pro %in% 2014:2016,
  sum(emparejados_final, na.rm = TRUE)
]

# Zona de observación plena: cohortes S11 anteriores a 2021.
n_s11_fuente_plena <- universo_s11[
  anio_s11 < 2021,
  sum(registros_s11_fuente, na.rm = TRUE)
]

n_s11_match_plena <- emparejados_s11[
  anio_s11 < 2021,
  sum(estudiantes_emparejados_final, na.rm = TRUE)
]

# Censura por derecha: S11 2021+.
n_s11_fuente_der <- universo_s11[
  anio_s11 >= 2021,
  sum(registros_s11_fuente, na.rm = TRUE)
]

n_s11_match_der <- emparejados_s11[
  anio_s11 >= 2021,
  sum(estudiantes_emparejados_final, na.rm = TRUE)
]

lectura_regimenes <- data.table(
  regimen = c(
    "truncamiento_por_la_izquierda",
    "zona_de_observacion_plena",
    "censura_por_la_derecha"
  ),
  referencia = c(
    "Saber Pro 2014-2016",
    "Cohortes Saber 11 anteriores a 2021",
    "Cohortes Saber 11 2021 en adelante"
  ),
  denominador_observado = c(
    n_pro_fuente_izq,
    n_s11_fuente_plena,
    n_s11_fuente_der
  ),
  emparejados_finales = c(
    n_pro_match_izq,
    n_s11_match_plena,
    n_s11_match_der
  ),
  tasa_aparente_pct = c(
    if (n_pro_fuente_izq > 0) round(100 * n_pro_match_izq / n_pro_fuente_izq, 3) else NA_real_,
    if (n_s11_fuente_plena > 0) round(100 * n_s11_match_plena / n_s11_fuente_plena, 3) else NA_real_,
    if (n_s11_fuente_der > 0) round(100 * n_s11_match_der / n_s11_fuente_der, 3) else NA_real_
  ),
  interpretacion = c(
    paste0(
      "Los examinados de Saber Pro de 2014-2016 pudieron haber presentado ",
      "Saber 11 antes de 2014. Que muchos no puedan emparejarse es esperado ",
      "y no implica necesariamente una falla del cruce."
    ),
    paste0(
      "Es la zona donde ambas mediciones tienen mayor probabilidad de caer ",
      "dentro de la ventana disponible. Aquí la tasa de vinculación es la ",
      "más útil para evaluar el desempeño del procedimiento."
    ),
    paste0(
      "Las cohortes Saber 11 recientes todavía pueden no haber alcanzado ",
      "Saber Pro. Una menor tasa de vinculación es parcialmente estructural."
    )
  )
)

# -----------------------------------------------------------------------------
# 15.6 Distribución del rezago
# -----------------------------------------------------------------------------
distribucion_rezago <- base_final[
  !is.na(rezago_anios),
  .(
    estudiantes = .N,
    implausibles_marcados = sum(rezago_implausible, na.rm = TRUE)
  ),
  by = rezago_anios
][
  order(rezago_anios)
]

rezagos_validos <- base_final$rezago_anios[
  !is.na(base_final$rezago_anios)
]

if (length(rezagos_validos) > 0L) {
  resumen_rezago <- data.table(
    indicador = c(
      "n_con_rezago",
      "minimo_anios",
      "p25_anios",
      "mediana_anios",
      "promedio_anios",
      "p75_anios",
      "maximo_anios",
      "implausibles_marcados",
      "orden_invertido_o_igual_detectado_y_excluido"
    ),
    valor = c(
      length(rezagos_validos),
      min(rezagos_validos, na.rm = TRUE),
      as.numeric(quantile(rezagos_validos, 0.25, na.rm = TRUE)),
      median(rezagos_validos, na.rm = TRUE),
      mean(rezagos_validos, na.rm = TRUE),
      as.numeric(quantile(rezagos_validos, 0.75, na.rm = TRUE)),
      max(rezagos_validos, na.rm = TRUE),
      base_final[rezago_implausible == TRUE, .N],
      n_pro_descartados_temporal
    )
  )
} else {
  resumen_rezago <- data.table(
    indicador = "n_con_rezago",
    valor = 0
  )
}

# -----------------------------------------------------------------------------
# 15.7 Faltantes: "no preguntado" vs "no respondido"
# -----------------------------------------------------------------------------
leer_config_auto <- function(ruta) {
  if (!file.exists(ruta)) {
    return(NULL)
  }

  cfg <- fread(
    ruta,
    sep = "auto",
    encoding = "UTF-8",
    colClasses = "character",
    strip.white = TRUE,
    showProgress = FALSE
  )

  setnames(cfg, trimws(names(cfg)))
  setnames(cfg, sub("^\ufeff", "", names(cfg)))
  cfg
}

hom_audit <- leer_config_auto(RUTA_HOMOLOG)

es_faltante <- function(x) {
  y <- as.character(x)
  is.na(y) | trimws(y) == ""
}

if (
  !is.null(hom_audit) &&
  all(c("prueba", "periodo", "nombre_unificado") %in% names(hom_audit))
) {
  hom_audit[, prueba := toupper(trimws(prueba))]
  hom_audit[, periodo := trimws(periodo)]
  hom_audit[, nombre_unificado := trimws(nombre_unificado)]

  variables_tecnicas_audit <- c(
    ID_PERSONA,
    LLAVE_S11,
    PERIODO_S11,
    LLAVE_PRO,
    PERIODO_PRO,
    "rezago_anios",
    "rezago_periodos_indice",
    "rezago_implausible"
  )

  vars_auditar <- setdiff(names(base_final), variables_tecnicas_audit)

  faltantes_lista <- vector("list", length(vars_auditar))

  for (i in seq_along(vars_auditar)) {
    v <- vars_auditar[i]

    esta_s11 <- v %in% hom_audit[
      prueba == "SABER11",
      unique(nombre_unificado)
    ]

    esta_pro <- v %in% hom_audit[
      prueba == "SABERPRO",
      unique(nombre_unificado)
    ]

    if (esta_s11 && !esta_pro) {
      prueba_v <- "SABER11"
      periodos_v <- as.character(base_final[[PERIODO_S11]])
    } else if (esta_pro && !esta_s11) {
      prueba_v <- "SABERPRO"
      periodos_v <- as.character(base_final[[PERIODO_PRO]])
    } else {
      prueba_v <- "NO_CLASIFICADA"
      periodos_v <- rep(NA_character_, nrow(base_final))
    }

    falt <- es_faltante(base_final[[v]])

    if (prueba_v %in% c("SABER11", "SABERPRO")) {
      reglas_periodo <- unique(
        hom_audit[
          prueba == prueba_v &
          nombre_unificado == v &
          !is.na(periodo) &
          periodo != "",
          periodo
        ]
      )

      anios_v <- substr(periodos_v, 1, 4)

      disponible <- (
        periodos_v %in% reglas_periodo |
        anios_v %in% reglas_periodo
      )

      n_no_preguntado <- sum(falt & !disponible, na.rm = TRUE)
      n_no_respondido  <- sum(falt & disponible, na.rm = TRUE)
      n_sin_clasificar <- 0L
    } else {
      disponible <- rep(NA, length(falt))
      n_no_preguntado <- 0L
      n_no_respondido  <- 0L
      n_sin_clasificar <- sum(falt, na.rm = TRUE)
    }

    faltantes_lista[[i]] <- data.table(
      variable = v,
      prueba = prueba_v,
      n_total = nrow(base_final),
      n_faltantes_total = sum(falt, na.rm = TRUE),
      pct_faltantes_total = round(100 * mean(falt), 3),
      n_no_preguntado_en_periodo = n_no_preguntado,
      pct_no_preguntado_en_periodo = round(100 * n_no_preguntado / max(nrow(base_final), 1), 3),
      n_no_respondido = n_no_respondido,
      pct_no_respondido = round(100 * n_no_respondido / max(nrow(base_final), 1), 3),
      n_faltante_sin_clasificar = n_sin_clasificar
    )
  }

  faltantes_variable <- rbindlist(
    faltantes_lista,
    use.names = TRUE,
    fill = TRUE
  )[
    order(-pct_faltantes_total, variable)
  ]
} else {
  faltantes_variable <- data.table(
    variable = NA_character_,
    prueba = NA_character_,
    n_total = nrow(base_final),
    n_faltantes_total = NA_integer_,
    pct_faltantes_total = NA_real_,
    n_no_preguntado_en_periodo = NA_integer_,
    pct_no_preguntado_en_periodo = NA_real_,
    n_no_respondido = NA_integer_,
    pct_no_respondido = NA_real_,
    n_faltante_sin_clasificar = NA_integer_,
    observacion = paste0(
      "No se pudo clasificar faltantes porque config/homologacion_variables.csv ",
      "no existe o no tiene las columnas prueba, periodo y nombre_unificado."
    )
  )
}

# -----------------------------------------------------------------------------
# 15.8 Auditoría de rangos por variable y periodo
# -----------------------------------------------------------------------------
rangos_audit <- leer_config_auto(RUTA_RANGOS)

detectar_columna <- function(nombres, candidatos) {
  idx <- match(tolower(candidatos), tolower(nombres))
  idx <- idx[!is.na(idx)]
  if (length(idx) == 0L) return(NA_character_)
  nombres[idx[1]]
}

if (!is.null(rangos_audit)) {

  col_var <- detectar_columna(
    names(rangos_audit),
    c("variable_final", "nombre_final", "variable")
  )

  col_min <- detectar_columna(
    names(rangos_audit),
    c("minimo", "min", "mínimo")
  )

  col_max <- detectar_columna(
    names(rangos_audit),
    c("maximo", "max", "máximo")
  )

  col_per <- detectar_columna(
    names(rangos_audit),
    c("periodo", "anio", "año")
  )

  col_prueba <- detectar_columna(
    names(rangos_audit),
    c("prueba", "test")
  )

  if (!is.na(col_var) && !is.na(col_min) && !is.na(col_max)) {

    rangos_norm <- data.table(
      variable = trimws(rangos_audit[[col_var]]),
      minimo = suppressWarnings(as.numeric(gsub(",", ".", rangos_audit[[col_min]], fixed = TRUE))),
      maximo = suppressWarnings(as.numeric(gsub(",", ".", rangos_audit[[col_max]], fixed = TRUE)))
    )

    rangos_norm[, periodo_regla :=
      if (!is.na(col_per)) trimws(rangos_audit[[col_per]]) else NA_character_
    ]

    rangos_norm[, prueba_regla :=
      if (!is.na(col_prueba)) toupper(trimws(rangos_audit[[col_prueba]])) else NA_character_
    ]

    rangos_norm <- rangos_norm[
      !is.na(variable) & variable != "" &
      !is.na(minimo) & !is.na(maximo)
    ]

    auditoria_rangos_lista <- list()

    variables_rango <- intersect(
      names(base_final),
      unique(rangos_norm$variable)
    )

    for (v in variables_rango) {

      prueba_v <- if (grepl("_s11$", v, ignore.case = TRUE)) {
        "SABER11"
      } else if (grepl("_pro$", v, ignore.case = TRUE)) {
        "SABERPRO"
      } else {
        NA_character_
      }

      periodos_v <- if (identical(prueba_v, "SABER11")) {
        as.character(base_final[[PERIODO_S11]])
      } else if (identical(prueba_v, "SABERPRO")) {
        as.character(base_final[[PERIODO_PRO]])
      } else {
        rep(NA_character_, nrow(base_final))
      }

      x <- suppressWarnings(
        as.numeric(
          gsub(",", ".", trimws(as.character(base_final[[v]])), fixed = TRUE)
        )
      )

      periodos_presentes <- unique(periodos_v[!is.na(periodos_v)])

      # Si no se puede asociar a una prueba/periodo, se audita globalmente.
      if (length(periodos_presentes) == 0L) {
        periodos_presentes <- NA_character_
      }

      for (p in periodos_presentes) {

        idx_p <- if (is.na(p)) {
          rep(TRUE, length(x))
        } else {
          periodos_v == p
        }

        reglas_v <- rangos_norm[variable == v]

        if (!is.na(prueba_v) && any(!is.na(reglas_v$prueba_regla))) {
          reglas_prueba <- reglas_v[
            is.na(prueba_regla) |
            prueba_regla == "" |
            prueba_regla == prueba_v
          ]
          if (nrow(reglas_prueba) > 0L) reglas_v <- reglas_prueba
        }

        regla_elegida <- NULL

        if (!is.na(p)) {
          anio_p <- substr(p, 1, 4)

          exacta <- reglas_v[periodo_regla == p]
          anual  <- reglas_v[periodo_regla == anio_p]
          global <- reglas_v[is.na(periodo_regla) | periodo_regla == ""]

          if (nrow(exacta) > 0L) {
            regla_elegida <- exacta[1]
          } else if (nrow(anual) > 0L) {
            regla_elegida <- anual[1]
          } else if (nrow(global) > 0L) {
            regla_elegida <- global[1]
          } else if (nrow(reglas_v) == 1L) {
            regla_elegida <- reglas_v[1]
          }
        } else if (nrow(reglas_v) > 0L) {
          regla_elegida <- reglas_v[1]
        }

        if (is.null(regla_elegida) || nrow(regla_elegida) == 0L) {
          auditoria_rangos_lista[[length(auditoria_rangos_lista) + 1L]] <- data.table(
            variable = v,
            prueba = prueba_v,
            periodo = p,
            minimo_teorico = NA_real_,
            maximo_teorico = NA_real_,
            minimo_observado = if (all(is.na(x[idx_p]))) NA_real_ else min(x[idx_p], na.rm = TRUE),
            maximo_observado = if (all(is.na(x[idx_p]))) NA_real_ else max(x[idx_p], na.rm = TRUE),
            n_observados = sum(!is.na(x[idx_p])),
            n_fuera_rango = NA_integer_,
            estado = "SIN_REGLA_PARA_PERIODO"
          )
        } else {
          min_v <- regla_elegida$minimo[1]
          max_v <- regla_elegida$maximo[1]
          xp <- x[idx_p]
          fuera <- !is.na(xp) & (xp < min_v | xp > max_v)

          auditoria_rangos_lista[[length(auditoria_rangos_lista) + 1L]] <- data.table(
            variable = v,
            prueba = prueba_v,
            periodo = p,
            minimo_teorico = min_v,
            maximo_teorico = max_v,
            minimo_observado = if (all(is.na(xp))) NA_real_ else min(xp, na.rm = TRUE),
            maximo_observado = if (all(is.na(xp))) NA_real_ else max(xp, na.rm = TRUE),
            n_observados = sum(!is.na(xp)),
            n_fuera_rango = sum(fuera),
            estado = if (sum(fuera) == 0L) "OK" else "FUERA_DE_RANGO"
          )
        }
      }
    }

    if (length(auditoria_rangos_lista) > 0L) {
      auditoria_rangos <- rbindlist(
        auditoria_rangos_lista,
        use.names = TRUE,
        fill = TRUE
      )[
        order(prueba, variable, periodo)
      ]
    } else {
      auditoria_rangos <- data.table(
        variable = NA_character_,
        prueba = NA_character_,
        periodo = NA_character_,
        minimo_teorico = NA_real_,
        maximo_teorico = NA_real_,
        minimo_observado = NA_real_,
        maximo_observado = NA_real_,
        n_observados = 0L,
        n_fuera_rango = NA_integer_,
        estado = "NINGUNA_VARIABLE_FINAL_COINCIDE_CON_RANGOS"
      )
    }

  } else {
    auditoria_rangos <- data.table(
      variable = NA_character_,
      prueba = NA_character_,
      periodo = NA_character_,
      minimo_teorico = NA_real_,
      maximo_teorico = NA_real_,
      minimo_observado = NA_real_,
      maximo_observado = NA_real_,
      n_observados = 0L,
      n_fuera_rango = NA_integer_,
      estado = "CONFIG_RANGOS_SIN_COLUMNAS_VARIABLE_MINIMO_MAXIMO"
    )
  }

} else {
  auditoria_rangos <- data.table(
    variable = NA_character_,
    prueba = NA_character_,
    periodo = NA_character_,
    minimo_teorico = NA_real_,
    maximo_teorico = NA_real_,
    minimo_observado = NA_real_,
    maximo_observado = NA_real_,
    n_observados = 0L,
    n_fuera_rango = NA_integer_,
    estado = "NO_EXISTE_CONFIG_RANGOS_VALIDOS"
  )
}

# -----------------------------------------------------------------------------
# 15.9 Control compacto de unicidad y temporalidad
# -----------------------------------------------------------------------------
control_unicidad_temporal <- data.table(
  control = c(
    "un_registro_por_estudiante",
    "duplicados_residuales",
    "saber_pro_estrictamente_posterior",
    "orden_temporal_invalido_residual",
    "orden_invertido_o_igual_detectado_y_excluido"
  ),
  valor = c(
    ifelse(n_duplicados_persona == 0L, "OK", "FALLA"),
    as.character(n_duplicados_persona),
    ifelse(n_temporal_invalido == 0L, "OK", "FALLA"),
    as.character(n_temporal_invalido),
    as.character(n_pro_descartados_temporal)
  )
)

# -----------------------------------------------------------------------------
# 15.10 Guardar todos los productos de auditoría
# -----------------------------------------------------------------------------
fwrite(resumen_base, RUTA_RESUMEN_BASE, sep = ";", dec = ",", bom = TRUE, na = "", quote = TRUE)
fwrite(matriz_cobertura_long, RUTA_MATRIZ_LONG, sep = ";", dec = ",", bom = TRUE, na = "", quote = TRUE)
fwrite(matriz_cobertura_wide, RUTA_MATRIZ_WIDE, sep = ";", dec = ",", bom = TRUE, na = "", quote = TRUE)
fwrite(tasas_cohorte, RUTA_TASAS_COHORTE, sep = ";", dec = ",", bom = TRUE, na = "", quote = TRUE)
fwrite(lectura_regimenes, RUTA_REGIMENES, sep = ";", dec = ",", bom = TRUE, na = "", quote = TRUE)
fwrite(distribucion_rezago, RUTA_REZAGO, sep = ";", dec = ",", bom = TRUE, na = "", quote = TRUE)
fwrite(resumen_rezago, RUTA_REZAGO_RESUMEN, sep = ";", dec = ",", bom = TRUE, na = "", quote = TRUE)
fwrite(faltantes_variable, RUTA_FALTANTES, sep = ";", dec = ",", bom = TRUE, na = "", quote = TRUE)
fwrite(auditoria_rangos, RUTA_RANGOS_AUDITORIA, sep = ";", dec = ",", bom = TRUE, na = "", quote = TRUE)
fwrite(control_unicidad_temporal, RUTA_CONTROL_UNICIDAD, sep = ";", dec = ",", bom = TRUE, na = "", quote = TRUE)

cat("Auditoría completa generada en: docs/auditoria_cruce/\n")
cat("  Registros:", nrow(base_final), "\n")
cat("  Variables:", ncol(base_final), "\n")
cat("  Duplicados residuales:", n_duplicados_persona, "\n")
cat("  Orden temporal inválido residual:", n_temporal_invalido, "\n")

n_fuera_final <- auditoria_rangos[
  !is.na(n_fuera_rango),
  sum(n_fuera_rango, na.rm = TRUE)
]

cat("  Valores fuera de rangos configurados:", n_fuera_final, "\n")


# =============================================================================
# 16. Guardar base final y reportes generales
# =============================================================================
cat("\nGuardando base final...\n")

# sep=';' y dec=',' permite abrirla correctamente en Excel con configuración
# regional colombiana sin transformar 9.100004 en 9100004.
fwrite(
  base_final,
  RUTA_SALIDA,
  sep = ";",
  dec = ",",
  bom = TRUE,
  na = "",
  quote = TRUE
)

fwrite(
  resumen,
  RUTA_REPORTE,
  sep = ";",
  dec = ",",
  bom = TRUE,
  na = "",
  quote = TRUE
)

fwrite(
  reporte_archivos,
  RUTA_REPORTE_ARCHIVOS,
  sep = ";",
  dec = ",",
  bom = TRUE,
  na = "",
  quote = TRUE
)

# =============================================================================
# 17. Resumen en consola
# =============================================================================
cat("\n============================================\n")
cat("CRUCE FINAL COMPLETADO\n")
cat("============================================\n")
cat("Registros finales:", format(nrow(base_final), big.mark = "."), "\n")
cat("Orden temporal inválido: 0\n")
cat("Duplicados por estudiante: 0\n")
cat("\nRegla utilizada:\n")
cat("  Saber 11 = presentación más reciente disponible\n")
cat("  Saber Pro = primera presentación estrictamente posterior\n")
cat("\nSalida:\n")
cat("  output/base_final.csv\n")
cat("\nReportes:\n")
cat("  docs/reporte_cruce_final.csv\n")
cat("  docs/reporte_archivos_cruce_final.csv\n")
cat("  docs/auditoria_cruce/01_resumen_base_final.csv\n")
cat("  docs/auditoria_cruce/02_matriz_cobertura_cohortes_long.csv\n")
cat("  docs/auditoria_cruce/03_matriz_cobertura_cohortes.csv\n")
cat("  docs/auditoria_cruce/04_tasas_vinculacion_cohorte.csv\n")
cat("  docs/auditoria_cruce/05_lectura_tres_regimenes.csv\n")
cat("  docs/auditoria_cruce/06_distribucion_rezago.csv\n")
cat("  docs/auditoria_cruce/07_resumen_rezago.csv\n")
cat("  docs/auditoria_cruce/08_faltantes_por_variable.csv\n")
cat("  docs/auditoria_cruce/09_auditoria_rangos.csv\n")
cat("  docs/auditoria_cruce/10_control_unicidad_temporal.csv\n")
cat("\nNingún archivo fuente fue modificado.\n")
