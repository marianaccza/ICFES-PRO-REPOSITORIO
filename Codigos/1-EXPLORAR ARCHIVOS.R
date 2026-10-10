#install.packages("data.table")


source("Codigos/00_setup.R")

library(data.table)





N_INSPECCION <- 5000L
MAX_CATEGORIAS_PUBLICAS <- 20L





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


detectar_anio_nombre <- function(nombre_archivo) {

  x <- basename(nombre_archivo)

  m <- regexpr("(19|20)[0-9]{2}", x, perl = TRUE)

  if (m[1] == -1L) {
    return(NA_character_)
  }

  regmatches(x, m)
}


detectar_periodo_nombre <- function(nombre_archivo) {

  x <- basename(nombre_archivo)


  m <- regexpr("(19|20)[0-9]{2}[1-4]", x, perl = TRUE)

  if (m[1] == -1L) {
    return(NA_character_)
  }

  regmatches(x, m)
}


detectar_prueba <- function(path) {

  p <- tolower(gsub("\\\\", "/", path))

  if (grepl("/saber11/", p, fixed = TRUE)) {
    return("SABER11")
  }

  if (grepl("/saberpro/", p, fixed = TRUE)) {
    return("SABERPRO")
  }

  if (grepl("/cruces/", p, fixed = TRUE)) {
    return("CRUCES")
  }

  
  n <- tolower(basename(path))

  if (grepl("saber[_ ]?11", n)) return("SABER11")
  if (grepl("saber[_ ]?pro", n)) return("SABERPRO")
  if (grepl("cruce", n)) return("CRUCES")

  "DESCONOCIDA"
}


es_identificadora <- function(nombre_variable) {

  v <- tolower(nombre_variable)

  patrones <- c(
    "consecutivo",
    "^id$",
    "^id_",
    "_id$",
    "identificacion",
    "documento",
    "numero_documento",
    "num_documento",
    "cod_estudiante",
    "codigo_estudiante"
  )

  any(vapply(
    patrones,
    function(p) grepl(p, v, perl = TRUE),
    logical(1)
  ))
}


inferir_tipo_muestra <- function(x) {

  x <- trimws(as.character(x))
  x[x == ""] <- NA_character_

  validos <- x[!is.na(x)]

  if (length(validos) == 0L) {
    return("sin_datos_muestra")
  }

  x_num <- suppressWarnings(as.numeric(
    gsub(",", ".", validos, fixed = TRUE)
  ))

  proporcion_numerica <- mean(!is.na(x_num))

  if (proporcion_numerica == 1) {
    return("numerico_aparente")
  }

  if (proporcion_numerica >= 0.95) {
    return("mayormente_numerico")
  }

  "texto"
}


contar_filas <- function(path, sep) {

  tryCatch(
    nrow(
      fread(
        path,
        sep = sep,
        select = 1L,
        colClasses = "character",
        encoding = CFG$lectura$encoding,
        showProgress = FALSE,
        fill = TRUE
      )
    ),
    error = function(e) {
      log_msg(
        "No fue posible contar filas de ",
        basename(path),
        ": ",
        e$message,
        nivel = "WARN"
      )
      NA_integer_
    }
  )
}


detectar_columnas_periodo <- function(dt) {

  grep(
    "(?i)(^|_)(periodo|period|semestre|anio|año|year)($|_)",
    names(dt),
    value = TRUE,
    perl = TRUE
  )
}


