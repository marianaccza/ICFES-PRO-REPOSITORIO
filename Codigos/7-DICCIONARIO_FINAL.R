
source("Codigos/00_setup.R")
suppressPackageStartupMessages(library(data.table))

if (!requireNamespace("openxlsx", quietly = TRUE)) {
  stop("Falta el paquete 'openxlsx'. Instálalo una sola vez con install.packages('openxlsx') y vuelve a ejecutar.")
}

RUTA_BASE <- file.path(CFG$rutas$output, "base_final.csv")
# Documentacion en la raiz del repositorio, no en la carpeta de reportes de cruce.
CARPETA_DOCUMENTACION <- file.path(getwd(), "Documentacion")
RUTA_CSV <- file.path(CARPETA_DOCUMENTACION, "diccionario_base_final.csv")
RUTA_XLSX <- file.path(CARPETA_DOCUMENTACION, "diccionario_base_final.xlsx")
RUTA_HOMOLOG <- file.path(CFG$rutas$tablas_apoyo, "homologacion_variables.csv")
RUTA_RANGOS <- file.path(CFG$rutas$tablas_apoyo, "rangos_validos.csv")

if (!file.exists(RUTA_BASE)) stop("No se encontro base_final.csv en: ", RUTA_BASE)
dir.create(CARPETA_DOCUMENTACION, recursive = TRUE, showWarnings = FALSE)

# Leer como texto evita convertir identificadores y codigos (y perder ceros iniciales).
leer_csv <- function(ruta) {
  if (!file.exists(ruta)) return(NULL)
  x <- fread(ruta, sep = "auto", colClasses = "character", encoding = "UTF-8",
             na.strings = c("", "NA"), strip.white = FALSE, showProgress = FALSE)
  setnames(x, trimws(sub("^\ufeff", "", names(x))))
  x
}

base <- leer_csv(RUTA_BASE)
if (is.null(base) || ncol(base) == 0L) stop("La base final esta vacia o no contiene columnas.")
hom <- leer_csv(RUTA_HOMOLOG)
rangos <- leer_csv(RUTA_RANGOS)

if (!is.null(hom)) {
  for (nm in intersect(c("prueba", "periodo", "nombre_unificado"), names(hom))) {
    set(hom, j = nm, value = trimws(hom[[nm]]))
  }
  if ("prueba" %in% names(hom)) hom[, prueba := toupper(prueba)]
}

columna_equivalente <- function(tabla, opciones) {
  if (is.null(tabla)) return(NA_character_)
  indice <- match(tolower(opciones), tolower(names(tabla)))
  indice <- indice[!is.na(indice)]
  if (length(indice)) names(tabla)[indice[1]] else NA_character_
}

col_r_var <- columna_equivalente(rangos, c("variable_final", "nombre_final", "variable"))
col_r_min <- columna_equivalente(rangos, c("minimo", "min", "mínimo"))
col_r_max <- columna_equivalente(rangos, c("maximo", "max", "máximo"))
col_r_per <- columna_equivalente(rangos, c("periodo", "anio", "año"))
col_r_pru <- columna_equivalente(rangos, c("prueba", "test"))

es_faltante <- function(x) is.na(x) | trimws(x) == ""
numero_formato <- function(x) format(x, big.mark = ".", decimal.mark = ",", trim = TRUE)

fuente_variable <- function(v) {
  if (v %in% c("id_estudiante_cruce", "rezago_anios", "rezago_periodos_indice",
               "rezago_implausible")) return("Derivada")
  if (v %in% c("estu_consecutivo_s11", "periodo_s11") ||
      grepl("_s11$", v, ignore.case = TRUE)) return("Saber 11")
  if (v %in% c("estu_consecutivo_pro", "periodo_pro") ||
      grepl("_pro$", v, ignore.case = TRUE)) return("Saber Pro")
  # Las columnas sin sufijo pueden proceder de una sola prueba.
  if (!is.null(hom) && all(c("prueba", "nombre_unificado") %in% names(hom))) {
    pruebas <- unique(hom[nombre_unificado == v & prueba %in% c("SABER11", "SABERPRO"), prueba])
    if (length(pruebas) == 1L) return(if (pruebas == "SABER11") "Saber 11" else "Saber Pro")
  }
  "Por verificar"
}

