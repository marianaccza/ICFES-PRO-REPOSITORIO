if (!requireNamespace("pagedown", quietly = TRUE)) {
  message("Instalando paquete pagedown para exportar el reporte a PDF...")
  utils::install.packages("pagedown", repos = "https://cloud.r-project.org")
}
if (!requireNamespace("pagedown", quietly = TRUE)) {
  stop("No se pudo instalar pagedown. Revisa la conexion a Internet y los permisos de R.", call. = FALSE)
}

if (!file.exists("config.yml")) stop("Ejecuta desde la raiz del proyecto (.Rproj): falta config.yml.")
if (!exists("CFG") || is.null(CFG$rutas$auditoria)) source("Codigos/00_setup.R")
if (!requireNamespace("data.table", quietly = TRUE)) {
  stop("Instala el paquete data.table: install.packages('data.table')")
}

CARPETA_AUDITORIA_8 <- CFG$rutas$auditoria
CARPETA_DOC_8 <- if (!is.null(CFG$rutas$docs) && nzchar(CFG$rutas$docs)) {
  CFG$rutas$docs
} else file.path(getwd(), "Documentacion")
dir.create(CARPETA_DOC_8, recursive = TRUE, showWarnings = FALSE)
SALIDA_HTML_8 <- file.path(CARPETA_DOC_8, "reporte_validacion_final.html")
SALIDA_PDF_8 <- file.path(CARPETA_DOC_8, "reporte_validacion_final.pdf")

archivos_8 <- c(
  resumen = "01_resumen_base_final.csv",
  matriz_long = "02_matriz_cobertura_cohortes_long.csv",
  matriz_wide = "03_matriz_cobertura_cohortes.csv",
  tasas = "04_tasas_vinculacion_cohorte.csv",
  regimenes = "05_lectura_tres_regimenes.csv",
  rezago = "06_distribucion_rezago.csv",
  resumen_rezago = "07_resumen_rezago.csv",
  faltantes = "08_faltantes_por_variable.csv",
  rangos = "09_auditoria_rangos.csv",
  controles = "10_control_unicidad_temporal.csv"
)

faltan_8 <- archivos_8[!file.exists(file.path(CARPETA_AUDITORIA_8, archivos_8))]
if (length(faltan_8)) {
  stop("Faltan los CSV de auditoria del codigo 6 en ", CARPETA_AUDITORIA_8,
       ":\n- ", paste(faltan_8, collapse = "\n- "),
       "\nEjecuta primero 6-CRUCE_FINAL_TODOS_S11_PRO_CON_AUDITORIA.R")
}

leer_8 <- function(nombre) {
  x <- data.table::fread(file.path(CARPETA_AUDITORIA_8, archivos_8[[nombre]]),
                         sep = "auto", encoding = "UTF-8", colClasses = "character",
                         na.strings = c("", "NA"), showProgress = FALSE,
                         check.names = FALSE)
  data.table::setnames(x, sub("^\\ufeff", "", trimws(names(x))))
  x
}
datos_8 <- lapply(names(archivos_8), leer_8)
names(datos_8) <- names(archivos_8)

esc_8 <- function(x) {
  x <- as.character(x)
  x[is.na(x)] <- "—"
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  x <- gsub(">", "&gt;", x, fixed = TRUE)
  x <- gsub('"', "&quot;", x, fixed = TRUE)
  x
}
num_8 <- function(x) suppressWarnings(as.numeric(gsub(",", ".", as.character(x), fixed = TRUE)))
fmt_8 <- function(x, digitos = 0) {
  if (length(x) == 0 || is.na(x) || !is.finite(x)) return("No disponible")
  formatC(x, format = "f", digits = digitos, big.mark = ".", decimal.mark = ",")
}
valor_8 <- function(nombre_tabla, indicador_buscado) {
  dt <- datos_8[[nombre_tabla]]
  if (!all(c("indicador", "valor") %in% names(dt))) {
    stop("La auditoria '", nombre_tabla, "' no contiene las columnas indicador y valor.", call. = FALSE)
  }
  # Usar vectores extraidos de la tabla evita que data.table confunda el
  # argumento de la funcion con la columna homonima 'indicador'.
  claves <- trimws(as.character(dt[["indicador"]]))
  posiciones <- which(!is.na(claves) & claves == indicador_buscado)
  if (length(posiciones) != 1L) {
    stop("Se esperaba exactamente una fila para '", indicador_buscado,
         "' en la auditoria '", nombre_tabla, "'; se encontraron ",
         length(posiciones), ". Revisa el CSV del codigo 6.", call. = FALSE)
  }
  valor <- num_8(dt[["valor"]][posiciones])
  if (length(valor) != 1L || !is.finite(valor)) {
    stop("La auditoria '", nombre_tabla, "' tiene un valor invalido para '",
         indicador_buscado, "'.", call. = FALSE)
  }
  valor
}