extraer_periodos_muestra <- function(dt) {

  cols <- detectar_columnas_periodo(dt)

  if (length(cols) == 0L) {
    return(list(
      columnas = NA_character_,
      valores = NA_character_,
      anios = NA_character_
    ))
  }

  vals <- character()

  for (v in cols) {
    x <- trimws(as.character(dt[[v]]))
    x <- x[!is.na(x) & x != ""]

    # Solo retenemos valores que parezcan año o periodo.
    candidatos <- unique(x[
      grepl("^(19|20)[0-9]{2}([1-4])?$", x)
    ])

    vals <- c(vals, candidatos)
  }

  vals <- sort(unique(vals))

  if (length(vals) == 0L) {
    return(list(
      columnas = paste(cols, collapse = " | "),
      valores = NA_character_,
      anios = NA_character_
    ))
  }

  anios <- sort(unique(substr(vals, 1L, 4L)))

  list(
    columnas = paste(cols, collapse = " | "),
    valores = paste(vals, collapse = " | "),
    anios = paste(anios, collapse = " | ")
  )
}


perfilar_variable <- function(x, nombre_variable) {

  x <- trimws(as.character(x))
  x[x == ""] <- NA_character_

  validos <- x[!is.na(x)]

  pct_na <- if (length(x) == 0L) {
    NA_real_
  } else {
    round(100 * mean(is.na(x)), 2)
  }

  n_distinto <- uniqueN(validos)

  ejemplos <- if (length(validos) == 0L) {
    NA_character_
  } else {
    paste(head(unique(validos), 3L), collapse = " | ")
  }

  categorias <- NA_character_

  if (
    length(validos) > 0L &&
    n_distinto <= MAX_CATEGORIAS_PUBLICAS &&
    !es_identificadora(nombre_variable)
  ) {
    categorias <- paste(
      sort(unique(validos)),
      collapse = " | "
    )
  }

  data.table(
    tipo_inferido_muestra = inferir_tipo_muestra(x),
    pct_na_muestra = pct_na,
    n_distinto_muestra = n_distinto,
    categorias_observadas_muestra = categorias,
    ejemplos = ejemplos,
    n_filas_perfiladas = length(x)
  )
}






rutas_busqueda <- c(
  CFG$rutas$raw_saber11,
  CFG$rutas$raw_saberpro,
  CFG$rutas$raw_cruces
)

archivos_todos <- unlist(
  lapply(
    rutas_busqueda,
    function(ruta) {
      if (!dir.exists(ruta)) {
        log_msg(
          "No existe la carpeta: ",
          ruta,
          nivel = "WARN"
        )
        return(character())
      }

      list.files(
        ruta,
        full.names = TRUE,
        recursive = TRUE,
        all.files = FALSE
      )
    }
  ),
  use.names = FALSE
)

archivos_todos <- archivos_todos[file.info(archivos_todos)$isdir == FALSE]

if (length(archivos_todos) == 0L) {
  stop("No se encontraron archivos en las carpetas data/raw configuradas.")
}

extensiones <- tolower(tools::file_ext(archivos_todos))

soportados <- extensiones %in% c("csv", "txt", "tsv")

archivos <- archivos_todos[soportados]

if (any(!soportados)) {
  log_msg(
    "Se encontraron ",
    sum(!soportados),
    " archivo(s) con extensión no procesada directamente: ",
    paste(
      unique(extensiones[!soportados]),
      collapse = ", "
    ),
    nivel = "WARN"
  )
}

if (length(archivos) == 0L) {
  stop("No se encontraron archivos delimitados csv/txt/tsv.")
}

log_msg(
  "Archivos delimitados detectados: ",
  length(archivos)
)





inventario_archivos_lista <- list()
inventario_variables_lista <- list()
perfil_resultados_lista <- list()

