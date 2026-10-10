# Integración de datos ICFES — Saber 11 y Saber Pro

**Estadística Industrial | Ingeniería Industrial | Universidad del Magdalena | 2026-II**

## 1. Descripción del proyecto

Este repositorio contiene un proceso automatizado en **R** que permite integrar los resultados de las pruebas Saber 11 y Saber Pro del ICFES, utilizando información de múltiples cohortes entre 2014 y 2025, según la disponibilidad de datos.

El objetivo es construir una base longitudinal que relacione ambas pruebas a nivel de estudiante, con información estandarizada, controles de calidad y documentación que facilite su posterior análisis.

## 2. ¿Qué hace el proyecto?

El procesamiento se organiza en ocho etapas: exploración de archivos, diagnóstico de cruces, verificación de identificadores, cálculo y homologación de variables, limpieza, integración longitudinal, construcción del diccionario y generación del reporte de validación.

Para el cruce se selecciona el **Saber 11 más reciente** y el **primer Saber Pro posterior**, conservando un registro por estudiante.

Todos los procesos se ejecutan automáticamente mediante un Código Maestro.

## 3. ¿Cómo ejecutar el proyecto?

1. **Preparar el entorno:** instalar R y RStudio, clonar el repositorio y abrir el proyecto.
2. **Incorporar los datos:** descargar desde [DataICFES](https://www.icfes.gov.co/investigaciones/data-icfes/) los microdatos de Saber 11, Saber Pro y el archivo oficial de cruces. Ubicarlos en las carpetas indicadas en `config.yml`.
3. **Verificar la configuración:** comprobar las rutas y parámetros de `config.yml` y la ubicación de los scripts en `Codigos`.
4. **Ejecutar el flujo:** introducir en la consola de RStudio:

   `source("CODIGO_MAESTRO.R")`

   El maestro instala los paquetes faltantes y ejecuta los scripts automáticamente. Para generar el PDF se requiere Chrome o Chromium.

5. **Consultar los resultados:** revisar las carpetas de salida para acceder a la base integrada, auditorías y documentos generados.

## 4. Archivos generados

| Entregable | Contenido |
|---|---|
| `base_final.csv` | Base integrada, un registro por estudiante |
| Reportes de auditoría (CSV) | Duplicados, temporalidad, rangos, faltantes y rezagos |
| Matriz de cobertura | Vinculación de estudiantes por cohorte |
| Diccionario (CSV y Excel) | Características y transformaciones de las variables |
| Reporte de validación (HTML y PDF) | Métricas, gráficos y evaluación de calidad |
| Registros de ejecución | Seguimiento de procesos, advertencias y errores |

El diccionario y el reporte de validación se almacenan en `Documentacion`.

## 5. Actualización y reproducibilidad

Para incorporar nuevos periodos, agregar los microdatos, ajustar `config.yml` y las tablas de homologación cuando sea necesario, y ejecutar nuevamente el Código Maestro. Los resultados se regeneran automáticamente.

## 6. Fuente de información

Los datos proceden del **ICFES**, a través de DataICFES, y se utilizan exclusivamente con fines académicos, respetando sus condiciones de acceso y uso.