# ---------------------------------------------------------------------------
# POBLACION DE INTERES: base final con bandera FALSE y rezago de 3 a 12 anos.
# Se utilizan cuatro columnas solamente; el CSV completo se conserva intacto.
# La base es necesaria para calcular la MATRIZ filtrada (los CSV originales
# del codigo 6 agregan ambos grupos y no permiten reconstruirla).
# ---------------------------------------------------------------------------
MIN_REZAGO_8 <- 3L
MAX_REZAGO_8 <- 12L
RUTA_BASE_8 <- file.path(CFG$rutas$output, "base_final.csv")
if (!file.exists(RUTA_BASE_8)) {
  stop("No se encuentra la base final en: ", RUTA_BASE_8,
       ". Ejecuta antes el codigo 6 (o el CODIGO_MAESTRO.R). ",
       "Las auditorias agregadas no permiten calcular la cobertura del grupo FALSE.",
       call. = FALSE)
}

columnas_necesarias_8 <- c("rezago_implausible", "rezago_anios", "periodo_s11", "periodo_pro")
encabezados_base_8 <- names(data.table::fread(
  RUTA_BASE_8, nrows = 0L, sep = "auto", encoding = "UTF-8",
  check.names = FALSE, showProgress = FALSE
))
encabezados_base_8 <- sub("^\\ufeff", "", trimws(encabezados_base_8))
no_existen_8 <- setdiff(columnas_necesarias_8, encabezados_base_8)
if (length(no_existen_8)) {
  stop("Faltan columnas en base_final.csv: ", paste(no_existen_8, collapse = ", "), call. = FALSE)
}

# Leer como texto preserva los codigos de periodo y evita transformaciones de
# la marca logica. Soporta el CSV con separador ';' y decimal ','.
subbase_8 <- data.table::fread(
  RUTA_BASE_8, sep = "auto", select = columnas_necesarias_8,
  colClasses = "character", encoding = "UTF-8", showProgress = FALSE,
  check.names = FALSE, na.strings = c("", "NA")
)
data.table::setnames(subbase_8, sub("^\\ufeff", "", trimws(names(subbase_8))))

marca_8 <- tolower(trimws(subbase_8$rezago_implausible))
bandera_8 <- rep(NA, length(marca_8))
bandera_8[marca_8 %in% c("false", "f", "0")] <- FALSE
bandera_8[marca_8 %in% c("true", "t", "1")] <- TRUE
rezago_num_8 <- num_8(subbase_8$rezago_anios)
plazo_valido_8 <- is.finite(rezago_num_8) &
  rezago_num_8 >= MIN_REZAGO_8 & rezago_num_8 <= MAX_REZAGO_8

# Cuando la marca y el valor numerico discrepan se detiene el reporte;
# no se presenta una poblacion equivocada como "cumple".
inconsistente_8 <- (!is.na(bandera_8) & bandera_8 & plazo_valido_8) |
  (!is.na(bandera_8) & !bandera_8 & is.finite(rezago_num_8) & !plazo_valido_8)
if (any(inconsistente_8)) {
  stop("Se detectaron ", sum(inconsistente_8),
       " filas en las que rezago_implausible contradice rezago_anios. ",
       "Revisa la base y ejecuta de nuevo el codigo 6.", call. = FALSE)
}

subbase_8[, `:=`(
  rezago_anios_num = rezago_num_8,
  rezago_implausible_log = bandera_8,
  es_plausible = !is.na(bandera_8) & !bandera_8 & plazo_valido_8,
  es_implausible = !is.na(bandera_8) & bandera_8,
  anio_s11 = suppressWarnings(as.integer(substr(gsub("[^0-9]", "", periodo_s11), 1, 4))),
  anio_pro = suppressWarnings(as.integer(substr(gsub("[^0-9]", "", periodo_pro), 1, 4)))
)]
subbase_8[, grupo_rezago := data.table::fifelse(
  es_plausible, "Cumple: FALSE (3-12 anos)",
  data.table::fifelse(es_implausible, "No cumple: TRUE", "Sin rezago evaluable")
)]

n_todos_8 <- nrow(subbase_8)
n_plausibles_8 <- sum(subbase_8$es_plausible)
n_implausibles_8 <- sum(subbase_8$es_implausible)
n_sin_evaluacion_8 <- n_todos_8 - n_plausibles_8 - n_implausibles_8
porcentaje_8 <- function(n, denom) if (denom > 0) 100 * n / denom else NA_real_

