
source("Codigos/00_setup.R")

if (!requireNamespace("data.table", quietly = TRUE)) {
  stop("Falta instalar el paquete 'data.table'.")
}

library(data.table)



MOSTRAR_EJEMPLOS <- FALSE




cat("Directorio de trabajo:", getwd(), "\n")

if (length(list.files(pattern = "\\.Rproj$")) == 0L) {
  warning(
    "No se encontro un archivo .Rproj en el directorio de trabajo. ",
    "Si las rutas fallan, cierra RStudio y abre el proyecto haciendo ",
    "doble clic sobre el archivo .Rproj del repositorio."
  )
}

if (!dir.exists(CFG$rutas$reportes_diagnostico)) {
  dir.create(CFG$rutas$reportes_diagnostico, recursive = TRUE, showWarnings = FALSE)
}

if (!dir.exists(CFG$rutas$reportes_diagnostico)) {
  stop(
    "No existe ni se pudo crear la carpeta de salida: ",
    CFG$rutas$reportes_diagnostico,
    ". Revisa el bloque `rutas` de config/config.yml."
  )
}

cat("Los productos se guardaran en:",
    normalizePath(CFG$rutas$reportes_diagnostico, mustWork = FALSE), "\n\n")



tomar_config <- function(valor, defecto) {
  if (is.null(valor)) return(defecto)
  valor <- as.character(valor)[1]
  if (is.na(valor) || !nzchar(valor) || grepl("^<", valor)) return(defecto)
  valor
}

COL_S11     <- tomar_config(CFG$llaves$col_cruce_s11,         "estu_consecutivo_sb11")
COL_PER_S11 <- tomar_config(CFG$llaves$col_periodo_s11_cruce, "periodo_sb11")
COL_PRO     <- tomar_config(CFG$llaves$col_cruce_pro,         "estu_consecutivo_sbpro")
COL_PER_PRO <- tomar_config(CFG$llaves$col_periodo_pro_cruce, "periodo_sbpro")

COLUMNAS_ESPERADAS <- c(
  COL_S11,
  COL_PER_S11,
  COL_PRO,
  COL_PER_PRO
)

if (anyDuplicated(COLUMNAS_ESPERADAS) > 0L) {
  stop(
    "El bloque `llaves` de config.yml asigna el mismo nombre a mas de una ",
    "columna. Revisalo antes de continuar."
  )
}

if (is.null(CFG$llaves$col_cruce_s11) ||
    grepl("^<", as.character(CFG$llaves$col_cruce_s11)[1])) {
  log_msg(
    "El bloque `llaves` de config.yml no esta diligenciado; ",
    "se usan los nombres de columna por defecto.",
    nivel = "WARN"
  )
}




salida <- character()

reg <- function(...) {
  linea <- paste0(...)
  salida <<- c(salida, linea)
  cat(linea, "\n")
}


detectar_separador <- function(path) {

  linea <- tryCatch(
    readLines(
      path,
      n = 1L,
      warn = FALSE,
      encoding = CFG$lectura$encoding
    ),
    error = function(e) character(0)
  )

  if (length(linea) == 0L) {
    return(NA_character_)
  }

  candidatos <- unlist(CFG$lectura$separadores_candidatos)

  conteos <- vapply(
    candidatos,
    function(s) {
      pos <- gregexpr(s, linea, fixed = TRUE)[[1]]
      if (identical(pos, -1L)) 0L else length(pos)
    },
    integer(1)
  )

  if (max(conteos) == 0L) {
    return(NA_character_)
  }

  candidatos[which.max(conteos)]
}


normalizar_texto <- function(x) {
  x <- trimws(as.character(x))
  x[x == ""] <- NA_character_
  x
}


normalizar_periodo <- function(x) {

  x <- normalizar_texto(x)

  x <- gsub("[-_]", "", x)


  valido <- grepl("^(19|20)[0-9]{2}[0-9]$", x)

  data.table(
    periodo_original = x,
    periodo_valido = valido & !is.na(x),
    anio = fifelse(
      valido & !is.na(x),
      substr(x, 1L, 4L),
      NA_character_
    ),
    subperiodo = fifelse(
      valido & !is.na(x),
      substr(x, 5L, 5L),
      NA_character_
    ),
    periodo_num = fifelse(
      valido & !is.na(x),
      as.integer(x),
      NA_integer_
    )
  )
}


pct <- function(n, d) {
  if (is.na(d) || d == 0) return(NA_real_)
  round(100 * n / d, 2)
}





