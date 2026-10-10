source("Codigos/00_setup.R")

#install.packages(c("here", "data.table"))

library(here)
library(data.table)

RUTA_BASE <- getwd()

RUTA_HOMOLOG <- file.path(CFG$rutas$tablas_apoyo, "homologacion_variables.csv")

RUTA_RAW_S11 <- CFG$rutas$raw_saber11
RUTA_SAL_S11 <- CFG$rutas$interim_saber11

RUTA_RAW_PRO <- CFG$rutas$raw_saberpro
RUTA_SAL_PRO <- CFG$rutas$interim_saberpro

RUTA_SALIDA_S11 <- CFG$rutas$renombrados_saber11
RUTA_SALIDA_PRO <- CFG$rutas$renombrados_saberpro

dir.create(RUTA_SALIDA_S11, recursive = TRUE, showWarnings = FALSE)
dir.create(RUTA_SALIDA_PRO, recursive = TRUE, showWarnings = FALSE)



MAPA_S11 <- list(
  "20141" = list(
    ruta_entrada  = file.path(RUTA_SAL_S11, "Saber11_20141_procesado.csv"),
    nombre_salida = "Examen_Saber_11_20141.txt"
  ),
  "20142" = list(
    ruta_entrada  = file.path(RUTA_SAL_S11, "Saber11_20142_procesado.csv"),
    nombre_salida = "Examen_Saber_11_20142.txt"
  ),
  "20151" = list(
    ruta_entrada  = file.path(RUTA_SAL_S11, "Saber11_20151_procesado.csv"),
    nombre_salida = "Examen_Saber_11_20151.txt"
  ),
  "20152" = list(
    ruta_entrada  = file.path(RUTA_SAL_S11, "Saber11_20152_procesado.csv"),
    nombre_salida = "Examen_Saber_11_20152.txt"
  )
)

MAPA_PRO <- list(
  "2014" = list(
    ruta_entrada  = file.path(RUTA_SAL_PRO, "SaberPro_2014_procesado.csv"),
    nombre_salida = "Examen_Saber_Pro_Genericas_2014.txt"
  ),
  "2015" = list(
    ruta_entrada  = file.path(RUTA_SAL_PRO, "SaberPro_2015_procesado.csv"),
    nombre_salida = "Examen_Saber_Pro_Genericas_2015.txt"
  ),
  "2016" = list(
    ruta_entrada  = file.path(RUTA_SAL_PRO, "SaberPro_2016_procesado.csv"),
    nombre_salida = "Examen_Saber_Pro_Genericas_2016.txt"
  ),
  "2017" = list(
    ruta_entrada  = file.path(RUTA_SAL_PRO, "SaberPro_2017_procesado.csv"),
    nombre_salida = "Examen_Saber_Pro_Genericas_2017.txt"
  ),
  "2018" = list(
    ruta_entrada  = file.path(RUTA_SAL_PRO, "SaberPro_2018_procesado.csv"),
    nombre_salida = "Examen_Saber_Pro_Genericas_2018.txt"
  ),
  "2021" = list(
    ruta_entrada  = file.path(RUTA_SAL_PRO, "SaberPro_2021_procesado.csv"),
    nombre_salida = "Examen_Saber_Pro_Genericas_2021.txt"
  )
)


PERIODOS_RAW_PRO <- c("2019", "2020", "2022", "2023", "2024")
PERIODOS_RAW_S11 <- as.vector(outer(2016:2025, 1:2, paste0))




if (!file.exists(RUTA_HOMOLOG)) {
  stop("No se encontró el archivo de homologación en: ", RUTA_HOMOLOG)
}


hom <- fread(
  RUTA_HOMOLOG,
  sep         = ";",
  encoding    = "UTF-8",
  colClasses  = "character",
  strip.white = TRUE,
  fill        = TRUE,
  na.strings  = c("", "NA")
)


setnames(hom, sub("^\\ufeff", "", trimws(names(hom))))

cat("Columnas encontradas en homologacion:\n")
print(names(hom))

columnas_necesarias <- c("prueba", "periodo", "variable", "nombre_unificado")
faltantes_columnas  <- setdiff(columnas_necesarias, names(hom))