# Impedir que se mezclen auditorias de una ejecucion con una base anterior.
n_auditoria_8 <- valor_8("resumen", "numero_registros")
marcados_auditoria_8 <- valor_8("resumen", "casos_rezago_implausible_marcados")
if (!is.finite(n_auditoria_8) || n_todos_8 != n_auditoria_8 ||
    !is.finite(marcados_auditoria_8) || n_implausibles_8 != marcados_auditoria_8) {
  stop("La base_final.csv no coincide con los CSV de auditoria del codigo 6: ",
       "registros base=", n_todos_8, ", auditoria=", n_auditoria_8,
       "; rezagos TRUE base=", n_implausibles_8,
       ", auditoria=", marcados_auditoria_8,
       ". Ejecuta nuevamente el codigo 6 antes del reporte.", call. = FALSE)
}
cat("[OK] Consistencia base/auditoria: ", n_todos_8, " registros y ",
    n_implausibles_8, " rezagos implausibles (TRUE) verificados.\n", sep = "")

resumen_grupos_8 <- data.table::data.table(
  grupo = c("Todos los registros (referencia)",
            "CUMPLEN: rezago_implausible = FALSE y 3 a 12 anos",
            "NO CUMPLEN: rezago_implausible = TRUE",
            "Sin rezago evaluable (no incluidos en el grupo principal)"),
  estudiantes = c(n_todos_8, n_plausibles_8, n_implausibles_8, n_sin_evaluacion_8),
  porcentaje_total = if (n_todos_8 > 0L) round(
    100 * c(n_todos_8, n_plausibles_8, n_implausibles_8, n_sin_evaluacion_8) / n_todos_8,
    3
  ) else rep(NA_real_, 4L)
)

# Distribucion numerica para los tres grupos y estadisticos de la poblacion
# prioritaria; la distribucion global ya aparece en el reporte del codigo 6.
distrib_grupos_8 <- subbase_8[is.finite(rezago_anios_num),
                              .(estudiantes = .N), by = .(grupo = grupo_rezago, rezago_anios = rezago_anios_num)
][order(grupo, rezago_anios)]

resumen_stats_8 <- function(dt, etiqueta) {
  x <- dt$rezago_anios_num[is.finite(dt$rezago_anios_num)]
  data.table::data.table(
    grupo = etiqueta,
    n = length(x),
    minimo = if (length(x)) min(x) else NA_real_,
    p25 = if (length(x)) unname(as.numeric(stats::quantile(x, 0.25))) else NA_real_,
    mediana = if (length(x)) stats::median(x) else NA_real_,
    promedio = if (length(x)) round(mean(x), 3) else NA_real_,
    p75 = if (length(x)) unname(as.numeric(stats::quantile(x, 0.75))) else NA_real_,
    maximo = if (length(x)) max(x) else NA_real_
  )
}
stats_grupos_8 <- data.table::rbindlist(list(
  resumen_stats_8(subbase_8, "Todos los registros"),
  resumen_stats_8(subbase_8[es_plausible == TRUE], "Cumplen: FALSE (3-12 anos)"),
  resumen_stats_8(subbase_8[es_implausible == TRUE], "No cumplen: TRUE")
), use.names = TRUE)

# Cohortes de la poblacion con rezago plausible (no todos los vinculados).
cobertura_plausible_8 <- subbase_8[
  es_plausible == TRUE & !is.na(anio_s11) & !is.na(anio_pro),
  .(estudiantes_emparejados = .N), by = .(anio_s11, anio_pro)
][order(anio_s11, anio_pro)]

contar_por_cohorte_8 <- function(dt, nom) {
  x <- dt[!is.na(anio_s11), .(valor = .N), by = anio_s11]
  data.table::setnames(x, "valor", nom)
  x
}
tasas_plausible_8 <- Reduce(function(x,y) merge(x,y, by="anio_s11", all=TRUE), list(
  contar_por_cohorte_8(subbase_8, "todos_emparejados"),
  contar_por_cohorte_8(subbase_8[es_plausible == TRUE], "cumplen_false"),
  contar_por_cohorte_8(subbase_8[es_implausible == TRUE], "no_cumplen_true")
))
for (cn in c("todos_emparejados", "cumplen_false", "no_cumplen_true")) {
  data.table::set(tasas_plausible_8, which(is.na(tasas_plausible_8[[cn]])), cn, 0L)
}
tasas_plausible_8[, pct_cumplen_de_emparejados := round(
  100 * cumplen_false / pmax(1, todos_emparejados), 3
)]
if (all(c("anio_s11", "registros_s11_fuente", "registros_s11_en_puente") %in% names(datos_8$tasas))) {
  referencia_8 <- data.table::copy(datos_8$tasas[, .(
    anio_s11 = num_8(anio_s11),
    registros_s11_fuente = num_8(registros_s11_fuente),
    registros_s11_en_puente = num_8(registros_s11_en_puente)
  )])
  tasas_plausible_8 <- merge(tasas_plausible_8, referencia_8, by = "anio_s11", all.x = TRUE)
  tasas_plausible_8[, pct_cumplen_sobre_fuente := round(
    ifelse(registros_s11_fuente > 0, 100 * cumplen_false / registros_s11_fuente, NA_real_), 3
  )]
  tasas_plausible_8[, pct_cumplen_sobre_puente := round(
    ifelse(registros_s11_en_puente > 0, 100 * cumplen_false / registros_s11_en_puente, NA_real_), 3
  )]
}
data.table::setorder(tasas_plausible_8, anio_s11)
filas_sin_cohorte_8 <- n_plausibles_8 - sum(cobertura_plausible_8$estudiantes_emparejados)
if (filas_sin_cohorte_8 > 0L) {
  warning("Hay ", filas_sin_cohorte_8,
          " registros plausibles sin ambos anos de cohorte; no aparecen en la matriz filtrada.")
}

