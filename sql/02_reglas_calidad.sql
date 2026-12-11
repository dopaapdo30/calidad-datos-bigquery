-- ============================================================================
-- PROYECTO: Calidad de Datos en BigQuery (Superstore)
-- ARCHIVO:  02_reglas_calidad.sql
-- OBJETIVO: Auditar las 5 dimensiones de calidad sobre ventas_superstore
-- ============================================================================

-- 1. COMPLETITUD: verifica valores NULL o textos en blanco en columnas críticas
SELECT
  COUNT(*) AS total_registros,
  COUNTIF(row_id IS NULL) AS nulos_row_id,
  COUNTIF(order_id IS NULL OR TRIM(order_id) = '') AS nulos_order_id,
  COUNTIF(order_date IS NULL) AS nulos_order_date,
  COUNTIF(ship_date IS NULL) AS nulos_ship_date,
  COUNTIF(customer_id IS NULL OR TRIM(customer_id) = '') AS nulos_customer_id,
  COUNTIF(product_id IS NULL OR TRIM(product_id) = '') AS nulos_product_id,
  COUNTIF(sales IS NULL) AS nulos_sales,
  COUNTIF(postal_code IS NULL) AS nulos_postal_code
FROM
  `calidad-datos-superstore.superstore_dq.ventas_superstore`;


-- 2. UNICIDAD: detecta líneas duplicadas a nivel de pedido + producto + venta
SELECT
  order_id,
  product_id,
  sales,
  COUNT(*) AS veces_repetido
FROM
  `calidad-datos-superstore.superstore_dq.ventas_superstore`
GROUP BY
  order_id,
  product_id,
  sales
HAVING
  COUNT(*) > 1
ORDER BY
  veces_repetido DESC;


-- 3, 4 y 5. VALIDEZ, CONSISTENCIA Y FORMATO
SELECT
  -- Validez (reglas de negocio)
  COUNTIF(sales <= 0) AS ventas_no_positivas,
  COUNTIF(category NOT IN ('Technology', 'Furniture', 'Office Supplies')) AS categorias_invalidas,
  COUNTIF(segment NOT IN ('Consumer', 'Corporate', 'Home Office')) AS segmentos_invalidos,
  COUNTIF(ship_mode NOT IN ('Standard Class', 'Second Class', 'First Class', 'Same Day')) AS envios_invalidos,

  -- Consistencia (lógica entre fechas)
  COUNTIF(ship_date < order_date) AS envio_antes_de_pedido,
  COUNTIF(order_date > CURRENT_DATE()) AS fechas_futuras,

  -- Formato (estándares de códigos)
  COUNTIF(NOT REGEXP_CONTAINS(order_id, r'^[A-Z]{2}-\d{4}-\d{6}$')) AS formato_invalido_order_id,
  COUNTIF(NOT REGEXP_CONTAINS(customer_id, r'^[A-Z]{2}-\d{5}$')) AS formato_invalido_customer_id,
  COUNTIF(LENGTH(CAST(postal_code AS STRING)) != 5) AS postales_formato_invalido
FROM
  `calidad-datos-superstore.superstore_dq.ventas_superstore`;


-- INSPECCIÓN DE CAUSA RAÍZ: detalle de los customer_id con minúsculas
SELECT
  customer_id,
  customer_name,
  COUNT(*) AS cantidad_filas
FROM
  `calidad-datos-superstore.superstore_dq.ventas_superstore`
WHERE
  NOT REGEXP_CONTAINS(customer_id, r'^[A-Z]{2}-\d{5}$')
GROUP BY
  customer_id,
  customer_name
ORDER BY
  cantidad_filas DESC;