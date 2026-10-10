source("Codigos/00_setup.R")

#install.packages(c("here", "data.table"))

library(here)
library(data.table)

RUTA_BASE <- getwd()

RUTA_S11 <- CFG$rutas$renombrados_saber11
RUTA_PRO <- CFG$rutas$renombrados_saberpro

RUTA_CLEAN_S11 <- CFG$rutas$limpios_saber11
RUTA_CLEAN_PRO <- CFG$rutas$limpios_saberpro

dir.create(RUTA_CLEAN_S11, recursive = TRUE, showWarnings = FALSE)
dir.create(RUTA_CLEAN_PRO, recursive = TRUE, showWarnings = FALSE)

RUTA_RANGOS <- file.path(CFG$rutas$tablas_apoyo, "rangos_validos.csv")
RUTA_HOMOLOG <- file.path(CFG$rutas$tablas_apoyo, "homologacion_variables.csv")



hom <- fread(
  RUTA_HOMOLOG,
  sep         = ";",
  encoding    = "UTF-8",
  colClasses  = "character",
  strip.white = TRUE
)

setnames(hom, trimws(names(hom)))
setnames(hom, sub("^\ufeff", "", names(hom)))

columnas_hom_necesarias <- c("prueba", "periodo", "variable", "nombre_unificado")
faltantes_hom <- setdiff(columnas_hom_necesarias, names(hom))

if (length(faltantes_hom) > 0) {
  stop(
    "Faltan columnas en homologacion_variables.csv: ",
    paste(faltantes_hom, collapse = ", ")
  )
}

hom[, nombre_unificado := trimws(nombre_unificado)]

NOMBRES_FINALES <- sort(unique(
  hom[!is.na(nombre_unificado) & nombre_unificado != "", nombre_unificado]
))

cat("Nombres finales vigentes cargados desde homologacion_variables.csv:",
    length(NOMBRES_FINALES), "\n")



nombre_final_actual <- function(x) {
  
  if (is.na(x) || trimws(x) == "") return(x)
  
  x <- trimws(x)
  
  
  if (x %in% NOMBRES_FINALES) {
    return(x)
  }
  
  
  coincidencias <- NOMBRES_FINALES[
    tolower(NOMBRES_FINALES) == tolower(x)
  ]
  
  if (length(coincidencias) == 1) {
    return(coincidencias)
  }
  
  
  x
}



DOMINIOS <- list(
  desempeno_desemp_ingles_s11    = c("A-", "A1", "A2", "B+", "B1"),
  desempeno_mod_ingles_desem_pro = c("-A1", "A1", "A2", "B1", "B2")
)



dominios_no_homologados <- setdiff(names(DOMINIOS), NOMBRES_FINALES)

if (length(dominios_no_homologados) > 0) {
  warning(
    "Estas variables de DOMINIOS no aparecen como nombre_unificado actual: ",
    paste(dominios_no_homologados, collapse = ", ")
  )
}



rangos <- fread(
  RUTA_RANGOS,
  sep         = ";",
  encoding    = "UTF-8",
  colClasses  = "character",
  strip.white = TRUE
)

setnames(rangos, trimws(names(rangos)))
setnames(rangos, sub("^\ufeff", "", names(rangos)))

columnas_rangos_necesarias <- c("variable_final", "minimo", "maximo")
faltantes_rangos <- setdiff(columnas_rangos_necesarias, names(rangos))

if (length(faltantes_rangos) > 0) {
  stop(
    "Faltan columnas en rangos_validos.csv: ",
    paste(faltantes_rangos, collapse = ", ")
  )
}

rangos[, variable_final := trimws(variable_final)]



rangos[, variable_final_original := variable_final]

rangos[, variable_final := vapply(
  variable_final,
  nombre_final_actual,
  character(1)
)]

corregidos <- rangos[
  !is.na(variable_final_original) &
    variable_final_original != variable_final
]

if (nrow(corregidos) > 0) {
  
  cat("\nNombres antiguos detectados en rangos_validos.csv y corregidos:\n")
  
  print(unique(
    corregidos[, .(
      nombre_anterior = variable_final_original,
      nombre_actual   = variable_final
    )]
  ))
}