for (i in seq_along(archivos)) {

  f <- archivos[i]

  log_msg(
    "Inspeccionando ",
    basename(f)
  )

  prueba <- detectar_prueba(f)
  extension <- tolower(tools::file_ext(f))
  sep <- detectar_separador(f)

  if (is.na(sep)) {
    log_msg(
      "No fue posible detectar el separador de ",
      basename(f),
      nivel = "WARN"
    )
    next
  }

  anio_nombre <- detectar_anio_nombre(f)
  periodo_nombre <- detectar_periodo_nombre(f)

  muestra <- tryCatch(
    fread(
      f,
      sep = sep,
      nrows = N_INSPECCION,
      colClasses = "character",
      encoding = CFG$lectura$encoding,
      showProgress = FALSE,
      fill = TRUE,
      strip.white = TRUE
    ),
    error = function(e) {
      log_msg(
        "No fue posible leer la muestra de ",
        basename(f),
        ": ",
        e$message,
        nivel = "WARN"
      )
      NULL
    }
  )

  if (is.null(muestra)) {
    next
  }


  setnames(
    muestra,
    tolower(trimws(names(muestra)))
  )

  info_periodos <- extraer_periodos_muestra(muestra)


  anio_observado_unico <- NA_character_

  if (!is.na(info_periodos$anios)) {
    anios_obs <- unlist(strsplit(
      info_periodos$anios,
      "\\s*\\|\\s*"
    ))

    if (length(unique(anios_obs)) == 1L) {
      anio_observado_unico <- unique(anios_obs)
    }
  }

  anio_efectivo <- if (!is.na(anio_nombre)) {
    anio_nombre
  } else {
    anio_observado_unico
  }

  n_filas <- contar_filas(f, sep)

  info_f <- file.info(f)

  inventario_archivos_lista[[length(inventario_archivos_lista) + 1L]] <-
    data.table(
      archivo = basename(f),
      prueba = prueba,
      extension = extension,
      anio = anio_efectivo,
      anio_nombre = anio_nombre,
      periodo_nombre = periodo_nombre,
      columnas_periodo_muestra = info_periodos$columnas,
      periodos_observados_muestra = info_periodos$valores,
      anios_observados_muestra = info_periodos$anios,
      separador = sep,
      encoding = CFG$lectura$encoding,
      n_filas = n_filas,
      n_columnas = ncol(muestra),
      peso_mb = round(info_f$size / (1024^2), 2),
      fecha_modificacion_archivo = as.character(info_f$mtime),
      md5 = unname(tools::md5sum(f)),
      ruta = gsub("\\\\", "/", f)
    )




  perfiles_archivo <- rbindlist(
    lapply(
      names(muestra),
      function(v) {

        perfil <- perfilar_variable(
          muestra[[v]],
          v
        )

        cbind(
          data.table(
            archivo = basename(f),
            prueba = prueba,
            anio = anio_efectivo,
            periodo = periodo_nombre,
            variable = v,
            posible_identificador = es_identificadora(v)
          ),
          perfil
        )
      }
    ),
    fill = TRUE
  )

  inventario_variables_lista[[length(inventario_variables_lista) + 1L]] <- perfiles_archivo


  cols_resultados <- grep(
    "(?i)(punt|puntaje|score|percentil|_desem$|_pnal$|_pnbc$|_pgref$)",
    names(muestra),
    value = TRUE,
    perl = TRUE
  )

  if (length(cols_resultados) > 0L) {

    perfiles_resultados <- rbindlist(
      lapply(
        cols_resultados,
        function(v) {

          x <- trimws(as.character(muestra[[v]]))
          x[x == ""] <- NA_character_

          x_num <- suppressWarnings(
            as.numeric(
              gsub(",", ".", x, fixed = TRUE)
            )
          )

          validos <- x_num[!is.na(x_num)]

          if (length(validos) == 0L) {
            return(NULL)
          }

          data.table(
            prueba = prueba,
            anio = anio_efectivo,
            periodo = periodo_nombre,
            archivo = basename(f),
            variable = v,
            n_validos_muestra = length(validos),
            minimo_muestra = min(validos),
            maximo_muestra = max(validos),
            media_muestra = mean(validos),
            sd_muestra = if (length(validos) > 1L) {
              sd(validos)
            } else {
              NA_real_
            }
          )
        }
      ),
      fill = TRUE
    )

    if (nrow(perfiles_resultados) > 0L) {
      perfil_resultados_lista[[length(perfil_resultados_lista) + 1L]] <- perfiles_resultados
    }
  }
}





