-- ============================================================================
-- PROYECTO: Calidad de Datos en BigQuery (Superstore)
-- ARCHIVO:  04_prueba_datos_rotos.sql
-- OBJETIVO: Prueba de fuego con 5 fallos sintéticos inyectados mediante UNION ALL
--           para validar que las 8 reglas detectan errores reales
-- ============================================================================

WITH base_con_errores AS (
  -- 1. Traemos los 9,800 registros reales
  SELECT
    row_id, order_id, order_date, ship_date, ship_mode,
    customer_id, segment, postal_code, product_id, category, sales
  FROM
    `calidad-datos-superstore.superstore_dq.ventas_superstore`

  -- 2. Inyectamos 5 filas dañadas a propósito (1 por cada regla que estaba al 100%)
  UNION ALL
  -- Error 1: Completitud (customer_id nulo)
  SELECT 99901, 'US-2025-100001', DATE '2025-01-10', DATE '2025-01-12', 'Standard Class',
         CAST(NULL AS STRING), 'Consumer', 10001, 'TEC-PH-10000001', 'Technology', 150.0

  UNION ALL
  -- Error 2: Validez de montos (venta negativa)
  SELECT 99902, 'US-2025-100002', DATE '2025-01-11', DATE '2025-01-13', 'First Class',
         'AB-12345', 'Corporate', 90210, 'FUR-CH-10000002', 'Furniture', -250.50

  UNION ALL
  -- Error 3: Validez de catálogos (categoría fuera de lista oficial)
  SELECT 99903, 'US-2025-100003', DATE '2025-01-12', DATE '2025-01-14', 'Same Day',
         'CD-54321', 'Home Office', 33101, 'OFF-BI-10000003', 'Electrodomesticos', 89.90

  UNION ALL
  -- Error 4: Consistencia (envío anterior a la fecha del pedido)
  SELECT 99904, 'US-2025-100004', DATE '2025-05-20', DATE '2025-05-15', 'Second Class',
         'EF-67890', 'Consumer', 60601, 'TEC-AC-10000004', 'Technology', 320.0

  UNION ALL
  -- Error 5: Formato de order_id inválido
  SELECT 99905, 'PEDIDO-MALO-99', DATE '2025-06-01', DATE '2025-06-03', 'Standard Class',
         'GH-11223', 'Corporate', 75201, 'OFF-PA-10000005', 'Office Supplies', 45.0
),

totales AS (
  SELECT COUNT(*) AS total_registros FROM base_con_errores
),

duplicados AS (
  SELECT COALESCE(SUM(veces - 1), 0) AS fallidos
  FROM (
    SELECT order_id, product_id, sales, COUNT(*) AS veces
    FROM base_con_errores
    GROUP BY order_id, product_id, sales
    HAVING COUNT(*) > 1
  )
),

metricas AS (
  SELECT 'Completitud' AS dimension, 'Sin nulos en columnas críticas' AS regla,
         COUNT(*) AS total_registros,
         COUNTIF(row_id IS NULL OR order_id IS NULL OR TRIM(order_id) = ''
                 OR order_date IS NULL OR ship_date IS NULL
                 OR customer_id IS NULL OR TRIM(customer_id) = ''
                 OR product_id IS NULL OR TRIM(product_id) = ''
                 OR sales IS NULL OR postal_code IS NULL) AS registros_fallidos
  FROM base_con_errores

  UNION ALL
  SELECT 'Unicidad', 'Sin líneas duplicadas (pedido + producto + venta)',
         t.total_registros, d.fallidos
  FROM totales t CROSS JOIN duplicados d

  UNION ALL
  SELECT 'Validez', 'Ventas mayores a cero (sales > 0)',
         COUNT(*), COUNTIF(sales <= 0)
  FROM base_con_errores

  UNION ALL
  SELECT 'Validez', 'Categoría, segmento y envío dentro de valores permitidos',
         COUNT(*),
         COUNTIF(category NOT IN ('Technology', 'Furniture', 'Office Supplies')
                 OR segment NOT IN ('Consumer', 'Corporate', 'Home Office')
                 OR ship_mode NOT IN ('Standard Class', 'Second Class', 'First Class', 'Same Day'))
  FROM base_con_errores

  UNION ALL
  SELECT 'Consistencia', 'Fecha de envío >= pedido y sin fechas futuras',
         COUNT(*), COUNTIF(ship_date < order_date OR order_date > CURRENT_DATE('America/Lima'))
  FROM base_con_errores

  UNION ALL
  SELECT 'Formato', 'Formato estándar de order_id (AA-0000-000000)',
         COUNT(*), COUNTIF(NOT REGEXP_CONTAINS(order_id, r'^[A-Z]{2}-\d{4}-\d{6}$'))
  FROM base_con_errores

  UNION ALL
  SELECT 'Formato', 'Formato estándar de customer_id en mayúsculas (AA-00000)',
         COUNT(*), COUNTIF(NOT REGEXP_CONTAINS(customer_id, r'^[A-Z]{2}-\d{5}$'))
  FROM base_con_errores

  UNION ALL
  SELECT 'Formato', 'Código postal de 5 dígitos exactos',
         COUNT(*), COUNTIF(LENGTH(CAST(postal_code AS STRING)) != 5)
  FROM base_con_errores
)

SELECT
  dimension,
  regla,
  total_registros,
  registros_fallidos,
  ROUND(SAFE_DIVIDE(total_registros - registros_fallidos, total_registros) * 100, 2) AS porcentaje_cumplimiento,
  CASE WHEN registros_fallidos = 0 THEN 'OK' ELSE 'ALERTA' END AS estado
FROM metricas
ORDER BY porcentaje_cumplimiento ASC, dimension;