rangos_no_homologados <- unique(
  rangos[
    !is.na(variable_final) &
      variable_final != "" &
      !variable_final %in% NOMBRES_FINALES,
    variable_final
  ]
)

if (length(rangos_no_homologados) > 0) {
  
  cat(
    "\nAVISO: estas variables de rangos_validos.csv no aparecen actualmente",
    "en nombre_unificado de homologacion_variables.csv:\n"
  )
  
  for (v in rangos_no_homologados) {
    cat("  -", v, "\n")
  }
  
  cat(
    "Estas variables simplemente no se aplicaran si tampoco aparecen",
    "en los archivos procesados.\n\n"
  )
}



rangos_num <- rangos[
  !is.na(minimo) & minimo != "" &
    !is.na(maximo) & maximo != ""
]

rangos_num[, minimo := suppressWarnings(as.numeric(minimo))]
rangos_num[, maximo := suppressWarnings(as.numeric(maximo))]


rangos_num <- rangos_num[
  !is.na(minimo) & !is.na(maximo)
]

cat("\nRangos numericos cargados:", nrow(rangos_num), "variables\n")
cat("Dominios categoricos:      ", length(DOMINIOS), "variables\n\n")



limpiar_archivo <- function(ruta_entrada, ruta_salida_dir) {
  
  nombre <- basename(ruta_entrada)
  cat("\n---", nombre, "\n")
  
  
  sep <- {
    l <- readLines(ruta_entrada, n = 1L, warn = FALSE)
    if (grepl(";", l)) ";" else ","
  }
  
  dt <- tryCatch(
    fread(
      ruta_entrada,
      sep          = sep,
      colClasses   = "character",
      encoding     = "UTF-8",
      showProgress = FALSE
    ),
    error = function(e) {
      cat("  ERROR leyendo:", e$message, "\n")
      NULL
    }
  )
  
  if (is.null(dt)) {
    return(invisible(NULL))
  }
  
  
  setnames(dt, trimws(names(dt)))
  setnames(dt, sub("^\ufeff", "", names(dt)))
  
  n_ini <- nrow(dt)
  filas_eliminadas <- 0L
  log_vars <- character(0)
  
  
  
  vars_num_presentes <- intersect(
    rangos_num$variable_final,
    names(dt)
  )
  
  
  
  for (v in vars_num_presentes) {
    
    raw  <- trimws(dt[[v]])
    vals <- suppressWarnings(as.numeric(raw))
    
    tiene_decimal <- grepl("\\.", raw) & !is.na(vals)
    n_dec <- sum(tiene_decimal)
    
    if (n_dec > 0) {
      
      dt[
        tiene_decimal,
        (v) := as.character(floor(vals[tiene_decimal]))
      ]
      
      cat(sprintf(
        "  [decimal->entero] %s: %d valores convertidos\n",
        v,
        n_dec
      ))
    }
  }
  
  
  
  for (v in vars_num_presentes) {
    
    if (!v %in% names(dt)) next
    
    fila_rango <- rangos_num[variable_final == v]
    
    if (nrow(fila_rango) == 0) next
    
    
    if (nrow(fila_rango) > 1) {
      cat(
        "  AVISO: hay", nrow(fila_rango),
        "rangos definidos para", v,
        "- se usa el primero.\n"
      )
    }
    
    vmin <- fila_rango$minimo[1]
    vmax <- fila_rango$maximo[1]
    
    vals <- suppressWarnings(as.numeric(dt[[v]]))
    
    fuera <- is.na(vals) | vals < vmin | vals > vmax
    n_fuera <- sum(fuera)
    
    if (n_fuera > 0) {
      
      dt <- dt[!fuera]
      
      filas_eliminadas <- filas_eliminadas + n_fuera
      
      log_vars <- c(
        log_vars,
        sprintf(
          "%s [%g-%g]: %d filas",
          v,
          vmin,
          vmax,
          n_fuera
        )
      )
    }
  }
  
  
  
  for (v in vars_num_presentes) {
    
    if (!v %in% names(dt)) next
    
    parte_entera <- gsub(
      "\\..*$",
      "",
      trimws(dt[[v]])
    )
    
    parte_entera <- gsub(
      "[^0-9]",
      "",
      parte_entera
    )
    
    mas_tres <- nchar(parte_entera) > 3 & parte_entera != ""
    n_fuera  <- sum(mas_tres)
    
    if (n_fuera > 0) {
      
      dt <- dt[!mas_tres]
      
      filas_eliminadas <- filas_eliminadas + n_fuera
      
      log_vars <- c(
        log_vars,
        sprintf(
          "%s [>3 digitos]: %d filas",
          v,
          n_fuera
        )
      )
    }
  }
  
  
  
  vars_cat_presentes <- intersect(
    names(DOMINIOS),
    names(dt)
  )
  
  for (v in vars_cat_presentes) {
    
    dominio <- DOMINIOS[[v]]
    
    fuera <- (
      !trimws(dt[[v]]) %in% dominio &
        !is.na(dt[[v]]) &
        trimws(dt[[v]]) != ""
    )
    
    n_fuera <- sum(fuera)
    
    if (n_fuera > 0) {
      
      dt <- dt[!fuera]
      
      filas_eliminadas <- filas_eliminadas + n_fuera
      
      log_vars <- c(
        log_vars,
        sprintf(
          "%s [dominio: %s]: %d filas",
          v,
          paste(dominio, collapse = "|"),
          n_fuera
        )
      )
    }
  }
  
  
  
  ruta_out <- file.path(
    ruta_salida_dir,
    nombre
  )
  
  fwrite(
    dt,
    ruta_out,
    sep   = ",",
    bom   = TRUE,
    na    = "",
    quote = TRUE
  )
  
  
  cat(sprintf(
    "  Filas: %d -> %d  (eliminadas: %d)\n",
    n_ini,
    nrow(dt),
    filas_eliminadas
  ))
  
  if (length(log_vars) > 0) {
    
    cat("  Motivos de eliminacion:\n")
    
    for (l in log_vars) {
      cat("    -", l, "\n")
    }
    
  } else {
    
    cat("  Sin filas fuera de rango.\n")
  }
  
  
  invisible(
    list(
      archivo     = nombre,
      ini         = n_ini,
      fin         = nrow(dt),
      eliminadas  = filas_eliminadas
    )
  )
}



