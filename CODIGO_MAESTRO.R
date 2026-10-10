ejecutar_todo <- function() {
  if (!file.exists("config.yml")) {
    stop("Abre el archivo .Rproj del repositorio nuevo. No se encuentra config.yml.",
         call. = FALSE)
  }
  
  paquetes <- c("data.table", "yaml", "readr", "dplyr", "here", "openxlsx", "pagedown")
  faltantes <- paquetes[
    !vapply(paquetes, requireNamespace, logical(1), quietly = TRUE)
  ]
  if (length(faltantes) > 0L) {
    cat("Instalando paquetes faltantes:", paste(faltantes, collapse = ", "), "\n")
    tryCatch(
      utils::install.packages(faltantes, repos = "https://cloud.r-project.org"),
      error = function(e) {
        stop("No se pudieron instalar los paquetes faltantes: ",
             conditionMessage(e), call. = FALSE)
      }
    )
    no_instalados <- faltantes[
      !vapply(faltantes, requireNamespace, logical(1), quietly = TRUE)
    ]
    if (length(no_instalados) > 0L) {
      stop("No se pudieron instalar estos paquetes: ",
           paste(no_instalados, collapse = ", "),
           ". Comprueba la conexion a Internet y permisos de instalacion.",
           call. = FALSE)
    }
  }
  
  configuracion <- yaml::read_yaml("config.yml")
  claves <- c("logs", "docs")
  for (clave in claves) {
    ruta <- configuracion$rutas[[clave]]
    if (!is.character(ruta) || length(ruta) != 1L ||
        is.na(ruta) || !nzchar(trimws(ruta))) {
      stop("Revisa rutas.", clave, " en config.yml: debe indicar una carpeta.",
           call. = FALSE)
    }
    dir.create(ruta, recursive = TRUE, showWarnings = FALSE)
    if (!dir.exists(ruta)) {
      stop("No se pudo crear la carpeta: ", ruta, call. = FALSE)
    }
  }
  
  # Con nuestra configuracion: Reportes/Registro_ejecucion y Documentacion.
  carpeta_registro <- configuracion$rutas$logs
  carpeta_documentacion <- configuracion$rutas$docs
  archivo_log <- tempfile(
    pattern = paste0("ejecucion_", format(Sys.time(), "%Y%m%d_%H%M%S"), "_"),
    tmpdir = carpeta_registro,
    fileext = ".txt"
  )
  conexion <- file(archivo_log, open = "wt", encoding = "UTF-8")
  nivel_salida <- sink.number(type = "output")
  on.exit({
    while (sink.number(type = "output") > nivel_salida) {
      sink(type = "output")
    }
    close(conexion)
  }, add = TRUE)
  sink(conexion, split = TRUE)
  
  inicio <- Sys.time()
  cat("CODIGO MAAESTRO - INTEGRACION ICFES\n")
  cat("Inicio:", format(inicio, "%Y-%m-%d %H:%M:%S"), "\n")
  cat("Carpeta del proyecto:", getwd(), "\n")
  cat("Registro:", archivo_log, "\n")
  
  tryCatch({
    # Se aceptan los nombres originales y los nombres de descarga de 3 y 4.
    candidatos <- list(
      "Codigos/00_setup.R",
      "Codigos/1-EXPLORAR ARCHIVOS.R",
      "Codigos/2-DIAGNOSTICO DE CRUCES.R",
      "Codigos/2A-VERIFICARIDS.R",
      c("Codigos/3-CALCULO DE VARIABLES.R", "Codigos/3-CALCULO_DE_VARIABLES.R"),
      c("Codigos/4-CODIGO PARA RENOMBRAR.R", "Codigos/4-CODIGO_PARA_RENOMBRAR.R"),
      "Codigos/5-LIMPIEZA_RANGOS.R",
      "Codigos/6-CRUCE_FINAL_TODOS_S11_PRO_CON_AUDITORIA.R",
      "Codigos/7-DICCIONARIO_FINAL.R",
      c("Codigos/8-REPORTE_VALIDACION.R", "Codigos/8-REPORTE_VALIDACION_FINAL.R")
    )
    pasos <- vapply(candidatos, function(opciones) {
      existentes <- opciones[file.exists(opciones)]
      if (length(existentes) == 0L) {
        stop("Falta el script: ", opciones[1L], call. = FALSE)
      }
      if (length(existentes) > 1L) {
        stop("Hay dos versiones del mismo paso. Conserva una sola:\n",
             paste(existentes, collapse = "\n"), call. = FALSE)
      }
      existentes[1L]
    }, character(1))
    
    # Comprobar antes de iniciar que no se reinstalen paquetes en cada paso.
    # El codigo 8 incluye una comprobacion condicional propia para pagedown;
    # el maestro ya habra instalado el paquete, por lo que no lo reinstalara.
    for (paso in pasos) {
      lineas <- readLines(paso, warn = FALSE, encoding = "UTF-8")
      instalaciones <- grep("^\\s*install\\.packages\\s*\\(", lineas, perl = TRUE)
      if (length(instalaciones) > 0L) {
        stop("Comenta o elimina install.packages en ", paso,
             " (lineas ", paste(instalaciones, collapse = ", "),
             "). Conserva las llamadas library.", call. = FALSE)
      }
    }
    
    # Los scripts actuales cargan 00_setup.R en el entorno global.
    # Ejecutarlos alli conserva el comportamiento de ejecutarlos en RStudio.
    entorno <- globalenv()
    for (i in seq_along(pasos)) {
      paso <- pasos[i]
      cat("\n------------------------------------------------------------\n")
      cat("Paso", i, "de", length(pasos), "-", paso, "\n")
      inicio_paso <- Sys.time()
      tryCatch(
        withCallingHandlers(
          source(paso, local = entorno, encoding = "UTF-8"),
          warning = function(w) {
            cat("ADVERTENCIA en", paso, ":", conditionMessage(w), "\n")
          },
          message = function(m) {
            cat("MENSAJE en", paso, ":", conditionMessage(m), "\n")
          }
        ),
        error = function(e) {
          stop("Fallo en ", paso, ": ", conditionMessage(e), call. = FALSE)
        }
      )
      segundos <- as.numeric(difftime(Sys.time(), inicio_paso, units = "secs"))
      cat("Paso completado en", round(segundos, 2), "segundos.\n")
    }
    
    archivo_entorno <- file.path(carpeta_documentacion, "entorno_R.txt")
    writeLines(capture.output(sessionInfo()), archivo_entorno, useBytes = TRUE)
    cat("\nFLUJO TERMINADO CORRECTAMENTE\n")
    cat("Fin:", format(Sys.time(), "%Y-%m-%d %H:%M:%S"), "\n")
    cat("Registro:", archivo_log, "\n")
    cat("Entorno de R:", archivo_entorno, "\n")
    invisible(archivo_log)
  }, error = function(e) {
    cat("\nEJECUCION DETENIDA:", conditionMessage(e), "\n")
    cat("Consulta el registro:", archivo_log, "\n")
    stop(e)
  })
}

ejecutar_todo()