# Resultados adicionales agregados y reproducibles (no contienen datos personales).
# El codigo 6 continua siendo el responsable de la base y sus 10 auditorias.
archivos_subgrupo_8 <- c(
  "11_resumen_grupos_rezago.csv",
  "12_distribucion_grupos_rezago.csv",
  "13_estadisticos_grupos_rezago.csv",
  "14_cobertura_rezago_plausible.csv",
  "15_tasas_cohorte_rezago_plausible.csv"
)
for (i in seq_along(archivos_subgrupo_8)) {
  objeto <- list(resumen_grupos_8, distrib_grupos_8, stats_grupos_8,
                 cobertura_plausible_8, tasas_plausible_8)[[i]]
  data.table::fwrite(objeto,
                     file.path(CARPETA_AUDITORIA_8, archivos_subgrupo_8[i]),
                     sep = ";", dec = ",", bom = TRUE, na = "", quote = TRUE
  )
}
cat("[OK] Grupo de interes (rezago_implausible=FALSE, 3-12 anos): ",
    n_plausibles_8, " de ", n_todos_8, " (",
    sprintf("%.2f", porcentaje_8(n_plausibles_8, n_todos_8)), "%).\n", sep="")
cat("[OK] Marcados TRUE: ", n_implausibles_8,
    "; sin rezago evaluable: ", n_sin_evaluacion_8, "\n", sep="")

# Las tablas se incluyen completas, sin ocultar variables ni resultados.
tabla_8 <- function(dt, columnas = NULL, titulo = NULL) {
  if (!is.null(columnas)) dt <- dt[, intersect(columnas, names(dt)), with = FALSE]
  if (!ncol(dt)) return('<p class="nota">No hay columnas disponibles para esta tabla.</p>')
  encabezado <- paste0("<th>", esc_8(names(dt)), "</th>", collapse = "")
  filas <- if (nrow(dt)) vapply(seq_len(nrow(dt)), function(i) {
    paste0("<tr>", paste0("<td>", esc_8(unlist(dt[i], use.names = FALSE)),
                          "</td>", collapse = ""), "</tr>")
  }, character(1L)) else '<tr><td colspan="20">Sin registros</td></tr>'
  paste0(if (!is.null(titulo)) paste0("<p class='tabla-titulo'>", esc_8(titulo), "</p>") else "",
         '<div class="tabla-wrap"><table><thead><tr>', encabezado,
         '</tr></thead><tbody>', paste(filas, collapse = "\n"), '</tbody></table></div>')
}

# Graficos SVG sin dependencias externas y que se imprimen correctamente a PDF.
grafico_barras_8 <- function(dt, xcol, ycol, etiqueta_y = "", limite = 40L) {
  if (!all(c(xcol, ycol) %in% names(dt)) || !nrow(dt)) return('<p class="nota">Sin datos graficables.</p>')
  x <- as.character(dt[[xcol]])
  y <- num_8(dt[[ycol]])
  ok <- !is.na(y) & is.finite(y)
  x <- x[ok]; y <- y[ok]
  if (!length(y)) return('<p class="nota">Sin valores numericos.</p>')
  if (length(y) > limite) { x <- x[seq_len(limite)]; y <- y[seq_len(limite)] }
  escala <- max(y, 0, na.rm = TRUE)
  if (escala <= 0) escala <- 1
  anch <- 920; alto <- max(150, length(y) * 29 + 45)
  barra <- vapply(seq_along(y), function(i) {
    yy <- 16 + (i - 1) * 29
    w <- max(0, 650 * max(0, y[i]) / escala)
    paste0('<text x="185" y="', yy + 15, '" text-anchor="end" class="svg-label">',
           esc_8(x[i]), '</text><rect x="195" y="', yy,
           '" rx="4" width="', round(w, 2), '" height="20" fill="#177f8c"/>',
           '<text x="', 203 + w, '" y="', yy + 15,
           '" class="svg-value">', esc_8(fmt_8(y[i], 2)), '</text>')
  }, character(1L))
  paste0('<div class="figura"><svg xmlns="http://www.w3.org/2000/svg" role="img" viewBox="0 0 ', anch, ' ', alto,
         '" aria-label="', esc_8(etiqueta_y), '">', paste(barra, collapse = ""), '</svg></div>')
}

