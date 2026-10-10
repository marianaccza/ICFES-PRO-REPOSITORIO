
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
valor_8 <- function(nombre_tabla, indicador) {
  dt <- datos_8[[nombre_tabla]]
  if (!all(c("indicador", "valor") %in% names(dt))) return(NA_real_)
  x <- dt[dt$indicador == indicador, "valor", with = FALSE][[1L]]
  if (!length(x)) NA_real_ else num_8(x[1L])
}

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
h1 { font-size:31px; margin:8px 0 10px; color:#103950; }
h2 { font-size:20px; color:#11677b; border-bottom:1px solid #dae6eb; padding-bottom:7px; margin:34px 0 12px; }
h3 { font-size:15px; color:#123950; margin:18px 0 8px; }
p,li { font-size:12.5px; }
.marca { color:#187488; letter-spacing:1.9px; font-size:12px; font-weight:700; }
.subtitulo { color:#526a79; font-size:14px; max-width:900px; }
.metadatos { font-size:11px; border-top:1px solid #dce7ec; padding-top:10px; margin-top:23px; color:#526a79; }
.kpis { display:grid; grid-template-columns: repeat(4, 1fr); gap:11px; margin:27px 0; }
.kpi { border:1px solid #d4e3e8; border-radius:8px; padding:12px 14px; background:#f5fafb; }
.kpi strong { font-size:25px; color:#125d76; display:block; }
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
  '<h1>Reporte de validación de la base final</h1>',
  '<p class="subtitulo">Saber 11 → Saber Pro · Fase 5: validación de calidad, cobertura longitudinal y limitaciones de observación.</p>',
  paste0('<div class="metadatos">Generado automáticamente: ', esc_8(fecha),
         ' · Fuente: diez CSV de auditoría del código 6 · Este reporte se regenera en cada ejecución.</div>'),
  '<div class="kpis">',
  paste0('<div class="kpi"><strong>', fmt_8(valor_8("resumen", "numero_registros")), '</strong><span>Registros finales</span></div>'),
  paste0('<div class="kpi"><strong>', fmt_8(valor_8("resumen", "numero_variables")), '</strong><span>Variables</span></div>'),
  paste0('<div class="kpi"><strong>', fmt_8(valor_8("resumen", "estudiantes_unicos")), '</strong><span>Estudiantes únicos</span></div>'),
  paste0('<div class="kpi"><strong>', esc_8(resultado_controles), '</strong><span>Controles principales</span></div>'),
  '</div>',
  '<h2>1. Resumen y consistencia de la base</h2>',
  '<p>Se verifica la cantidad de observaciones, estudiantes únicos, duplicados y registros cuyo Saber Pro no es posterior al Saber 11 seleccionado.</p>',
  tabla_8(r),
  '<h2>2. Controles de unicidad y temporalidad</h2>',
  tabla_8(controles),
  paste0('<p class="aviso">', lectura_calidad, '</p>'),
  '<h2>3. Matriz de cobertura por cohortes</h2>',
  '<p>La matriz cuenta los estudiantes vinculados entre la cohorte de Saber 11 (filas) y el año de Saber Pro (columnas). Las celdas vacías de la matriz se interpretan como cero emparejamientos observados, no como prueba de que no existan estudiantes.</p>',
  mapa_calor_8(datos_8$matriz_long),
  '<h3>Cobertura en formato largo</h3>', tabla_8(datos_8$matriz_long),
  '<h2>4. Tasas de vinculación por cohorte</h2>',
  '<p>Se reportan las tasas calculadas por el código 6. Los denominadores son registros fuente y registros vinculados al puente, por lo que no deben interpretarse automáticamente como probabilidades individuales o tasas de seguimiento poblacional.</p>',
  grafico_barras_8(datos_8$tasas, "anio_s11", "tasa_vinculacion_sobre_fuente_pct", "Tasa de vinculación sobre fuente (%)"),
  tabla_8(datos_8$tasas),
  '<h2>5. Tres regímenes de observación</h2>',
  '<p>El truncamiento por izquierda describe la falta de antecedentes Saber 11 para algunos Pro tempranos; la zona de mayor observación tiene una ventana más completa; la censura por derecha afecta cohortes S11 recientes que aún podrían no haber presentado Pro.</p>',
  tabla_8(datos_8$regimenes),
  '<p class="aviso">Las fechas de separación entre regímenes provienen del código de auditoría y son criterios operativos del proyecto; no son demostración de observación completa de todos los individuos.</p>',
  '<h2>6. Distribución del rezago</h2>',
  '<p>Rezago en años = año Saber Pro − año Saber 11. El criterio operativo marca como implausible un rezago inferior a 3 o superior a 12 años. Son casos para revisión y no errores demostrados.</p>',
  grafico_barras_8(datos_8$rezago, "rezago_anios", "estudiantes", "Estudiantes por rezago (años)"),
  '<h3>Distribución detallada</h3>', tabla_8(datos_8$rezago),
  '<h3>Estadísticos del rezago</h3>', tabla_8(datos_8$resumen_rezago),
  '<h2>7. Faltantes por variable</h2>',
  '<p>Se reportan porcentajes y, cuando la homologación permite hacerlo, la separación entre variable no contemplada en un periodo y dato no respondido. Los casos no clasificables requieren revisión documental.</p>',
  tabla_8(datos_8$faltantes),
  '<h2>8. Auditoría de rangos</h2>',
  '<p>Se contrastan los valores observados contra las reglas disponibles por variable y periodo. Una fila sin regla no se considera validada. Los valores atípicos no se eliminan automáticamente en esta etapa.</p>',
  tabla_8(datos_8$rangos),
  '<h2>9. Alcance, decisiones y limitaciones</h2>',
  '<p>La base final contiene un registro por persona vinculada mediante el archivo puente. Se selecciona el Saber 11 más reciente disponible y el primer Saber Pro estrictamente posterior. La selección depende de la cobertura de archivos y de la calidad de los identificadores del puente.</p>',
  '<p>Las tasas por cohorte deben interpretarse considerando la cobertura temporal, posibles registros ausentes y diferencias en el universo de evaluación. Los cortes operativos de 2021 y 2014–2016 provienen de la lógica configurada en el proyecto.</p>',
  '<p>La presencia de valores fuera de rango, faltantes no clasificables o rezagos implausibles exige revisar los archivos de auditoría y las reglas de homologación antes de usar esas variables en análisis sustantivos.</p>',
  '<h2>10. Trazabilidad y regeneración</h2>',
  '<p>El reporte utiliza exclusivamente los siguientes archivos, generados por la auditoría del código 6:</p>',
  '<ul>', paste0('<li>', esc_8(unname(archivos_8)), '</li>', collapse = ''), '</ul>',
  '<p><strong>Regeneración:</strong> ejecutar primero el código 6 y luego <code>source("Codigos/8-REPORTE_VALIDACION_FINAL.R")</code>. Al reejecutarlo sobrescribe el HTML y PDF anteriores. No modifica el conjunto de datos final.</p>',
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