tipo_variable <- function(v, x) {
  if (v == "rezago_implausible") return("Lógica (TRUE/FALSE)")
  if (grepl("consecutivo|^id_estudiante_cruce$|^periodo_", v, ignore.case = TRUE)) {
    return("Identificador/código (texto)")
  }
  validos <- trimws(x[!es_faltante(x)])
  if (length(validos) == 0L) return("No determinable (100% faltante)")
  if (all(toupper(validos) %in% c("TRUE", "FALSE", "VERDADERO", "FALSO"))) return("Lógica")
  # Solo interpretamos números si todos los valores no vacíos siguen formato simple.
  numeros <- grepl("^[+-]?[0-9]+([.,][0-9]+)?$", validos)
  if (!all(numeros)) return("Texto/categórica")
  if (any(grepl("^0[0-9]+$", validos))) return("Código (texto; conservar ceros)")
  if (all(grepl("^[+-]?[0-9]+$", validos))) return("Numérica entera (inferida)")
  "Numérica decimal (inferida)"
}

transformaciones <- function(v) {
  if (v == "id_estudiante_cruce") return(paste(
    "ID de componente conexa del puente Saber 11-Pro; agrupa consecutivos vinculados;",
    "se selecciona una observación final por ID."))
  if (v == "rezago_anios") return("Año de periodo_pro menos año de periodo_s11.")
  if (v == "rezago_periodos_indice") return(paste(
    "Índice de periodo Pro menos índice de periodo S11;",
    "índice = año*100 + aplicación extraída del código."))
  if (v == "rezago_implausible") return("TRUE cuando rezago_anios es menor que 3 o mayor que 12; los casos se marcan, no se eliminan.")
  if (v == "estu_consecutivo_s11") return("Renombrado desde estu_consecutivo; espacios exteriores eliminados; unión mediante archivo puente.")
  if (v == "estu_consecutivo_pro") return("Renombrado desde estu_consecutivo; espacios exteriores eliminados; unión mediante archivo puente.")
  if (v == "periodo_s11") return("Renombrado desde periodo; selección del Saber 11 más reciente disponible por persona.")
  if (v == "periodo_pro") return("Renombrado desde periodo; selección del primer Saber Pro estrictamente posterior al Saber 11 elegido.")
  if (grepl("_s11$", v, ignore.case = TRUE)) return(paste(
    "Procede de Saber 11; posible homologación previa en los microdatos limpios;",
    "sufijo _S11 añadido cuando existía una columna homónima en Pro."))
  if (grepl("_pro$", v, ignore.case = TRUE)) return(paste(
    "Procede de Saber Pro; posible homologación previa en los microdatos limpios;",
    "sufijo _Pro añadido cuando existía una columna homónima en S11."))
  "Campo de microdatos limpios; consultar homologacion_variables.csv y scripts de limpieza para transformaciones previas."
}

metadatos_rango <- function(v, fuente) {
  if (is.null(rangos) || is.na(col_r_var) || is.na(col_r_min) || is.na(col_r_max)) return(NA_character_)
  sub <- rangos[trimws(get(col_r_var)) == v]
  if (nrow(sub) == 0L) return(NA_character_)
  if (!is.na(col_r_pru)) {
    esperado <- if (fuente == "Saber 11") "SABER11" else if (fuente == "Saber Pro") "SABERPRO" else NA_character_
    if (!is.na(esperado)) {
      p <- toupper(trimws(sub[[col_r_pru]]))
      sub <- sub[is.na(p) | p == "" | p == esperado]
    }
  }
  if (nrow(sub) == 0L) return(NA_character_)
  txt <- paste0("[", sub[[col_r_min]], ", ", sub[[col_r_max]], "]")
  if (!is.na(col_r_per)) {
    p <- trimws(sub[[col_r_per]])
    txt <- ifelse(!is.na(p) & nzchar(p), paste0(p, ": ", txt), paste0("global: ", txt))
  }
  paste(unique(txt), collapse = " | ")
}

