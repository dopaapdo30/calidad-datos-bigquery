-- Consulta exploratoria en BigQuery: resumen por categoría y chequeo inicial de calidad
SELECT
  category,                                                      -- Categoría del producto
  COUNT(*) AS total_filas,                                       -- Total de registros en la categoría
  COUNT(DISTINCT order_id) AS pedidos_unicos,                    -- Pedidos distintos (sin contar líneas repetidas)
  ROUND(SUM(sales), 2) AS ventas_totales,                        -- Venta acumulada con 2 decimales
  -- SAFE_DIVIDE: función de BigQuery que evita el error "división por cero"
  ROUND(SAFE_DIVIDE(SUM(sales), COUNT(DISTINCT order_id)), 2) AS ticket_promedio,
  -- COUNTIF: cuenta cuántas filas cumplen una condición lógica
  COUNTIF(postal_code IS NULL) AS postales_nulos,
  COUNTIF(LENGTH(CAST(postal_code AS STRING)) < 5) AS postales_sin_cero_inicial
FROM
  `calidad-datos-superstore.superstore_dq.ventas_superstore`     -- Ruta completa obligatoria entre comillas invertidas (`)
GROUP BY
  category
ORDER BY
  ventas_totales DESC;