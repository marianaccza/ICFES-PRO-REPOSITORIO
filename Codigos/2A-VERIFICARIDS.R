


source("Codigos/00_setup.R")

LARGO_MIN_CRUCE <- 15
LARGO_MAX_CRUCE <- 18

COL_ID <- "estu_consecutivo"




archivos <- list.files(CFG$rutas$raw_saber11, pattern = "\\.(txt|csv)$",
                       ignore.case = TRUE, full.names = TRUE, recursive = TRUE)

if (length(archivos) == 0)
  stop("No se encontraron archivos en ", CFG$rutas$raw_saber11)

log_msg("Verificando identificadores en ", length(archivos), " archivos de Saber 11")




detectar_sep_local <- function(path) {
  linea <- readLines(path, n = 1L, warn = FALSE, encoding = CFG$lectura$encoding)
  cand  <- unlist(CFG$lectura$separadores_candidatos)
  conteos <- vapply(cand, function(s)
    lengths(regmatches(linea, gregexpr(s, linea, fixed = TRUE))), numeric(1))
  cand[which.max(conteos)]
}

res <- rbindlist(lapply(archivos, function(f) {

  nom <- basename(f)
  log_msg("  leyendo ", nom)

  periodo <- regmatches(nom, regexpr("(20)[0-9]{2}[1-4]", nom))
  if (length(periodo) == 0) periodo <- NA_character_

  sep <- detectar_sep_local(f)

  dt <- tryCatch(
    fread(f, select = COL_ID, colClasses = "character", sep = sep,
          encoding = CFG$lectura$encoding, showProgress = FALSE),
    error = function(e) {
      log_msg("    ERROR en ", nom, ": ", e$message, nivel = "WARN")
      NULL
    }
  )
  if (is.null(dt)) return(NULL)

  setnames(dt, 1, "id")
  dt[trimws(id) == "", id := NA_character_]

  tab <- dt[, .N, by = .(largo = nchar(id))]
  tab[, `:=`(archivo = nom, periodo = periodo)][]
}), fill = TRUE)

if (nrow(res) == 0) stop("No se pudo leer la columna ", COL_ID)

setorder(res, periodo, largo)




matriz <- dcast(res[!is.na(largo)], periodo ~ largo, value.var = "N", fill = 0)


cat("REGISTROS POR LONGITUD DE IDENTIFICADOR (filas = periodo)\n")
print(matriz)




res[, en_rango := !is.na(largo) &
                  largo >= LARGO_MIN_CRUCE &
                  largo <= LARGO_MAX_CRUCE]

resumen <- res[, .(total          = sum(N),
                   en_rango       = sum(N[en_rango]),
                   fuera_de_rango = sum(N[!en_rango]),
                   id_faltante    = sum(N[is.na(largo)])),
               by = .(periodo, archivo)]

resumen[, pct_fuera := round(100 * fuera_de_rango / total, 2)]
setorder(resumen, periodo)

cat("RESUMEN POR PERIODO\n")
print(resumen)

tot      <- sum(resumen$total)
tot_fuera <- sum(resumen$fuera_de_rango)

cat("TOTAL registros Saber 11 : ", format(tot, big.mark = "."), "\n")
cat("Fuera del rango ", LARGO_MIN_CRUCE, "-", LARGO_MAX_CRUCE, "    : ",
    format(tot_fuera, big.mark = "."),
    sprintf("  (%.2f%%)\n", 100 * tot_fuera / tot))

if (tot_fuera == 0) {
  cat("\nTodos los identificadores caen en el rango del archivo de cruce.\n")
  cat("No se requiere tratamiento especial.\n")
} else {
  cat("\nPeriodos afectados:\n")
  print(resumen[fuera_de_rango > 0, .(periodo, total, fuera_de_rango, pct_fuera)])
  cat("\nEstos registros podrian no estar representados en la tabla puente.\n")
  cat("La verificacion definitiva es el bloque de cobertura de\n")
  cat("R/02_diagnostico_cruces.R, que se ejecuta cuando existan los consolidados.\n")
}




fwrite(resumen, file.path(CFG$rutas$reportes_diagnostico, "verificacion_ids_s11.csv"), bom = TRUE)
fwrite(matriz,  file.path(CFG$rutas$reportes_diagnostico, "verificacion_ids_s11_matriz.csv"), bom = TRUE)

log_msg("Verificacion terminada. Productos en ",
        normalizePath(CFG$rutas$reportes_diagnostico, mustWork = FALSE))