# No etiquetar como 'válidas' categorías que solo se observaron en el CSV.
resumir_valores <- function(v, x, tipo, fuente) {
  if (v == "rezago_anios") return("Años (diferencia entera entre años calendario)")
  if (v == "rezago_periodos_indice") return("Diferencia de índices año*100 + aplicación; no equivale a meses")
  if (v == "rezago_implausible") return("TRUE / FALSE")
  regla <- metadatos_rango(v, fuente)
  if (!is.na(regla)) return(paste0("Rangos configurados: ", regla))
  if (grepl("Identificador|Código", tipo)) return("Código/identificador; no aplica unidad de medida")
  vals <- x[!es_faltante(x)]
  unicos <- unique(trimws(vals))
  if (!length(unicos)) return("No determinable: todos los registros son faltantes")
  if (grepl("Texto|categórica|Lógica", tipo)) {
    if (length(unicos) <= 15L) return(paste0("Categorías observadas (no necesariamente válidas): ", paste(sort(unicos), collapse = " | ")))
    return(paste0(length(unicos), " categorías observadas; catálogo válido no disponible (consultar fuente)"))
  }
  "Unidad y rango válido no documentados; consultar ficha técnica de la variable"
}

observacion_variable <- function(v, fuente, tipo, falt, x) {
  obs <- character()
  if (fuente == "Por verificar") obs <- c(obs, "Origen no verificable de forma automática; revisar homologación y script de limpieza")
  if (grepl("inferida|No determinable", tipo)) obs <- c(obs, "Tipo inferido de los valores almacenados; verificar contra documentación ICFES")
  if (v == "id_estudiante_cruce") obs <- c(obs, "Identificador técnico de vinculación, no documento de identidad; no identifica personas fuera de este cruce")
  if (v %in% c("estu_consecutivo_s11", "estu_consecutivo_pro")) obs <- c(obs, "Conservar como texto; tratar como llave, no como variable cuantitativa")
  if (v %in% c("periodo_s11", "periodo_pro")) obs <- c(obs, "Código de periodo, no fecha exacta")
  if (v == "rezago_implausible") obs <- c(obs, "Umbrales operativos del script (3 a 12 años), no validación automática de autenticidad")
  if (v == "rezago_periodos_indice") obs <- c(obs, "La diferencia de índices no representa tiempo continuo")
  if (grepl("_s11$", v, ignore.case = TRUE) && fuente == "Saber 11") obs <- c(obs, "Seleccionada del Saber 11 más reciente por persona")
  if (grepl("_pro$", v, ignore.case = TRUE) && fuente == "Saber Pro") obs <- c(obs, "Seleccionada del primer Saber Pro posterior por persona")
  if (falt > 0) obs <- c(obs, "Puede incluir valores no preguntados en ciertas cohortes y no respuesta; el porcentaje no los diferencia")
  if (!length(obs)) obs <- "Revisar definiciones originales ICFES y reglas de homologación antes del análisis"
  paste(unique(obs), collapse = "; ")
}

cat("Leyendo diccionario de ", numero_formato(nrow(base)), " registros y ", ncol(base), " variables...\n", sep = "")

filas <- lapply(seq_along(base), function(i) {
  v <- names(base)[i]
  x <- base[[i]]
  falt <- es_faltante(x)
  origen <- fuente_variable(v)
  tipo <- tipo_variable(v, x)
  data.table(
    nombre_variable = v,
    fuente = origen,
    tipo = tipo,
    unidad_o_categorias_validas = resumir_valores(v, x, tipo, origen),
    porcentaje_faltantes = round(100 * mean(falt), 3),
    transformaciones_aplicadas = transformaciones(v),
    observaciones_de_uso = observacion_variable(v, origen, tipo, sum(falt), x)
  )
})

diccionario <- rbindlist(filas, use.names = TRUE)
stopifnot(nrow(diccionario) == ncol(base), !anyDuplicated(diccionario$nombre_variable))

# CSV amigable para Excel en configuración regional colombiana.
fwrite(diccionario, RUTA_CSV, sep = ";", dec = ",", bom = TRUE,
       na = "", quote = TRUE)

