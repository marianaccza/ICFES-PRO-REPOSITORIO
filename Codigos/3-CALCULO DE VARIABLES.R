source("Codigos/00_setup.R")

library(readr)
library(dplyr)



archivos <- list(
  "20141" = "Examen_Saber_11_20141.txt",
  "20142" = "Examen_Saber_11_20142.txt",
  "20151" = "Examen_Saber_11_20151.txt",
  "20152" = "Examen_Saber_11_20152.txt"
)

carpeta_salida <- CFG$rutas$interim_saber11
if (!dir.exists(carpeta_salida)) dir.create(carpeta_salida, recursive = TRUE)

get_cols <- function(df) {
  if ("recaf_punt_lectura_critica" %in% names(df)) {
    list(lectura = "recaf_punt_lectura_critica", mate = "recaf_punt_matematicas",
         sociales = "recaf_punt_sociales_ciudadanas", naturales = "recaf_punt_c_naturales",
         ingles = "recaf_punt_ingles")
  } else {
    list(lectura = "punt_lectura_critica", mate = "punt_matematicas",
         sociales = "punt_sociales_ciudadanas", naturales = "punt_c_naturales",
         ingles = "punt_ingles")
  }
}

nivel_lectura     <- function(x) case_when(is.na(x)~NA_real_, x<=35~1, x<=50~2, x<=65~3, TRUE~4)
nivel_matematicas <- function(x) case_when(is.na(x)~NA_real_, x<=35~1, x<=50~2, x<=70~3, TRUE~4)
nivel_naturales   <- function(x) case_when(is.na(x)~NA_real_, x<=40~1, x<=55~2, x<=70~3, TRUE~4)
nivel_sociales    <- function(x) case_when(is.na(x)~NA_real_, x<=40~1, x<=55~2, x<=70~3, TRUE~4)

calcular_percentil <- function(x) {
  n <- sum(!is.na(x))
  rank(x, ties.method = "max", na.last = "keep") / n * 100
}

procesar_periodo <- function(periodo, ruta) {
  cat("Procesando Saber 11 periodo", periodo, "...\n")
  df <- read_delim(ruta, delim = ";", col_types = cols(.default = "c"), show_col_types = FALSE)
  cols <- get_cols(df)
  for (col in unlist(cols)) df[[col]] <- as.numeric(df[[col]])
  
  df <- df %>% mutate(
    puntaje_punt_global_s11 = round(
      (3 * (.data[[cols$lectura]] + .data[[cols$mate]] +
              .data[[cols$sociales]] + .data[[cols$naturales]]) +
         .data[[cols$ingles]]) / 13 * 5
    ),
    desempeno_desemp_lectura_critica_s11     = nivel_lectura(.data[[cols$lectura]]),
    desempeno_desemp_matematicas_s11         = nivel_matematicas(.data[[cols$mate]]),
    desempeno_desemp_c_naturales_s11         = nivel_naturales(.data[[cols$naturales]]),
    desempeno_desemp_sociales_ciudadanas_s11 = nivel_sociales(.data[[cols$sociales]]),
    percentil_percentil_lectura_critica_s11     = round(calcular_percentil(.data[[cols$lectura]])),
    percentil_percentil_matematicas_s11         = round(calcular_percentil(.data[[cols$mate]])),
    percentil_percentil_c_naturales_s11         = round(calcular_percentil(.data[[cols$naturales]])),
    percentil_percentil_sociales_ciudadanas_s11 = round(calcular_percentil(.data[[cols$sociales]])),
    percentil_percentil_ingles_s11              = round(calcular_percentil(.data[[cols$ingles]])),
    percentil_percentil_global_s11              = round(calcular_percentil(puntaje_punt_global_s11))
  )
  df
}