archivos_s11 <- list.files(
  RUTA_S11,
  pattern     = "\\.(csv|CSV|txt|TXT)$",
  full.names  = TRUE,
  recursive   = FALSE
)

archivos_pro <- list.files(
  RUTA_PRO,
  pattern     = "\\.(csv|CSV|txt|TXT)$",
  full.names  = TRUE,
  recursive   = FALSE
)



cat("\n================ SABER 11 ================\n")

log_s11 <- lapply(
  archivos_s11,
  limpiar_archivo,
  ruta_salida_dir = RUTA_CLEAN_S11
)


cat("\n================ SABER PRO ================\n")

log_pro <- lapply(
  archivos_pro,
  limpiar_archivo,
  ruta_salida_dir = RUTA_CLEAN_PRO
)



todo_log <- c(
  log_s11,
  log_pro
)

todo_log <- Filter(
  Negate(is.null),
  todo_log
)

if (length(todo_log) > 0) {
  
  resumen <- rbindlist(
    lapply(
      todo_log,
      as.data.table
    )
  )
  
  cat("\n\n========== RESUMEN GLOBAL ==========\n")
  
  print(
    resumen[, .(
      archivo,
      ini,
      fin,
      eliminadas
    )]
  )
  
  cat(sprintf(
    "\nTotal filas eliminadas: %d\n",
    sum(resumen$eliminadas)
  ))
  
} else {
  
  cat(
    "\nNo se encontro ningun archivo para limpiar",
    "en las carpetas processed.\n"
  )
}


cat("\nProceso de limpieza finalizado.\n")