mapa_calor_8 <- function(dt) {
  req <- c("anio_s11", "anio_pro", "estudiantes_emparejados")
  if (!all(req %in% names(dt)) || !nrow(dt)) return('<p class="nota">No hay cobertura para graficar.</p>')
  a <- sort(unique(as.character(dt$anio_s11)))
  b <- sort(unique(as.character(dt$anio_pro)))
  n <- num_8(dt$estudiantes_emparejados)
  maximo <- max(c(0, n), na.rm = TRUE)
  matriz <- matrix(0, nrow = length(a), ncol = length(b), dimnames = list(a, b))
  for (i in seq_len(nrow(dt))) {
    if (is.finite(n[i])) matriz[as.character(dt$anio_s11[i]), as.character(dt$anio_pro[i])] <-
        matriz[as.character(dt$anio_s11[i]), as.character(dt$anio_pro[i])] + n[i]
  }
  cabecera <- paste0("<th>", esc_8(b), "</th>", collapse = "")
  filas <- vapply(seq_along(a), function(i) {
    celdas <- vapply(seq_along(b), function(j) {
      val <- matriz[i, j]
      fr <- if (maximo > 0) sqrt(val / maximo) else 0
      intensidad <- round(fr * 0.87, 3)
      color <- if (fr > .58) "#ffffff" else "#123347"
      paste0('<td class="calor" title="S11 ', esc_8(a[i]), ' · Pro ', esc_8(b[j]),
             '" style="background:rgba(16, 117, 137,', intensidad, ');color:', color, '">',
             fmt_8(val), '</td>')
    }, character(1L))
    paste0("<tr><th>", esc_8(a[i]), "</th>", paste(celdas, collapse = ""), "</tr>")
  }, character(1L))
  paste0('<p class="nota">Filas: año de Saber 11. Columnas: año de Saber Pro. ',
         'Cada celda indica estudiantes emparejados; mayor intensidad significa mayor cantidad.</p>',
         '<div class="tabla-wrap"><table class="heatmap"><thead><tr><th>S11 \\ Pro</th>',
         cabecera, '</tr></thead><tbody>', paste(filas, collapse = ""), '</tbody></table></div>')
}

r <- datos_8$resumen
controles <- datos_8$controles
cont_ok <- all(c("control", "valor") %in% names(controles))
clave_controles <- c("un_registro_por_estudiante", "saber_pro_estrictamente_posterior")
resultado_controles <- if (cont_ok && all(clave_controles %in% controles$control)) {
  if (all(controles$valor[match(clave_controles, controles$control)] == "OK")) "APROBADOS" else "REVISAR"
} else "INCOMPLETOS"

rangos <- datos_8$rangos
n_fuera <- if ("n_fuera_rango" %in% names(rangos)) sum(num_8(rangos$n_fuera_rango), na.rm = TRUE) else NA_real_
n_sin_regla <- if ("estado" %in% names(rangos)) sum(grepl("SIN_REGLA|NO_EXISTE|NINGUNA_VARIABLE|CONFIG_", rangos$estado), na.rm = TRUE) else NA_integer_
fecha <- format(Sys.time(), "%d/%m/%Y %H:%M")

# No afirmar que todas las validaciones estan aprobadas si faltan reglas.
lectura_calidad <- paste0(
  "Los controles de unicidad y temporalidad se encuentran: <strong>", esc_8(resultado_controles), "</strong>. ",
  "La auditoría de rangos identificó ", fmt_8(n_fuera), " valores fuera de los límites configurados y ",
  fmt_8(n_sin_regla), " filas sin una regla aplicable o con configuración insuficiente. ",
  "La ausencia de valores fuera de rango no demuestra que todas las variables tengan reglas definidas."
)