resultados <- list()
for (periodo in names(archivos)) {
  ruta <- file.path(CFG$rutas$raw_saber11, archivos[[periodo]])
  if (file.exists(ruta)) {
    df_periodo <- procesar_periodo(periodo, ruta)
    resultados[[periodo]] <- df_periodo
    salida <- file.path(carpeta_salida, paste0("Saber11_", periodo, "_procesado.csv"))
    write_delim(df_periodo, salida, delim = ";")
    cat("  ->", nrow(df_periodo), "filas guardadas en", salida, "\n")
  } else {
    cat("  -> Archivo de", periodo, "no encontrado, se omite.\n")
  }
}

if (length(resultados) > 0) {
  base_completa <- bind_rows(lapply(resultados, function(df) {
    df %>% mutate(across(everything(), as.character))
  }))
  write_delim(base_completa, file.path(carpeta_salida, "Saber11_2014_2015_completo.csv"), delim = ";")
  cat("\nSaber 11 combinado guardado. (", nrow(base_completa), "filas)\n")
}





archivos_pro <- list(
  "2014" = "Examen_Saber_Pro_Genericas_2014.txt",
  "2015" = "Examen_Saber_Pro_Genericas_2015.txt",
  "2016" = "Examen_Saber_Pro_Genericas_2016.txt",
  "2017" = "Examen_Saber_Pro_Genericas_2017.txt",
  "2018" = "Examen_Saber_Pro_Genericas_2018.txt",
  "2021" = "Examen_Saber_Pro_Genericas_2021.txt"
)


carpeta_salida_pro <- CFG$rutas$interim_saberpro
if (!dir.exists(carpeta_salida_pro)) dir.create(carpeta_salida_pro, recursive = TRUE)

col_lc  <- "mod_lectura_critica_punt"
col_rq  <- "mod_razona_cuantitat_punt"
col_cc  <- "mod_competen_ciudada_punt"
col_ce  <- "mod_comuni_escrita_punt"
col_ing <- "mod_ingles_punt"


candidatos_col_periodo <- c("periodo", "estu_periodo", "PERIODO", "Periodo")

detectar_col_periodo <- function(df) {
  encontrada <- candidatos_col_periodo[candidatos_col_periodo %in% names(df)]
  if (length(encontrada) == 0) {
    stop("No se encontro una columna de PERIODO en el archivo. Se buscaron: ",
         paste(candidatos_col_periodo, collapse = ", "),
         ". Agrega el nombre correcto de la columna a 'candidatos_col_periodo'.")
  }
  encontrada[1]
}


nivel_comuni_escrita   <- function(x) case_when(is.na(x)~NA_real_, x<=114~1, x<=148~2, x<=182~3, TRUE~4)
nivel_razona_cuantitat <- function(x) case_when(is.na(x)~NA_real_, x<=125~1, x<=153~2, x<=201~3, TRUE~4)
nivel_lectura_critica  <- function(x) case_when(is.na(x)~NA_real_, x<=124~1, x<=156~2, x<=198~3, TRUE~4)
nivel_competen_ciudada <- function(x) case_when(is.na(x)~NA_real_, x<=125~1, x<=156~2, x<=198~3, TRUE~4)


calcular_pnal_periodo <- function(x, periodo) {
  result <- rep(NA_real_, length(x))
  grupos <- unique(periodo[!is.na(periodo) & !is.na(x)])
  for (p in grupos) {
    idx <- which(periodo == p & !is.na(x))
    n   <- length(idx)
    if (n > 0) result[idx] <- round(rank(x[idx], ties.method = "max") / n * 100)
  }
  result
}


calcular_pnbc_periodo <- function(x, nucleo, periodo) {
  result <- rep(NA_real_, length(x))
  grupo  <- interaction(periodo, nucleo, drop = TRUE)
  validos <- !is.na(x) & !is.na(periodo) & !is.na(nucleo)
  for (g in unique(grupo[validos])) {
    idx <- which(grupo == g & !is.na(x))
    n   <- length(idx)
    if (n > 0) result[idx] <- round(rank(x[idx], ties.method = "max") / n * 100)
  }
  result
}