inventario_archivos <- rbindlist(
  inventario_archivos_lista,
  fill = TRUE
)

inventario_variables <- rbindlist(
  inventario_variables_lista,
  fill = TRUE
)

perfil_puntajes <- if (length(perfil_resultados_lista) > 0L) {
  rbindlist(
    perfil_resultados_lista,
    fill = TRUE
  )
} else {
  data.table()
}


setorder(
  inventario_archivos,
  prueba,
  anio,
  archivo
)

setorder(
  inventario_variables,
  prueba,
  anio,
  archivo,
  variable
)

if (nrow(perfil_puntajes) > 0L) {
  setorder(
    perfil_puntajes,
    prueba,
    anio,
    periodo,
    variable,
    archivo
  )
}




inventario_variables_publico <- copy(
  inventario_variables
)


inventario_variables_publico[
  ,
  ejemplos := NULL
]


inventario_variables_publico[
  posible_identificador == TRUE,
  categorias_observadas_muestra := NA_character_
]




presencia_base <- inventario_variables[
  prueba %in% c("SABER11", "SABERPRO") &
  !is.na(anio) &
  anio != "",
  .(
    n_archivos_anio = uniqueN(archivo)
  ),
  by = .(
    prueba,
    variable,
    anio
  )
]

if (nrow(presencia_base) > 0L) {

  matriz_presencia <- dcast(
    presencia_base,
    prueba + variable ~ anio,
    value.var = "n_archivos_anio",
    fill = 0
  )

  anios_por_prueba <- inventario_archivos[
    prueba %in% c("SABER11", "SABERPRO") &
    !is.na(anio) &
    anio != "",
    .(
      n_anios_disponibles_prueba = uniqueN(anio)
    ),
    by = prueba
  ]

  n_anios_presente <- presencia_base[
    ,
    .(
      n_anios_presente = uniqueN(anio)
    ),
    by = .(
      prueba,
      variable
    )
  ]

  matriz_presencia <- merge(
    matriz_presencia,
    n_anios_presente,
    by = c("prueba", "variable"),
    all.x = TRUE
  )

  matriz_presencia <- merge(
    matriz_presencia,
    anios_por_prueba,
    by = "prueba",
    all.x = TRUE
  )

  matriz_presencia[
    ,
    presente_en_todos_los_anios :=
      n_anios_presente == n_anios_disponibles_prueba
  ]

  setorder(
    matriz_presencia,
    prueba,
    variable
  )

} else {

  matriz_presencia <- data.table()
}




validar_anios <- function(prueba, anios_config) {

  encontrados <- sort(
    unique(
      as.integer(
        inventario_archivos[
          prueba == !!prueba &
          !is.na(anio),
          anio
        ]
      )
    )
  )

  esperados <- sort(
    as.integer(
      unlist(anios_config)
    )
  )

  faltantes <- setdiff(
    esperados,
    encontrados
  )

  inesperados <- setdiff(
    encontrados,
    esperados
  )

  if (length(faltantes) > 0L) {
    log_msg(
      prueba,
      ": años declarados en config.yml SIN archivo/periodo detectado -> ",
      paste(faltantes, collapse = ", "),
      nivel = "WARN"
    )
  }

  if (length(inesperados) > 0L) {
    log_msg(
      prueba,
      ": años detectados que NO están declarados en config.yml -> ",
      paste(inesperados, collapse = ", "),
      nivel = "WARN"
    )
  }
}