css <- '
@page { size: A4 landscape; margin: 14mm 12mm; }
* { box-sizing: border-box; }
body { font-family: "Segoe UI", Arial, sans-serif; background:#f1f5f9; color:#173449; margin:0; line-height:1.52; }
main { max-width:1240px; margin:24px auto; background:white; padding:42px 52px 65px; box-shadow:0 4px 20px #20394a18; }
h1 { font-size:29px; margin:8px 0 10px; color:#103950; }
h2 { font-size:20px; color:#11677b; border-bottom:1px solid #dae6eb; padding-bottom:7px; margin:34px 0 12px; }
h3 { font-size:15px; color:#123950; margin:18px 0 8px; }
p,li { font-size:12.5px; }
.marca { color:#187488; letter-spacing:1.9px; font-size:12px; font-weight:700; }
.subtitulo { color:#526a79; font-size:14px; max-width:900px; }
.metadatos { font-size:11px; border-top:1px solid #dce7ec; padding-top:10px; margin-top:23px; color:#526a79; }
.kpis { display:grid; grid-template-columns: repeat(4, 1fr); gap:11px; margin:27px 0; }
.kpi { border:1px solid #d4e3e8; border-radius:8px; padding:12px 14px; background:#f5fafb; }
.kpi strong { font-size:23px; color:#125d76; display:block; }
.kpi span { font-size:11px; color:#4e6574; }
.tabla-wrap { overflow-x:auto; margin:12px 0 18px; }
table { border-collapse:collapse; width:100%; font-size:10px; }
thead { display:table-header-group; }
th,td { border:1px solid #d9e4e8; padding:6px 8px; text-align:left; vertical-align:top; overflow-wrap:anywhere; }
th { background:#eaf3f6; color:#163e53; font-weight:700; }
tr:nth-child(even) td { background:#f8fbfc; }
.heatmap th,.heatmap td { white-space:nowrap; text-align:center; padding:6px; }
.heatmap tr:nth-child(even) td { background-color:transparent; }
.nota { font-size:11px; color:#587080; }
.aviso { border-left:4px solid #cc9148; padding:10px 14px; background:#fff9ef; font-size:12px; }
.figura { width:100%; max-width:930px; }
svg { width:100%; height:auto; display:block; }
.svg-label { font:12px Arial; fill:#173449; }
.svg-value { font:11px Arial; fill:#173449; }
.tabla-titulo { font-weight:700; font-size:11px; }
small { color:#687f8c; }
@media print { body { background:white; } main { max-width:none; margin:0; padding:0; box-shadow:none; }
 h2,h3 { break-after:avoid; } .kpis,.figura, .aviso { break-inside:avoid; }
 table { font-size:8px; } th,td { padding:4px; }
 .tabla-wrap { overflow:visible; } }
'

bloques <- c(
  '<!doctype html><html lang="es"><head><meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1">',
  '<title>Reporte de validación · Integración ICFES</title><style>', css, '</style></head><body><main>',
  '<div class="marca">ESTADÍSTICA INDUSTRIAL · INTEGRACIÓN ICFES</div>',
  '<h1>Reporte de validación: énfasis en rezago plausible</h1>',
  '<p class="subtitulo">Saber 11 → Saber Pro · Se analizan TODOS los registros; los resultados principales corresponden al grupo con rezago_implausible = FALSE y rezago de 3 a 12 años inclusive.</p>',
  paste0('<div class="metadatos">Generado automáticamente: ', esc_8(fecha),
         ' · Fuentes: base_final.csv + diez auditorías del código 6 · Gráficos y tablas de rezago plausible calculados directamente sobre la base.</div>'),
  '<div class="kpis">',
  paste0('<div class="kpi"><strong>', fmt_8(n_plausibles_8), '</strong><span>CUMPLEN (FALSE, 3–12 años)</span></div>'),
  paste0('<div class="kpi"><strong>', fmt_8(porcentaje_8(n_plausibles_8, n_todos_8), 2), ' %</strong><span>Porcentaje que cumple</span></div>'),
  paste0('<div class="kpi"><strong>', fmt_8(n_todos_8), '</strong><span>Base completa (todos)</span></div>'),
  paste0('<div class="kpi"><strong>', fmt_8(n_implausibles_8), '</strong><span>NO cumplen (TRUE)</span></div>'),
  '</div>',
  '<h2>1. POBLACIÓN PRINCIPAL: rezago_implausible = FALSE (3 a 12 años)</h2>',
  '<p>Para el análisis académico solicitado se priorizan los estudiantes con la marca <strong>FALSE</strong> y rezago numérico entre 3 y 12 años, inclusive. Se conserva la base completa y se presentan por separado los casos TRUE y cualquier rezago no evaluable. Esta condición es un <strong>criterio operativo</strong>, no una demostración de validez individual ni una tasa de transición educativa.</p>',
  tabla_8(resumen_grupos_8, titulo = "Población completa frente al grupo que cumple"),
  '<h3>Comparación de indicadores descriptivos del rezago</h3>',
  tabla_8(stats_grupos_8),
  '<h3>Distribución del rezago de los estudiantes que CUMPLEN</h3>',
  grafico_barras_8(distrib_grupos_8[grupo == "Cumple: FALSE (3-12 anos)"], "rezago_anios", "estudiantes", "Frecuencia de rezagos plausibles"),
  tabla_8(distrib_grupos_8[grupo == "Cumple: FALSE (3-12 anos)"], titulo = "Frecuencias del grupo principal"),
  '<h3>Matriz de cobertura SOLO del grupo que cumple</h3>',
  paste0('<p>Este mapa cuenta exclusivamente los registros con rezago plausible. Su denominador es el grupo seleccionado y no el universo de todos los bachilleres. Las celdas ausentes equivalen a cero registros observados bajo esta condición. Registros del grupo sin ambos años de cohorte: ', fmt_8(filas_sin_cohorte_8), '.</p>'),
  mapa_calor_8(cobertura_plausible_8),
  tabla_8(cobertura_plausible_8, titulo = "Conteos por cohorte (rezago plausible)"),
  '<h3>Participación del grupo que cumple por cohorte de Saber 11</h3>',
  '<p>Se distingue (a) la proporción plausible ENTRE los emparejados de cada cohorte, (b) la proporción respecto a registros S11 fuente y (c) respecto a los presentes en el archivo puente. Estas dos últimas son proporciones de selección del subgrupo sobre cada denominador; NO equivalen a la tasa general de vinculación.</p>',
  grafico_barras_8(tasas_plausible_8, "anio_s11", "pct_cumplen_de_emparejados", "Proporción plausible de los emparejados (%)"),
  tabla_8(tasas_plausible_8),
  '<h3>Casos que NO cumplen y casos sin rezago evaluable</h3>',
  '<p>Los registros con marca TRUE se conservan y se muestran en la auditoría; no se eliminan ni se describen automáticamente como errores. Si existen registros con rezago ausente, se separan del grupo prioritario incluso si su marca aparece FALSE.</p>',
  tabla_8(distrib_grupos_8[grupo != "Cumple: FALSE (3-12 anos)"], titulo = "Rezagos de los otros grupos"),
  '<h2>2. AUDITORÍA GENERAL: todos los estudiantes de la base</h2>',
  '<p>A partir de esta sección se presentan los controles y la cobertura calculados para la base COMPLETA, sin aplicar el filtro del profesor. Los CSV originales del código 6 permanecen sin modificaciones.</p>',
  '<h3>Resumen y consistencia de la base completa</h3>', 
  '<p>Se verifica la cantidad de observaciones, estudiantes únicos, duplicados y registros cuyo Saber Pro no es posterior al Saber 11 seleccionado.</p>',
  tabla_8(r),
  '<h2>3. Controles de unicidad y temporalidad (todos)</h2>',
  tabla_8(controles),
  paste0('<p class="aviso">', lectura_calidad, '</p>'),
  '<h2>4. Matriz de cobertura por cohortes (todos)</h2>',
  '<p>La matriz cuenta los estudiantes vinculados entre la cohorte de Saber 11 (filas) y el año de Saber Pro (columnas). Las celdas vacías de la matriz se interpretan como cero emparejamientos observados, no como prueba de que no existan estudiantes.</p>',
  mapa_calor_8(datos_8$matriz_long),
  '<h3>Cobertura en formato largo</h3>', tabla_8(datos_8$matriz_long),
  '<h2>5. Tasas de vinculación por cohorte (todos)</h2>',
  '<p>Se reportan las tasas calculadas por el código 6. Los denominadores son registros fuente y registros vinculados al puente, por lo que no deben interpretarse automáticamente como probabilidades individuales o tasas de seguimiento poblacional.</p>',
  grafico_barras_8(datos_8$tasas, "anio_s11", "tasa_vinculacion_sobre_fuente_pct", "Tasa de vinculación sobre fuente (%)"),
  tabla_8(datos_8$tasas),
  '<h2>6. Tres regímenes de observación (todos)</h2>',
  '<p>El truncamiento por izquierda describe la falta de antecedentes Saber 11 para algunos Pro tempranos; la zona de mayor observación tiene una ventana más completa; la censura por derecha afecta cohortes S11 recientes que aún podrían no haber presentado Pro.</p>',
  tabla_8(datos_8$regimenes),
  '<p class="aviso">Las fechas de separación entre regímenes provienen del código de auditoría y son criterios operativos del proyecto; no son demostración de observación completa de todos los individuos.</p>',
  '<h2>7. Distribución del rezago (todos)</h2>',
  '<p>Rezago en años = año Saber Pro − año Saber 11. El criterio operativo marca como implausible un rezago inferior a 3 o superior a 12 años. Son casos para revisión y no errores demostrados.</p>',
  grafico_barras_8(datos_8$rezago, "rezago_anios", "estudiantes", "Estudiantes por rezago (años)"),
  '<h3>Distribución detallada</h3>', tabla_8(datos_8$rezago),
  '<h3>Estadísticos del rezago</h3>', tabla_8(datos_8$resumen_rezago),
  '<h2>8. Faltantes por variable (todos)</h2>',
  '<p>Se reportan porcentajes y, cuando la homologación permite hacerlo, la separación entre variable no contemplada en un periodo y dato no respondido. Los casos no clasificables requieren revisión documental.</p>',
  tabla_8(datos_8$faltantes),
  '<h2>9. Auditoría de rangos (todos)</h2>',
  '<p>Se contrastan los valores observados contra las reglas disponibles por variable y periodo. Una fila sin regla no se considera validada. Los valores atípicos no se eliminan automáticamente en esta etapa.</p>',
  tabla_8(datos_8$rangos),
  '<h2>10. Alcance, decisiones y limitaciones</h2>',
  '<p>La base final contiene un registro por persona vinculada mediante el archivo puente. Se selecciona el Saber 11 más reciente disponible y el primer Saber Pro estrictamente posterior. La selección depende de la cobertura de archivos y de la calidad de los identificadores del puente.</p>',
  '<p>Las tasas por cohorte deben interpretarse considerando la cobertura temporal, posibles registros ausentes y diferencias en el universo de evaluación. Los cortes operativos de 2021 y 2014–2016 provienen de la lógica configurada en el proyecto.</p>',
  '<p>La presencia de valores fuera de rango, faltantes no clasificables o rezagos implausibles exige revisar los archivos de auditoría y las reglas de homologación antes de usar esas variables en análisis sustantivos.</p>',
  '<h2>11. Trazabilidad y regeneración</h2>',
  '<p>El reporte utiliza base_final.csv (solo cuatro columnas para desagregar los grupos) y los diez archivos de auditoría global del código 6:</p>',
  '<ul>', paste0('<li>', esc_8(unname(archivos_8)), '</li>', collapse = ''), '</ul>',
  '<p>Además se generan cinco CSV agregados 11–15 con resultados específicos por grupo (incluido el plausible), sin identificar estudiantes.</p>',
  '<ul>', paste0('<li>', esc_8(archivos_subgrupo_8), '</li>', collapse = ''), '</ul>',
  '<p><strong>Regeneración:</strong> ejecutar primero el código 6 y luego <code>source("Codigos/8-REPORTE_VALIDACION.R")</code>. Al reejecutarlo se actualizan el HTML, el PDF y los CSV agregados 11–15. No modifica base_final.csv.</p>',
  '<p><small>Reporte automatizado basado en métricas descriptivas; no sustituye una verificación manual de reglas de negocio ni una auditoría estadística externa.</small></p>',
  '</main></body></html>'
)
writeLines(paste(bloques, collapse = "\n"), SALIDA_HTML_8, useBytes = TRUE)
cat("\n[OK] Reporte HTML: ", normalizePath(SALIDA_HTML_8, winslash = "/"), "\n", sep = "")

# Para exportar PDF no se requiere LaTeX. Se intenta primero pagedown y luego
# Chromium/Google Chrome con impresión headless. Fallar si no se produce PDF.
impreso_8 <- FALSE
error_pdf_8 <- character()
if (requireNamespace("pagedown", quietly = TRUE)) {
  tryCatch({
    pagedown::chrome_print(input = normalizePath(SALIDA_HTML_8, winslash = "/"),
                           output = normalizePath(SALIDA_PDF_8, winslash = "/", mustWork = FALSE),
                           wait = 1)
    impreso_8 <- file.exists(SALIDA_PDF_8) && file.info(SALIDA_PDF_8)$size > 500
  }, error = function(e) error_pdf_8 <<- c(error_pdf_8, conditionMessage(e)))
}
if (!impreso_8) {
  navegadores_8 <- c(Sys.which("chromium"), Sys.which("chromium-browser"),
                     Sys.which("google-chrome"), Sys.which("google-chrome-stable"),
                     Sys.which("msedge"))
  navegadores_8 <- unname(navegadores_8[nzchar(navegadores_8)])
  if (length(navegadores_8)) {
    navegador_8 <- navegadores_8[1]
    html_url_8 <- paste0("file:///", sub("^/", "", normalizePath(SALIDA_HTML_8, winslash = "/")))
    for (modo_8 in c("--headless=new", "--headless")) {
      tryCatch({
        salida_comando_8 <- suppressWarnings(system2(
          navegador_8,
          args = c(modo_8, "--disable-gpu", "--no-first-run", "--no-default-browser-check",
                   "--disable-dev-shm-usage", "--no-sandbox",
                   paste0('--print-to-pdf="', normalizePath(SALIDA_PDF_8, winslash = "/", mustWork = FALSE), '"'),
                   paste0('"', html_url_8, '"')),
          stdout = TRUE, stderr = TRUE
        ))
        impreso_8 <- file.exists(SALIDA_PDF_8) && file.info(SALIDA_PDF_8)$size > 500
      }, error = function(e) error_pdf_8 <<- c(error_pdf_8, conditionMessage(e)))
      if (impreso_8) break
    }
  }
}
if (!impreso_8) {
  stop("Se creo el HTML, pero no fue posible crear el PDF. Instala el paquete ",
       "pagedown (install.packages('pagedown')) y Chrome/Chromium. ",
       "Detalles: ", paste(unique(error_pdf_8), collapse = "; "), call. = FALSE)
}
cat("[OK] Reporte PDF: ", normalizePath(SALIDA_PDF_8, winslash = "/"), "\n", sep = "")
cat("Reporte de validacion completado. Documentacion actualizada.\n")