procesar_pro <- function(año, ruta) {
  cat("Procesando Saber Pro", año, "...\n")
  df <- read_delim(ruta, delim = ";", col_types = cols(.default = "c"), show_col_types = FALSE)
  
  for (col in c(col_lc, col_rq, col_cc, col_ce, col_ing)) {
    df[[col]] <- as.numeric(df[[col]])
    df[[col]][df[[col]] < 0 | df[[col]] > 300] <- NA
  }
  
  col_periodo <- detectar_col_periodo(df)
  periodo     <- df[[col_periodo]]
  
  lc     <- df[[col_lc]]
  rq     <- df[[col_rq]]
  cc     <- df[[col_cc]]
  ce     <- df[[col_ce]]
  ing    <- df[[col_ing]]
  nucleo <- df$estu_nucleo_pregrado
  
  
  if (año %in% c("2014", "2015")) {
    pg <- round(rowMeans(cbind(lc, rq, cc, ce, ing), na.rm = FALSE))
  } else {
    pg <- as.numeric(df$punt_global)
  }
  
  df <- df %>% mutate(
    puntaje_punt_global_pro = pg,
    
    
    desempeno_mod_comuni_escrita_desem_pro     = nivel_comuni_escrita(ce),
    desempeno_mod_razona_cuantitat_desem_pro   = nivel_razona_cuantitat(rq),
    desempeno_mod_lectura_critica_desem_pro    = nivel_lectura_critica(lc),
    desempeno_mod_competen_ciudada_desem_pro   = nivel_competen_ciudada(cc),
    
    
    percentil_mod_competen_ciudada_pnal_pro    = calcular_pnal_periodo(cc,  periodo),
    percentil_mod_comuni_escrita_pnal_pro      = calcular_pnal_periodo(ce,  periodo),
    percentil_mod_ingles_pnal_pro              = calcular_pnal_periodo(ing, periodo),
    percentil_mod_lectura_critica_pnal_pro     = calcular_pnal_periodo(lc,  periodo),
    percentil_mod_razona_cuantitativo_pnal_pro = calcular_pnal_periodo(rq,  periodo),
    percentil_percentil_global_pro             = calcular_pnal_periodo(pg,  periodo),
    
    
    percentil_mod_competen_ciudada_pnbc_pro    = calcular_pnbc_periodo(cc,  nucleo, periodo),
    percentil_mod_comuni_escrita_pnbc_pro      = calcular_pnbc_periodo(ce,  nucleo, periodo),
    percentil_mod_ingles_pnbc_pro              = calcular_pnbc_periodo(ing, nucleo, periodo),
    percentil_mod_lectura_critica_pnbc_pro     = calcular_pnbc_periodo(lc,  nucleo, periodo),
    percentil_mod_razona_cuantitativo_pnbc_pro = calcular_pnbc_periodo(rq,  nucleo, periodo),
    percentil_percentil_nbc_pro                = calcular_pnbc_periodo(pg,  nucleo, periodo)
  )
  
  df
}


resultados_pro <- list()
for (año in names(archivos_pro)) {
  ruta <- file.path(CFG$rutas$raw_saberpro, archivos_pro[[año]])
  if (file.exists(ruta)) {
    df_año <- procesar_pro(año, ruta)
    resultados_pro[[año]] <- df_año
    salida <- file.path(carpeta_salida_pro, paste0("SaberPro_", año, "_procesado.csv"))
    write_delim(df_año, salida, delim = ";")
    cat("  ->", nrow(df_año), "filas guardadas en", salida, "\n")
  } else {
    cat("  -> Archivo de", año, "no encontrado, se omite.\n")
  }
}

if (length(resultados_pro) > 0) {
  base_completa_pro <- bind_rows(lapply(resultados_pro, function(df) {
    df %>% mutate(across(everything(), as.character))
  }))
  write_delim(base_completa_pro,
              file.path(carpeta_salida_pro, "SaberPro_2014_2018_2021_completo.csv"),
              delim = ";")
  cat("\nSaber Pro combinado guardado. (", nrow(base_completa_pro), "filas)\n")
}
