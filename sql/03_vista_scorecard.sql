-- ============================================================================
-- PROYECTO: Calidad de Datos en BigQuery (Superstore)
-- ARCHIVO:  03_vista_scorecard.sql
-- OBJETIVO: Crear la vista permanente del scorecard de calidad (8 reglas)
--           y dejar lista la consulta de verificación
-- ============================================================================

CREATE OR REPLACE VIEW `calidad-datos-superstore.superstore_dq.vw_scorecard_calidad` AS
WITH base AS (
  -- Leemos solo las columnas necesarias una sola vez
  SELECT
    row_id,
    order_id,
    order_date,
    ship_date,
    ship_mode,
    customer_id,
    segment,
    postal_code,
    product_id,
    category,
    sales
  FROM
    `calidad-datos-superstore.superstore_dq.ventas_superstore`
),

totales AS (
  SELECT COUNT(*) AS total_registros FROM base
),

-- Cuenta solo las filas sobrantes duplicadas (si un registro aparece 2 veces, sobra 1)
duplicados AS (
  SELECT
    COALESCE(SUM(veces - 1), 0) AS fallidos
  FROM (
    SELECT order_id, product_id, sales, COUNT(*) AS veces
    FROM base
    GROUP BY order_id, product_id, sales
    HAVING COUNT(*) > 1
  )
),

metricas AS (
  -- 1. Completitud
  SELECT
    'Completitud' AS dimension,
    'Sin nulos en columnas críticas' AS regla,
    COUNT(*) AS total_registros,
    COUNTIF(
      row_id IS NULL
      OR order_id IS NULL OR TRIM(order_id) = ''
      OR order_date IS NULL
      OR ship_date IS NULL
      OR customer_id IS NULL OR TRIM(customer_id) = ''
      OR product_id IS NULL OR TRIM(product_id) = ''
      OR sales IS NULL
      OR postal_code IS NULL
    ) AS registros_fallidos
  FROM base

  UNION ALL

  -- 2. Unicidad
  SELECT
    'Unicidad' AS dimension,
    'Sin líneas duplicadas (pedido + producto + venta)' AS regla,
    t.total_registros,
    d.fallidos AS registros_fallidos
  FROM totales t
  CROSS JOIN duplicados d

  UNION ALL

  -- 3a. Validez (montos)
  SELECT
    'Validez' AS dimension,
    'Ventas mayores a cero (sales > 0)' AS regla,
    COUNT(*) AS total_registros,
    COUNTIF(sales <= 0) AS registros_fallidos
  FROM base

  UNION ALL

  -- 3b. Validez (catálogos)
  SELECT
    'Validez' AS dimension,
    'Categoría, segmento y envío dentro de valores permitidos' AS regla,
    COUNT(*) AS total_registros,
    COUNTIF(
      category NOT IN ('Technology', 'Furniture', 'Office Supplies')
      OR segment NOT IN ('Consumer', 'Corporate', 'Home Office')
      OR ship_mode NOT IN ('Standard Class', 'Second Class', 'First Class', 'Same Day')
    ) AS registros_fallidos
  FROM base

  UNION ALL

  -- 4. Consistencia
  SELECT
    'Consistencia' AS dimension,
    'Fecha de envío >= pedido y sin fechas futuras' AS regla,
    COUNT(*) AS total_registros,
    COUNTIF(ship_date < order_date OR order_date > CURRENT_DATE('America/Lima')) AS registros_fallidos
  FROM base

  UNION ALL

  -- 5a. Formato (order_id)
  SELECT
    'Formato' AS dimension,
    'Formato estándar de order_id (AA-0000-000000)' AS regla,
    COUNT(*) AS total_registros,
    COUNTIF(NOT REGEXP_CONTAINS(order_id, r'^[A-Z]{2}-\d{4}-\d{6}$')) AS registros_fallidos
  FROM base

  UNION ALL

  -- 5b. Formato (customer_id)
  SELECT
    'Formato' AS dimension,
    'Formato estándar de customer_id en mayúsculas (AA-00000)' AS regla,
    COUNT(*) AS total_registros,
    COUNTIF(NOT REGEXP_CONTAINS(customer_id, r'^[A-Z]{2}-\d{5}$')) AS registros_fallidos
  FROM base

  UNION ALL

  -- 5c. Formato (postal_code)
  SELECT
    'Formato' AS dimension,
    'Código postal de 5 dígitos exactos' AS regla,
    COUNT(*) AS total_registros,
    COUNTIF(LENGTH(CAST(postal_code AS STRING)) != 5) AS registros_fallidos
  FROM base
)

SELECT
  CURRENT_DATE('America/Lima') AS fecha_auditoria,
  dimension,
  regla,
  total_registros,
  registros_fallidos,
  (total_registros - registros_fallidos) AS registros_validos,
  ROUND(SAFE_DIVIDE(total_registros - registros_fallidos, total_registros) * 100, 2) AS porcentaje_cumplimiento,
  CASE
    WHEN registros_fallidos = 0 THEN 'OK'
    ELSE 'ALERTA'
  END AS estado
FROM metricas;


-- Consulta de verificación del scorecard (ordenada de peor a mejor cumplimiento)
SELECT *
FROM `calidad-datos-superstore.superstore_dq.vw_scorecard_calidad`
ORDER BY porcentaje_cumplimiento ASC, dimension;