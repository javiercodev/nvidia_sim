USE nvidia_sim;

-- 1. Rendimiento (yield) medio por chip y fundición.
SELECT
	c.nombre                      AS chip,
	p.nombre                      AS fundicion,
	COUNT(l.id)                   AS lotes,
	ROUND(AVG(l.rendimiento_pct), 2) AS rendimiento_medio_pct,
	MIN(l.rendimiento_pct)        AS peor_lote_pct,
	MAX(l.rendimiento_pct)        AS mejor_lote_pct
FROM lotes AS l
JOIN chips AS c       ON c.id = l.chip_id
JOIN proveedores AS p ON p.id = l.proveedor_id
GROUP BY c.id, c.nombre, p.id, p.nombre
ORDER BY rendimiento_medio_pct ASC;

-- 2. Ventas por segmento y su peso sobre el total.
SELECT
	c.segmento,
	SUM(lp.cantidad)    AS unidades,
	SUM(lp.total_linea) AS ventas,
	ROUND(100 * SUM(lp.total_linea) / SUM(SUM(lp.total_linea)) OVER (), 1) AS porcentaje_del_total
FROM lineas_pedido AS lp
JOIN pedidos AS pe ON pe.id = lp.pedido_id
JOIN chips AS c    ON c.id = lp.chip_id
WHERE pe.estado <> 'cancelado'
GROUP BY c.segmento
ORDER BY ventas DESC;

-- 3. Los 5 clientes que más compran.
SELECT
	cl.nombre,
	cl.tipo,
	cl.pais,
	COUNT(DISTINCT pe.id) AS pedidos,
	SUM(lp.total_linea)   AS facturacion
FROM clientes AS cl
JOIN pedidos AS pe       ON pe.cliente_id = cl.id
JOIN lineas_pedido AS lp ON lp.pedido_id = pe.id
WHERE pe.estado <> 'cancelado'
GROUP BY cl.id, cl.nombre, cl.tipo, cl.pais
ORDER BY facturacion DESC
LIMIT 5;

-- 4. Trazabilidad: tasa de devoluciones por lote de obleas.
WITH enviado AS (
	SELECT lote_id, SUM(cantidad) AS unidades_enviadas
	FROM envios
	GROUP BY lote_id
),
devuelto AS (
	SELECT e.lote_id, SUM(d.unidades) AS unidades_devueltas
	FROM devoluciones AS d
	JOIN envios AS e ON e.id = d.envio_id
	GROUP BY e.lote_id
)
SELECT
	l.codigo                                  AS lote,
	c.nombre                                  AS chip,
	p.nombre                                  AS fundicion,
	l.rendimiento_pct,
	en.unidades_enviadas,
	IFNULL(de.unidades_devueltas, 0)          AS unidades_devueltas,
	ROUND(100 * IFNULL(de.unidades_devueltas, 0) / en.unidades_enviadas, 2) AS tasa_devolucion_pct
FROM lotes AS l
JOIN chips AS c       ON c.id = l.chip_id
JOIN proveedores AS p ON p.id = l.proveedor_id
JOIN enviado AS en    ON en.lote_id = l.id
LEFT JOIN devuelto AS de ON de.lote_id = l.id
ORDER BY tasa_devolucion_pct DESC
LIMIT 10;

-- 5. Coste de las obleas por die bueno de cada chip.
SELECT
	c.nombre                                  AS chip,
	SUM(l.obleas_recibidas)                   AS obleas,
	SUM(l.dies_buenos)                        AS dies_buenos,
	SUM(l.obleas_recibidas * l.precio_oblea)  AS coste_obleas,
	ROUND(SUM(l.obleas_recibidas * l.precio_oblea) / SUM(l.dies_buenos), 2) AS coste_por_die_bueno
FROM lotes AS l
JOIN chips AS c ON c.id = l.chip_id
GROUP BY c.id, c.nombre
ORDER BY coste_por_die_bueno DESC;

-- 6. Evolución trimestral de las ventas.
WITH trimestral AS (
	SELECT
		YEAR(pe.fecha)    AS anio,
		QUARTER(pe.fecha) AS trimestre,
		SUM(lp.total_linea) AS ventas
	FROM pedidos AS pe
	JOIN lineas_pedido AS lp ON lp.pedido_id = pe.id
	WHERE pe.estado <> 'cancelado'
	GROUP BY YEAR(pe.fecha), QUARTER(pe.fecha)
)
SELECT
	anio,
	trimestre,
	ventas,
	LAG(ventas) OVER (ORDER BY anio, trimestre) AS ventas_trimestre_anterior,
	ROUND(100 * (ventas - LAG(ventas) OVER (ORDER BY anio, trimestre))
				/ LAG(ventas) OVER (ORDER BY anio, trimestre), 1) AS variacion_pct
FROM trimestral
ORDER BY anio, trimestre;