if (length(faltantes_columnas) > 0) {
  stop(
    "Faltan estas columnas en homologacion_variables.csv: ",
    paste(faltantes_columnas, collapse = ", ")
  )
}

# Conservar solo las columnas que realmente necesita este proceso
hom <- hom[, ..columnas_necesarias]


hom[, prueba           := toupper(trimws(prueba))]
hom[, periodo          := trimws(periodo)]
hom[, variable         := trimws(variable)]
hom[, nombre_unificado := trimws(nombre_unificado)]


hom <- hom[
  !is.na(prueba) & prueba != "" &
    !is.na(periodo) & periodo != "" &
    !is.na(variable) & variable != "" &
    !is.na(nombre_unificado) & nombre_unificado != ""
]


nombres_invalidos <- hom[
  !grepl("^[a-z][a-z0-9_]*$", nombre_unificado)
]

if (nrow(nombres_invalidos) > 0) {
  cat("\nERROR: hay nombres_unificados que no cumplen la convención final:\n")
  print(nombres_invalidos)
  stop(
    "Corrige los nombres anteriores en homologacion_variables.csv. ",
    "Deben estar en minúscula y contener solo letras, números y _."
  )
}


conflictos_origen <- hom[
  , .(n_destinos = uniqueN(nombre_unificado)),
  by = .(prueba, periodo, variable)
][n_destinos > 1]

if (nrow(conflictos_origen) > 0) {
  cat("\nERROR: una misma variable tiene más de un nombre_unificado:\n")
  print(conflictos_origen)
  stop("Hay reglas contradictorias en homologacion_variables.csv.")
}


colisiones_homologacion <- hom[
  , .(
    n_variables = uniqueN(variable),
    variables   = paste(unique(variable), collapse = " | ")
  ),
  by = .(prueba, periodo, nombre_unificado)
][n_variables > 1]

if (nrow(colisiones_homologacion) > 0) {
  cat("\nERROR: hay colisiones de nombres finales en la homologación:\n")
  print(colisiones_homologacion)
  stop("Dos o más variables quedarían con el mismo nombre_unificado.")
}

cat("\nReglas de homologacion cargadas:", nrow(hom), "\n")
cat("Pruebas:", paste(unique(hom$prueba), collapse = ", "), "\n")
cat(
  "Periodos (muestra):",
  paste(head(sort(unique(hom$periodo)), 8), collapse = ", "),
  "...\n\n"
)



extraer_periodo <- function(nombre_archivo) {
  # Primero busca períodos de 5 dígitos, por ejemplo 20141 o 20252
  m <- regmatches(
    nombre_archivo,
    regexpr("(19|20)[0-9]{3}", nombre_archivo)
  )
  
  if (length(m) == 0 || is.na(m) || nchar(m) != 5) {
    # Si no existe, busca año de 4 dígitos, por ejemplo 2014 o 2024
    m <- regmatches(
      nombre_archivo,
      regexpr("(19|20)[0-9]{2}", nombre_archivo)
    )
  }
  
  if (length(m) == 0 || is.na(m) || m == "") NA_character_ else m
}


detectar_sep <- function(ruta) {
  linea <- readLines(ruta, n = 1L, warn = FALSE, encoding = "UTF-8")
  
  if (length(linea) == 0) return(",")
  
  n_punto_coma <- lengths(regmatches(linea, gregexpr(";", linea, fixed = TRUE)))
  n_comas      <- lengths(regmatches(linea, gregexpr(",", linea, fixed = TRUE)))
  
  if (n_punto_coma > n_comas) ";" else ","
}


detectar_prueba <- function(nombre_archivo) {
  nombre_lower <- tolower(nombre_archivo)
  
  if (grepl("saber[_ ]*pro|saberpro", nombre_lower)) return("SABERPRO")
  if (grepl("saber[_ ]*11|saber11|icfes", nombre_lower)) return("SABER11")
  
  return(NA_character_)
}