libro <- openxlsx::createWorkbook()
openxlsx::addWorksheet(libro, "Diccionario", gridLines = FALSE)
openxlsx::writeData(libro, "Diccionario", diccionario, withFilter = TRUE)
openxlsx::freezePane(libro, "Diccionario", firstRow = TRUE, firstCol = TRUE)
openxlsx::setColWidths(libro, "Diccionario", cols = 1:7,
                       widths = c(29, 16, 26, 72, 21, 83, 86))
openxlsx::addStyle(libro, "Diccionario",
                   style = openxlsx::createStyle(fgFill = "#17365D", fontColour = "#FFFFFF",
                                                  textDecoration = "bold", halign = "center", valign = "center"),
                   rows = 1, cols = 1:7, gridExpand = TRUE)
openxlsx::addStyle(libro, "Diccionario",
                   style = openxlsx::createStyle(wrapText = TRUE, valign = "top"),
                   rows = 2:(nrow(diccionario) + 1L), cols = 1:7, gridExpand = TRUE,
                   stack = TRUE)
openxlsx::addStyle(libro, "Diccionario", style = openxlsx::createStyle(numFmt = "0.000"),
                   rows = 2:(nrow(diccionario) + 1L), cols = 5, gridExpand = TRUE, stack = TRUE)
openxlsx::setRowHeights(libro, "Diccionario", rows = 1, heights = 32)
openxlsx::setRowHeights(libro, "Diccionario", rows = 2:(nrow(diccionario) + 1L), heights = 44)

openxlsx::addWorksheet(libro, "Notas metodologicas", gridLines = FALSE)
notas <- data.frame(
  aspecto = c("Archivo fuente", "Número de registros", "Número de variables", "Faltantes",
              "Categorías observadas", "Rangos configurados", "Tipos", "Transformaciones",
              "Origen 'Por verificar'", "Regla de emparejamiento", "Precaución de uso"),
  explicacion = c(
    RUTA_BASE, as.character(nrow(base)), as.character(ncol(base)),
    "Porcentaje sobre todas las filas: celdas NA, vacías o con solo espacios.",
    "Las categorías listadas provienen de la base; NO constituyen por sí mismas un catálogo normativo.",
    "Cuando se dispone de rangos_validos.csv, se incluyen sus intervalos; no se validan exhaustivamente los datos aquí.",
    "Inferidos de texto almacenado; no sustituyen el tipo oficial del ICFES.",
    "Se describen las conocidas del script de cruce. Para limpieza previa consultar otros scripts.",
    "No se atribuye Saber 11 ni Saber Pro sin evidencia clara.",
    "Saber 11 más reciente por persona y primer Saber Pro estrictamente posterior.",
    "No interpretar ausencia como no respuesta sin analizar disponibilidad de la pregunta por periodo."
  ), stringsAsFactors = FALSE
)
openxlsx::writeData(libro, "Notas metodologicas", notas, withFilter = TRUE)
openxlsx::setColWidths(libro, "Notas metodologicas", cols = 1:2, widths = c(30, 115))
openxlsx::freezePane(libro, "Notas metodologicas", firstRow = TRUE)
openxlsx::addStyle(libro, "Notas metodologicas",
                   style = openxlsx::createStyle(fgFill = "#17365D", fontColour = "#FFFFFF", textDecoration = "bold"),
                   rows = 1, cols = 1:2, gridExpand = TRUE)
openxlsx::addStyle(libro, "Notas metodologicas", style = openxlsx::createStyle(wrapText = TRUE, valign = "top"),
                   rows = 2:(nrow(notas) + 1L), cols = 1:2, gridExpand = TRUE)
openxlsx::setRowHeights(libro, "Notas metodologicas", rows = 2:(nrow(notas) + 1L), heights = 35)

openxlsx::saveWorkbook(libro, RUTA_XLSX, overwrite = TRUE)
cat("\nDICCIONARIO FINAL GENERADO CORRECTAMENTE\n")
cat("Variables documentadas: ", nrow(diccionario), "\n", sep = "")
cat("CSV:   ", RUTA_CSV, "\n", sep = "")
cat("Excel: ", RUTA_XLSX, "\n", sep = "")
cat("Ningún archivo fuente fue modificado.\n")