validar_anios <- function(nombre_prueba, anios_config) {

  encontrados <- sort(
    unique(
      as.integer(
        inventario_archivos[
          prueba == nombre_prueba &
          !is.na(anio),
          anio
        ]
      )
    )
  )

  esperados <- sort(
    as.integer(
      unlist(anios_config)
    )
  )

  faltantes <- setdiff(
    esperados,
    encontrados
  )

  inesperados <- setdiff(
    encontrados,
    esperados
  )

  if (length(faltantes) > 0L) {
    log_msg(
      nombre_prueba,
      ": años declarados en config.yml SIN archivo/periodo detectado -> ",
      paste(faltantes, collapse = ", "),
      nivel = "WARN"
    )
  }

  if (length(inesperados) > 0L) {
    log_msg(
      nombre_prueba,
      ": años detectados que NO están declarados en config.yml -> ",
      paste(inesperados, collapse = ", "),
      nivel = "WARN"
    )
  }
}

validar_anios(
  "SABER11",
  CFG$anios$saber11
)

validar_anios(
  "SABERPRO",
  CFG$anios$saberpro
)




dir.create(
  CFG$rutas$reportes_exploracion,
  recursive = TRUE,
  showWarnings = FALSE
)

fwrite(
  inventario_archivos,
  file.path(
    CFG$rutas$reportes_exploracion,
    "inventario_archivos.csv"
  ),
  bom = TRUE
)

fwrite(
  inventario_variables,
  file.path(
    CFG$rutas$reportes_exploracion,
    "inventario_variables.csv"
  ),
  bom = TRUE
)

fwrite(
  inventario_variables_publico,
  file.path(
    CFG$rutas$reportes_exploracion,
    "inventario_variables_publico.csv"
  ),
  bom = TRUE
)

if (nrow(matriz_presencia) > 0L) {
  fwrite(
    matriz_presencia,
    file.path(
      CFG$rutas$reportes_exploracion,
      "matriz_presencia_variables.csv"
    ),
    bom = TRUE
  )
}

if (nrow(perfil_puntajes) > 0L) {
  fwrite(
    perfil_puntajes,
    file.path(
      CFG$rutas$reportes_exploracion,
      "perfil_puntajes_muestra.csv"
    ),
    bom = TRUE
  )
}




cat("\n RESUMEN DE ARCHIVOS \n")

resumen_archivos <- inventario_archivos[
  ,
  .(
    archivos = .N,
    filas = sum(n_filas, na.rm = TRUE),
    anios_detectados = paste(
      sort(unique(anio[!is.na(anio)])),
      collapse = ", "
    )
  ),
  by = prueba
]

print(resumen_archivos)

if (nrow(matriz_presencia) > 0L) {

  cat("\n--- Variables presentes en todos los años de SU propia prueba ---\n")

  print(
    matriz_presencia[
      presente_en_todos_los_anios == TRUE,
      .(
        prueba,
        variable,
        n_anios_presente,
        n_anios_disponibles_prueba
      )
    ]
  )

  cat("\n--- Variables intermitentes ---\n")

  print(
    matriz_presencia[
      presente_en_todos_los_anios == FALSE,
      .(
        prueba,
        variable,
        n_anios_presente,
        n_anios_disponibles_prueba
      )
    ]
  )
}

if (nrow(perfil_puntajes) > 0L) {

  cat("\n--- Perfil EXPLORATORIO de resultados/puntajes (solo muestra) ---\n")

  print(
    head(
      perfil_puntajes,
      30L
    )
  )
}

cat(
  "\nIMPORTANTE:\n",
  "- 'inventario_variables.csv' es LOCAL y puede contener ejemplos reales.\n",
  "- 'inventario_variables_publico.csv' elimina ejemplos y protege variables identificadoras.\n",
  "- Los perfiles usan una muestra de hasta ",
  N_INSPECCION,
  " filas por archivo.\n",
  "- Las categorías definitivas deben validarse con los diccionarios ICFES.\n",
  "- 'perfil_puntajes_muestra.csv' NO demuestra comparabilidad entre años.\n",
  sep = ""
)

log_msg(
  "Inventario terminado. Revisa docs/inventario_archivos.csv, ",
  "docs/inventario_variables_publico.csv y ",
  "docs/matriz_presencia_variables.csv"
)