construir_lista <- function(ruta_raw, mapa_procesados,
                            prueba_etiqueta, ruta_out,
                            periodos_raw_permitidos = NULL) {
  
  lista <- list()
  
  
  for (periodo in names(mapa_procesados)) {
    
    entrada       <- mapa_procesados[[periodo]]$ruta_entrada
    nombre_salida <- mapa_procesados[[periodo]]$nombre_salida
    
    if (!file.exists(entrada)) {
      cat("AVISO: archivo procesado no encontrado ->", entrada, "\n")
      next
    }
    
    cat(
      "INFO: periodo", periodo,
      "-> leer:", basename(entrada),
      "-> guardar como:", nombre_salida, "\n"
    )
    
    lista[[length(lista) + 1L]] <- list(
      ruta_entrada  = entrada,
      nombre_salida = nombre_salida,
      periodo       = periodo,
      prueba        = prueba_etiqueta,
      ruta_salida   = ruta_out
    )
  }
  
  
  archivos_raw <- list.files(
    ruta_raw,
    pattern    = "\\.(csv|CSV|txt|TXT)$",
    full.names = TRUE,
    recursive  = FALSE
  )
  
  archivos_raw <- archivos_raw[
    !grepl("completo|procesado", basename(archivos_raw), ignore.case = TRUE)
  ]
  
  periodos_ya_cubiertos <- names(mapa_procesados)
  
  for (ruta in archivos_raw) {
    
    nombre  <- basename(ruta)
    periodo <- extraer_periodo(nombre)
    
    if (is.na(periodo)) {
      cat("AVISO: no fue posible extraer periodo de ->", nombre, "\n")
      next
    }
    
    anio <- substr(periodo, 1, 4)
    
    
    if (
      periodo %in% periodos_ya_cubiertos ||
      anio    %in% periodos_ya_cubiertos
    ) {
      next
    }
    
    
    if (!is.null(periodos_raw_permitidos)) {
      if (!(periodo %in% periodos_raw_permitidos ||
            anio %in% periodos_raw_permitidos)) {
        next
      }
    }
    
    lista[[length(lista) + 1L]] <- list(
      ruta_entrada  = ruta,
      nombre_salida = nombre,
      periodo       = periodo,
      prueba        = prueba_etiqueta,
      ruta_salida   = ruta_out
    )
  }
  
  lista
}


lista_s11 <- construir_lista(
  RUTA_RAW_S11,
  MAPA_S11,
  "SABER11",
  RUTA_SALIDA_S11,
  PERIODOS_RAW_S11
)

lista_pro <- construir_lista(
  RUTA_RAW_PRO,
  MAPA_PRO,
  "SABERPRO",
  RUTA_SALIDA_PRO,
  PERIODOS_RAW_PRO
)

cat("\nRUTEO DE ARCHIVOS:\n")
cat("  Saber 11 procesados (salida): 20141, 20142, 20151, 20152\n")
cat("  Saber 11 originales (raw):    20161 a 20252\n")
cat("  Saber Pro procesados (salida): 2014-2018 y 2021\n")
cat("  Saber Pro originales (raw):    2019, 2020, 2022, 2023, 2024\n\n")

TODOS_ARCHIVOS <- c(lista_s11, lista_pro)

if (length(TODOS_ARCHIVOS) == 0) {
  stop("No se encontró ningún archivo para procesar.")
}



log_filas <- list()