archivos <- list.files(
  CFG$rutas$raw_cruces,
  pattern = "\\.(csv|txt|tsv)$",
  ignore.case = TRUE,
  full.names = TRUE,
  recursive = TRUE
)

if (length(archivos) == 0L) {
  stop("No hay archivos csv/txt/tsv en data/raw/cruces/.")
}

if (length(archivos) > 1L) {
  log_msg(
    "Se detectaron ",
    length(archivos),
    " archivos de cruces. Se diagnosticaran por separado.",
    nivel = "WARN"
  )
}

resumen_archivos <- list()
resumen_cardinalidad <- list()
resumen_periodos <- list()




guardar_productos <- function() {

  if (length(salida) > 0L) {
    writeLines(
      salida,
      file.path(CFG$rutas$reportes_diagnostico, "diagnostico_cruces.txt")
    )
  }

  if (length(resumen_archivos) > 0L) {
    fwrite(
      rbindlist(resumen_archivos, fill = TRUE),
      file.path(CFG$rutas$reportes_diagnostico, "diagnostico_cruces_resumen.csv"),
      bom = TRUE
    )
  }

  if (length(resumen_cardinalidad) > 0L) {
    fwrite(
      rbindlist(resumen_cardinalidad, fill = TRUE),
      file.path(CFG$rutas$reportes_diagnostico, "diagnostico_cruces_cardinalidad.csv"),
      bom = TRUE
    )
  }

  if (length(resumen_periodos) > 0L) {
    fwrite(
      rbindlist(resumen_periodos, fill = TRUE),
      file.path(CFG$rutas$reportes_diagnostico, "diagnostico_cruces_periodos.csv"),
      bom = TRUE
    )
  }
}




