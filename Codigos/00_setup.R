


paquetes <- c(
  "data.table",
  "yaml"
)

faltantes <- paquetes[
  !vapply(paquetes, requireNamespace, logical(1), quietly = TRUE)
]

if (length(faltantes) > 0) {
  stop(
    "Faltan paquetes por instalar: ",
    paste(faltantes, collapse = ", "),
    "\nInstalalos con:\ninstall.packages(c(",
    paste(sprintf('"%s"', faltantes), collapse = ", "),
    "))"
  )
}

library(data.table)



if (!file.exists("config.yml")) {
  stop(
    "No se encuentra config.yml en la raiz del proyecto.\n",
    "Directorio actual: ", getwd()
  )
}



CFG <- yaml::read_yaml("config.yml")



carpetas_crear <- c(
  CFG$rutas$docs,
  CFG$rutas$interim_saber11,
  CFG$rutas$interim_saberpro,
  CFG$rutas$interim_cruces,
  CFG$rutas$processed,
  CFG$rutas$output,
  CFG$rutas$logs
)

for (carpeta in carpetas_crear) {
  if (!dir.exists(carpeta)) {
    dir.create(
      carpeta,
      recursive = TRUE,
      showWarnings = FALSE
    )
  }
}



log_msg <- function(..., nivel = "INFO") {
  
  mensaje <- paste0(...)
  
  texto <- paste0(
    "[",
    format(Sys.time(), "%Y-%m-%d %H:%M:%S"),
    "] [",
    nivel,
    "] ",
    mensaje
  )
  
  cat(texto, "\n")
}

log_msg("Configuracion cargada correctamente.")
log_msg("Directorio del proyecto: ", getwd())