for (item in TODOS_ARCHIVOS) {
  
  ruta            <- item$ruta_entrada
  nombre          <- item$nombre_salida
  periodo_archivo <- item$periodo
  prueba_archivo  <- item$prueba
  
  cat(
    "\n---", nombre,
    "| prueba:", prueba_archivo,
    "| periodo:", periodo_archivo, "\n"
  )
  
  anio_archivo <- substr(periodo_archivo, 1, 4)
  
  
  reglas <- hom[
    prueba == prueba_archivo & periodo == periodo_archivo
  ]
  
  
  if (nrow(reglas) == 0) {
    reglas <- hom[
      prueba == prueba_archivo & periodo == anio_archivo
    ]
  }
  
  if (nrow(reglas) == 0) {
    cat(
      "   AVISO: sin reglas de homologacion para",
      prueba_archivo,
      "periodo", periodo_archivo,
      "ni año", anio_archivo, "\n"
    )
    next
  }
  
  cat("   Reglas seleccionadas:", nrow(reglas), "\n")
  
  sep <- detectar_sep(ruta)
  
  dt <- tryCatch(
    fread(
      ruta,
      sep          = sep,
      colClasses   = "character",
      encoding     = "UTF-8",
      showProgress = FALSE,
      check.names  = FALSE
    ),
    error = function(e) {
      cat("   ERROR leyendo:", e$message, "\n")
      NULL
    }
  )
  
  if (is.null(dt)) next
  
  
  setnames(dt, sub("^\\ufeff", "", trimws(names(dt))))
  
  n_orig <- ncol(dt)
  
  
  if (anyDuplicated(names(dt)) > 0) {
    duplicadas <- unique(names(dt)[duplicated(names(dt))])
    cat(
      "   ERROR: el archivo tiene encabezados duplicados:",
      paste(duplicadas, collapse = ", "), "\n"
    )
    next
  }
  
  
  presentes <- reglas$variable[reglas$variable %in% names(dt)]
  presentes <- unique(presentes)
  
  if (length(presentes) == 0) {
    cat("   AVISO: ninguna columna con regla fue encontrada.\n")
    cat(
      "   Ejemplo columnas archivo:",
      paste(head(names(dt), 10), collapse = ", "), "\n"
    )
    cat(
      "   Ejemplo columnas homologacion:",
      paste(head(reglas$variable, 10), collapse = ", "), "\n"
    )
    next
  }
  
  ausentes  <- setdiff(unique(reglas$variable), names(dt))
  sin_regla <- setdiff(names(dt), unique(reglas$variable))
  
  
  mapa <- unique(
    reglas[
      variable %in% presentes,
      .(variable, nombre_unificado)
    ]
  )
  
  
  colisiones <- mapa[, .N, by = nombre_unificado][N > 1]
  
  if (nrow(colisiones) > 0) {
    cat("   ERROR: existen colisiones REALES en este archivo:\n")
    print(colisiones)
    cat("   Reglas responsables:\n")
    print(mapa[nombre_unificado %in% colisiones$nombre_unificado])
    next
  }
  
  
  dt <- dt[, ..presentes]
  
  
  setnames(
    dt,
    old = mapa$variable,
    new = mapa$nombre_unificado
  )
  
  
  dt[, periodo_origen := periodo_archivo]
  
  ruta_salida_archivo <- file.path(item$ruta_salida, nombre)
  
  fwrite(
    dt,
    ruta_salida_archivo,
    sep   = ",",
    bom   = TRUE,
    na    = "",
    quote = TRUE
  )
  
  cat(
    "   OK | original:", n_orig,
    "cols -> conservadas:", ncol(dt) - 1L,
    "| descartadas:", length(sin_regla),
    "| objetivo sin dato:", length(ausentes), "\n"
  )
  
  if (length(ausentes) > 0) {
    cat(
      "   Variables objetivo NO encontradas:",
      paste(ausentes, collapse = ", "), "\n"
    )
  }
  
  log_filas[[length(log_filas) + 1L]] <- data.table(
    archivo     = nombre,
    prueba      = prueba_archivo,
    periodo     = periodo_archivo,
    col_orig    = n_orig,
    col_final   = ncol(dt) - 1L,
    descartadas = length(sin_regla),
    sin_dato    = length(ausentes),
    filas       = nrow(dt)
  )
}



if (length(log_filas) > 0) {
  
  log_final <- rbindlist(log_filas, fill = TRUE)
  
  cat("\n============================================================\n")
  cat("RESUMEN DEL PROCESO\n")
  cat("============================================================\n")
  print(log_final)
  
  ruta_log <- file.path(CFG$rutas$reportes_limpieza, "log_homologacion_variables.csv")
  
  fwrite(
    log_final,
    ruta_log,
    sep   = ",",
    bom   = TRUE,
    na    = "",
    quote = TRUE
  )
  
  cat("\nLog guardado en:", ruta_log, "\n")
  
} else {
  cat("\nAVISO: no se generó ningún archivo homologado.\n")
}

cat("\nProceso terminado.\n")