for (f in archivos) {

  reg("")
  reg("=========================================================")
  reg("ARCHIVO: ", basename(f))
  reg("=========================================================")

  sep <- detectar_separador(f)

  if (is.na(sep)) {
    reg("ERROR: no fue posible detectar el separador.")
    next
  }

  reg("Separador detectado: ", sep)

  dt <- tryCatch(
    fread(
      f,
      sep = sep,
      encoding = CFG$lectura$encoding,
      colClasses = "character",
      showProgress = FALSE,
      fill = TRUE,
      strip.white = TRUE
    ),
    error = function(e) {
      reg("ERROR DE LECTURA: ", e$message)
      NULL
    }
  )

  if (is.null(dt)) {
    next
  }

  setnames(dt, tolower(trimws(names(dt))))

  dt[, (names(dt)) := lapply(.SD, normalizar_texto)]

  reg(
    "Filas: ",
    format(nrow(dt), big.mark = ",", decimal.mark = "."),
    " | Columnas: ",
    ncol(dt)
  )




  faltan_cols <- setdiff(COLUMNAS_ESPERADAS, names(dt))

  if (length(faltan_cols) > 0L) {
    reg(
      "ERROR: faltan columnas esperadas: ",
      paste(faltan_cols, collapse = ", ")
    )
    reg(
      "No se puede continuar el diagnostico estructural de este archivo."
    )
    next
  }

  cols_extra <- setdiff(names(dt), COLUMNAS_ESPERADAS)

  if (length(cols_extra) > 0L) {
    reg(
      "Columnas adicionales encontradas: ",
      paste(cols_extra, collapse = ", ")
    )
  } else {
    reg("El archivo contiene las 4 columnas esperadas y ninguna adicional.")
  }




  resumen_columnas <- data.table(
    variable = names(dt),
    n_no_na = vapply(
      dt,
      function(x) sum(!is.na(x)),
      integer(1)
    ),
    pct_na = round(
      100 * vapply(
        dt,
        function(x) mean(is.na(x)),
        numeric(1)
      ),
      2
    ),
    n_distinto = vapply(
      dt,
      function(x) uniqueN(x, na.rm = TRUE),
      integer(1)
    )
  )

  resumen_columnas[
    ,
    unicidad_sobre_no_na := round(
      n_distinto / pmax(n_no_na, 1L),
      4
    )
  ]

  resumen_columnas[
    ,
    n_caracteres := vapply(
      variable,
      function(v) {
        valores <- dt[[v]][!is.na(dt[[v]])]
        if (length(valores) == 0L) return(NA_character_)
        paste(range(nchar(valores)), collapse = "-")
      },
      character(1)
    )
  ]


  describir_patron <- function(valores) {

    if (length(valores) == 0L) return(NA_character_)

    solo_digitos <- all(grepl("^[0-9]+$", valores))
    alfanumerico <- all(grepl("^[A-Za-z0-9]+$", valores))
    longitudes   <- range(nchar(valores))

    tipo <- if (solo_digitos) {
      "solo digitos"
    } else if (alfanumerico) {
      "alfanumerico"
    } else {
      "con otros caracteres"
    }

    largo <- if (longitudes[1] == longitudes[2]) {
      paste0(longitudes[1], " caracteres fijos")
    } else {
      paste0(longitudes[1], "-", longitudes[2], " caracteres")
    }

    paste0(largo, ", ", tipo)
  }

  resumen_columnas[
    ,
    patron := vapply(
      variable,
      function(v) describir_patron(dt[[v]][!is.na(dt[[v]])]),
      character(1)
    )
  ]

  if (isTRUE(MOSTRAR_EJEMPLOS)) {
    resumen_columnas[
      ,
      ejemplo := vapply(
        variable,
        function(v) {
          valores <- unique(dt[[v]][!is.na(dt[[v]])])
          paste(head(valores, 2L), collapse = " | ")
        },
        character(1)
      )
    ]
  }

  reg("")
  reg("--- PERFIL DE COLUMNAS ---")
  salida <- c(
    salida,
    capture.output(print(resumen_columnas))
  )
  print(resumen_columnas)




  n_total <- nrow(dt)

  n_falta_s11 <- sum(is.na(dt[[COL_S11]]))
  n_falta_pro <- sum(is.na(dt[[COL_PRO]]))
  n_falta_per_s11 <- sum(is.na(dt[[COL_PER_S11]]))
  n_falta_per_pro <- sum(is.na(dt[[COL_PER_PRO]]))

  reg("")
  reg("--- FALTANTES ESTRUCTURALES ---")
  reg(
    COL_S11, ": ",
    n_falta_s11, " (", pct(n_falta_s11, n_total), "%)"
  )
  reg(
    COL_PRO, ": ",
    n_falta_pro, " (", pct(n_falta_pro, n_total), "%)"
  )
  reg(
    COL_PER_S11, ": ",
    n_falta_per_s11, " (", pct(n_falta_per_s11, n_total), "%)"
  )
  reg(
    COL_PER_PRO, ": ",
    n_falta_per_pro, " (", pct(n_falta_per_pro, n_total), "%)"
  )




  dup_filas <- duplicated(dt, by = COLUMNAS_ESPERADAS)
  n_dup_exactos <- sum(dup_filas)

  reg("")
  reg("--- DUPLICADOS EXACTOS DE LAS 4 COLUMNAS ---")
  reg(
    "Filas duplicadas adicionales: ",
    n_dup_exactos,
    " (",
    pct(n_dup_exactos, n_total),
    "%)"
  )

  puentes <- unique(
    dt[
      !is.na(get(COL_S11)) &
      !is.na(get(COL_PRO)),
      .(
        id_s11 = get(COL_S11),
        id_pro = get(COL_PRO)
      )
    ]
  )

  reg(
    "Pares S11-Pro unicos con ambos IDs presentes: ",
    format(nrow(puentes), big.mark = ",", decimal.mark = ".")
  )




  grado_s11 <- puentes[
    ,
    .(n_pro_distintos = uniqueN(id_pro)),
    by = id_s11
  ]

  grado_pro <- puentes[
    ,
    .(n_s11_distintos = uniqueN(id_s11)),
    by = id_pro
  ]

  pares_clasificados <- merge(
    puentes,
    grado_s11,
    by = "id_s11",
    all.x = TRUE
  )

  pares_clasificados <- merge(
    pares_clasificados,
    grado_pro,
    by = "id_pro",
    all.x = TRUE
  )

  pares_clasificados[
    ,
    tipo_cardinalidad := fcase(
      n_pro_distintos == 1L & n_s11_distintos == 1L, "1:1",
      n_pro_distintos >  1L & n_s11_distintos == 1L, "1:N",
      n_pro_distintos == 1L & n_s11_distintos >  1L, "N:1",
      n_pro_distintos >  1L & n_s11_distintos >  1L, "N:M",
      default = "INDETERMINADA"
    )
  ]

  card <- pares_clasificados[
    ,
    .(n_pares = .N),
    by = tipo_cardinalidad
  ][
    order(tipo_cardinalidad)
  ]

  card[
    ,
    pct_pares := round(
      100 * n_pares / sum(n_pares),
      2
    )
  ]

  reg("")
  reg("--- CARDINALIDAD ENTRE CONSECUTIVOS ---")
  salida <- c(
    salida,
    capture.output(print(card))
  )
  print(card)

  ids_s11_multi <- sum(grado_s11$n_pro_distintos > 1L)
  ids_pro_multi <- sum(grado_pro$n_s11_distintos > 1L)

  reg(
    "Consecutivos S11 asociados a mas de un consecutivo Pro: ",
    ids_s11_multi,
    " de ",
    nrow(grado_s11),
    " (",
    pct(ids_s11_multi, nrow(grado_s11)),
    "%)"
  )

  reg(
    "Consecutivos Pro asociados a mas de un consecutivo S11: ",
    ids_pro_multi,
    " de ",
    nrow(grado_pro),
    " (",
    pct(ids_pro_multi, nrow(grado_pro)),
    "%)"
  )

  card[, archivo := basename(f)]
  resumen_cardinalidad[[f]] <- card



  per_s11_id <- unique(
    dt[
      !is.na(get(COL_S11)) &
      !is.na(get(COL_PER_S11)),
      .(
        id = get(COL_S11),
        periodo = get(COL_PER_S11)
      )
    ]
  )

  per_pro_id <- unique(
    dt[
      !is.na(get(COL_PRO)) &
      !is.na(get(COL_PER_PRO)),
      .(
        id = get(COL_PRO),
        periodo = get(COL_PER_PRO)
      )
    ]
  )

  ids_s11_varios_periodos <- per_s11_id[
    ,
    .(n_periodos = uniqueN(periodo)),
    by = id
  ][
    n_periodos > 1L,
    .N
  ]

  ids_pro_varios_periodos <- per_pro_id[
    ,
    .(n_periodos = uniqueN(periodo)),
    by = id
  ][
    n_periodos > 1L,
    .N
  ]

  reg("")
  reg("--- CONSISTENCIA ID - PERIODO ---")
  reg(
    "IDs Saber 11 asociados a mas de un periodo S11: ",
    ids_s11_varios_periodos
  )
  reg(
    "IDs Saber Pro asociados a mas de un periodo Pro: ",
    ids_pro_varios_periodos
  )




  p11 <- normalizar_periodo(dt[[COL_PER_S11]])
  ppr <- normalizar_periodo(dt[[COL_PER_PRO]])

  dt_diag <- data.table(
    id_s11 = dt[[COL_S11]],
    periodo_s11 = p11$periodo_original,
    periodo_s11_valido = p11$periodo_valido,
    anio_s11 = p11$anio,
    subperiodo_s11 = p11$subperiodo,
    periodo_s11_num = p11$periodo_num,
    id_pro = dt[[COL_PRO]],
    periodo_pro = ppr$periodo_original,
    periodo_pro_valido = ppr$periodo_valido,
    anio_pro = ppr$anio,
    subperiodo_pro = ppr$subperiodo,
    periodo_pro_num = ppr$periodo_num
  )

  n_per_s11_invalido <- sum(
    !is.na(dt_diag$periodo_s11) &
    !dt_diag$periodo_s11_valido
  )

  n_per_pro_invalido <- sum(
    !is.na(dt_diag$periodo_pro) &
    !dt_diag$periodo_pro_valido
  )

  reg("")
  reg("--- VALIDACION DEL FORMATO DE PERIODO ---")
  reg(
    "Periodos S11 no vacios con formato invalido: ",
    n_per_s11_invalido
  )
  reg(
    "Periodos Pro no vacios con formato invalido: ",
    n_per_pro_invalido
  )

  valores_s11 <- sort(
    unique(
      dt_diag[
        periodo_s11_valido == TRUE,
        periodo_s11
      ]
    )
  )

  valores_pro <- sort(
    unique(
      dt_diag[
        periodo_pro_valido == TRUE,
        periodo_pro
      ]
    )
  )

  reg(
    "Periodos Saber 11 observados: ",
    paste(valores_s11, collapse = ", ")
  )
  reg(
    "Periodos Saber Pro observados: ",
    paste(valores_pro, collapse = ", ")
  )




  anios_s11_cfg <- as.integer(unlist(CFG$anios$saber11))
  anios_pro_cfg <- as.integer(unlist(CFG$anios$saberpro))

  min_s11 <- min(anios_s11_cfg)
  max_s11 <- max(anios_s11_cfg)
  min_pro <- min(anios_pro_cfg)
  max_pro <- max(anios_pro_cfg)

  dt_diag[
    ,
    en_ventana_s11 :=
      periodo_s11_valido &
      as.integer(anio_s11) >= min_s11 &
      as.integer(anio_s11) <= max_s11
  ]

  dt_diag[
    ,
    en_ventana_pro :=
      periodo_pro_valido &
      as.integer(anio_pro) >= min_pro &
      as.integer(anio_pro) <= max_pro
  ]

  dt_diag[
    ,
    temporal_valido :=
      periodo_s11_valido &
      periodo_pro_valido &
      periodo_pro_num > periodo_s11_num
  ]

  dt_diag[
    ,
    elegible_proyecto :=
      !is.na(id_s11) &
      !is.na(id_pro) &
      en_ventana_s11 &
      en_ventana_pro &
      temporal_valido
  ]

  n_en_ventana_s11 <- sum(dt_diag$en_ventana_s11, na.rm = TRUE)
  n_en_ventana_pro <- sum(dt_diag$en_ventana_pro, na.rm = TRUE)
  n_temporal_valido <- sum(dt_diag$temporal_valido, na.rm = TRUE)
  n_elegible <- sum(dt_diag$elegible_proyecto, na.rm = TRUE)

  reg("")
  reg("--- ALCANCE TEMPORAL DEL PROYECTO ---")
  reg(
    "Ventana Saber 11 configurada: ",
    min_s11, "-", max_s11
  )
  reg(
    "Ventana Saber Pro configurada: ",
    min_pro, "-", max_pro
  )
  reg(
    "Filas con S11 dentro de su ventana: ",
    n_en_ventana_s11,
    " (",
    pct(n_en_ventana_s11, n_total),
    "%)"
  )
  reg(
    "Filas con Pro dentro de su ventana: ",
    n_en_ventana_pro,
    " (",
    pct(n_en_ventana_pro, n_total),
    "%)"
  )
  reg(
    "Filas con Pro estrictamente posterior a S11: ",
    n_temporal_valido,
    " (",
    pct(n_temporal_valido, n_total),
    "%)"
  )
  reg(
    "Filas candidatas elegibles para este proyecto ",
    "(IDs presentes + ambas ventanas + Pro posterior): ",
    n_elegible,
    " (",
    pct(n_elegible, n_total),
    "%)"
  )




  tabla_periodos <- dt_diag[
    periodo_s11_valido == TRUE &
    periodo_pro_valido == TRUE,
    .(
      n_relaciones = .N,
      n_pares_id_unicos = uniqueN(
        paste(id_s11, id_pro, sep = "||")
      )
    ),
    by = .(
      periodo_s11,
      periodo_pro,
      anio_s11,
      anio_pro
    )
  ]

  tabla_periodos[
    ,
    temporal_valido :=
      as.integer(periodo_pro) > as.integer(periodo_s11)
  ]

  tabla_periodos[
    ,
    dentro_ventana :=
      as.integer(anio_s11) >= min_s11 &
      as.integer(anio_s11) <= max_s11 &
      as.integer(anio_pro) >= min_pro &
      as.integer(anio_pro) <= max_pro
  ]

  setorder(
    tabla_periodos,
    periodo_s11,
    periodo_pro
  )

  tabla_periodos[, archivo := basename(f)]
  resumen_periodos[[f]] <- tabla_periodos




  resumen_archivos[[f]] <- data.table(
    archivo = basename(f),
    n_filas = n_total,
    n_columnas = ncol(dt),
    n_ids_s11_unicos = uniqueN(dt[[COL_S11]], na.rm = TRUE),
    n_ids_pro_unicos = uniqueN(dt[[COL_PRO]], na.rm = TRUE),
    n_pares_s11_pro_unicos = nrow(puentes),
    n_duplicados_exactos = n_dup_exactos,
    n_faltantes_id_s11 = n_falta_s11,
    n_faltantes_id_pro = n_falta_pro,
    n_ids_s11_con_multiples_pro = ids_s11_multi,
    n_ids_pro_con_multiples_s11 = ids_pro_multi,
    n_ids_s11_con_multiples_periodos = ids_s11_varios_periodos,
    n_ids_pro_con_multiples_periodos = ids_pro_varios_periodos,
    n_periodos_s11_invalidos = n_per_s11_invalido,
    n_periodos_pro_invalidos = n_per_pro_invalido,
    n_relaciones_temporales_validas = n_temporal_valido,
    n_relaciones_elegibles_proyecto = n_elegible
  )




  ruta_s11 <- file.path(
    CFG$rutas$processed,
    "saber11_consolidado.parquet"
  )

  ruta_pro <- file.path(
    CFG$rutas$processed,
    "saberpro_consolidado.parquet"
  )

  if (file.exists(ruta_s11) && file.exists(ruta_pro)) {

    reg("")
    reg("--- COBERTURA CONTRA CONSOLIDADOS ---")

    if (!requireNamespace("arrow", quietly = TRUE)) {

      reg(
        "Los consolidados existen, pero no esta instalado 'arrow'; ",
        "se omite esta comprobacion."
      )

    } else {

      id_s11_consolidado <- if (
        !is.null(CFG$llaves) &&
        !is.null(CFG$llaves$col_id_en_s11)
      ) {
        CFG$llaves$col_id_en_s11
      } else {
        "estu_consecutivo"
      }

      id_pro_consolidado <- if (
        !is.null(CFG$llaves) &&
        !is.null(CFG$llaves$col_id_en_pro)
      ) {
        CFG$llaves$col_id_en_pro
      } else {
        "estu_consecutivo"
      }

      s11 <- tryCatch(
        as.data.table(
          arrow::read_parquet(
            ruta_s11,
            col_select = id_s11_consolidado
          )
        ),
        error = function(e) NULL
      )

      pro <- tryCatch(
        as.data.table(
          arrow::read_parquet(
            ruta_pro,
            col_select = id_pro_consolidado
          )
        ),
        error = function(e) NULL
      )

      if (is.null(s11) || is.null(pro)) {

        reg(
          "No fue posible leer las columnas de identificacion ",
          "de los consolidados. Se omite la cobertura."
        )

      } else {

        ids_cruce_s11 <- dt[[COL_S11]]
        ids_cruce_pro <- dt[[COL_PRO]]

        validos_s11 <- !is.na(ids_cruce_s11)
        validos_pro <- !is.na(ids_cruce_pro)

        cobertura_s11 <- mean(
          ids_cruce_s11[validos_s11] %in% s11[[1]]
        )

        cobertura_pro <- mean(
          ids_cruce_pro[validos_pro] %in% pro[[1]]
        )

        reg(
          "% de IDs del cruce hallados en Saber 11 consolidado: ",
          round(100 * cobertura_s11, 2),
          "%"
        )

        reg(
          "% de IDs del cruce hallados en Saber Pro consolidado: ",
          round(100 * cobertura_pro, 2),
          "%"
        )
      }
    }
  }




  reg("")
  reg("--- COMO INTERPRETAR ESTE DIAGNOSTICO ---")
  reg(
    "1. Si las cuatro columnas esperadas existen y los IDs tienen pocos ",
    "faltantes, el archivo tiene la estructura necesaria para actuar como puente."
  )
  reg(
    "2. La existencia de relaciones 1:N, N:1 o N:M NO invalida el puente; ",
    "indica que hay presentaciones multiples o relaciones que requieren una regla."
  )
  reg(
    "3. La regla de multiples presentaciones NO se decide automaticamente aqui."
  )
  reg(
    "4. Las relaciones fuera de la ventana o con Pro no posterior deben ",
    "documentarse y excluirse posteriormente mediante codigo."
  )
  reg(
    "5. La prueba definitiva de cobertura se hara cuando existan los ",
    "consolidados Saber 11 y Saber Pro."
  )

  guardar_productos()
}




guardar_productos()

productos <- c(
  "diagnostico_cruces.txt",
  "diagnostico_cruces_resumen.csv",
  "diagnostico_cruces_cardinalidad.csv",
  "diagnostico_cruces_periodos.csv"
)

cat("\n")
cat("--- PRODUCTOS GENERADOS ---\n")

for (p in productos) {

  ruta <- file.path(CFG$rutas$reportes_diagnostico, p)

  if (file.exists(ruta)) {
    cat("OK      ", normalizePath(ruta), "\n")
  } else {
    cat("NO SE GENERO  ", p,
        " (revisa los mensajes de ERROR de arriba)\n")
  }
}

log_msg(
  "Diagnostico de cruces terminado. Revisa ",
  normalizePath(CFG$rutas$reportes_diagnostico, mustWork = FALSE)
)
