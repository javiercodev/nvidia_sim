-- Base de datos de NVIDIA.
-- AVISO: borra la base de datos si ya existe.

DROP DATABASE IF EXISTS nvidia_sim;

CREATE DATABASE IF NOT EXISTS nvidia_sim
	CHARACTER SET utf8mb4
	COLLATE utf8mb4_unicode_ci;

USE nvidia_sim;

-- Tablas:

-- Catálogo de chips que vende la empresa:
CREATE TABLE chips(
	id				INT				NOT NULL AUTO_INCREMENT,
	sku				VARCHAR(30)		NOT NULL,
	nombre			VARCHAR(80)		NOT NULL,
	segmento		VARCHAR(30)		NOT NULL,
	arquitectura	VARCHAR(30)		NOT NULL,	-- Ada Lovelace, Blackwell, Vera Rubin, ...
	nodo_nm			INT				NOT NULL,	-- Nodo de fabricación en nanómetros.
	memoria_gb		INT				NOT NULL,
	tipo_memoria	VARCHAR(10)		NOT NULL,
	tdp_w			INT				NOT NULL,	-- Consumo térmico en vatios.
	precio_lista	DECIMAL(10,2)	NOT NULL,
	estado			VARCHAR(15)		NOT NULL DEFAULT 'desarrollo',

	CONSTRAINT	pk_chips				PRIMARY KEY (id),
	CONSTRAINT	uq_chips_sku			UNIQUE (sku),
	CONSTRAINT	chk_chips_segmento		CHECK (segmento IN ('gaming', 'centro_de_datos', 'redes', 'automocion', 'visualizacion_profesional')),
	CONSTRAINT	chk_chips_tipo_memoria	CHECK (tipo_memoria IN ('gddr6', 'gddr6x', 'gddr7', 'hbm3', 'hbm3e', 'hbm4')),
	CONSTRAINT	chk_chips_estado		CHECK (estado IN ('desarrollo', 'activo', 'fin_de_vida')),
	CONSTRAINT	chk_chips_nodo			CHECK (nodo_nm > 0),
	CONSTRAINT	chk_chips_memoria		CHECK (memoria_gb > 0),
	CONSTRAINT	chk_chips_tdp			CHECK (tdp_w > 0),
	CONSTRAINT	chk_chips_precio		CHECK (precio_lista > 0)
) ENGINE = InnoDB;

-- Fundiciones (fabrican las obleas), empresas de encapsulado y fabricantes de memoria:
CREATE TABLE proveedores(
	id		INT				NOT NULL AUTO_INCREMENT,
	nombre	VARCHAR(100)	NOT NULL,
	tipo	VARCHAR(15)		NOT NULL,
	pais	VARCHAR(60)		NOT NULL,

	CONSTRAINT	pk_proveedores			PRIMARY KEY (id),
	CONSTRAINT	uq_proveedores_nombre	UNIQUE (nombre),
	CONSTRAINT	chk_proveedores_tipo	CHECK (tipo IN ('fundicion', 'encapsulado', 'memoria'))
) ENGINE = InnoDB;

-- Lotes de obleas fabricados por una fundición. El rendimiento se calcula solo:
CREATE TABLE lotes(
	id					INT				NOT NULL AUTO_INCREMENT,
	codigo				VARCHAR(20)		NOT NULL,
	proveedor_id		INT				NOT NULL,	-- Debe ser una fundición.
	chip_id				INT				NOT NULL,
	fecha_recepcion		DATE			NOT NULL,
	obleas_recibidas	INT				NOT NULL,
	dies_por_oblea		INT				NOT NULL,
	dies_buenos			INT				NOT NULL,
	precio_oblea		DECIMAL(10,2)	NOT NULL,
	rendimiento_pct		DECIMAL(5,2)	GENERATED ALWAYS AS (ROUND(dies_buenos * 100 / (obleas_recibidas * dies_por_oblea), 2)) STORED,

	CONSTRAINT	pk_lotes				PRIMARY KEY (id),
	CONSTRAINT	uq_lotes_codigo			UNIQUE (codigo),
	CONSTRAINT	chk_lotes_obleas		CHECK (obleas_recibidas > 0 AND dies_por_oblea > 0),
	CONSTRAINT	chk_lotes_dies_buenos	CHECK (dies_buenos >= 0 AND dies_buenos <= obleas_recibidas * dies_por_oblea),
	CONSTRAINT	chk_lotes_precio		CHECK (precio_oblea > 0),
	CONSTRAINT	fk_lotes_proveedor
		FOREIGN KEY (proveedor_id) REFERENCES proveedores (id)
			ON UPDATE RESTRICT
			ON DELETE RESTRICT,
	CONSTRAINT	fk_lotes_chip
		FOREIGN KEY (chip_id) REFERENCES chips (id)
			ON UPDATE RESTRICT
			ON DELETE RESTRICT
) ENGINE = InnoDB;

CREATE TABLE clientes(
	id		INT				NOT NULL AUTO_INCREMENT,
	nombre	VARCHAR(120)	NOT NULL,
	tipo	VARCHAR(15)		NOT NULL,
	pais	VARCHAR(60)		NOT NULL,

	CONSTRAINT	pk_clientes			PRIMARY KEY (id),
	CONSTRAINT	uq_clientes_nombre	UNIQUE (nombre),
	CONSTRAINT	chk_clientes_tipo	CHECK (tipo IN ('oem', 'hiperescalar', 'distribuidor', 'gobierno'))
) ENGINE = InnoDB;

CREATE TABLE pedidos(
	id			INT			NOT NULL AUTO_INCREMENT,
	cliente_id	INT			NOT NULL,
	fecha		DATE		NOT NULL,
	estado		VARCHAR(20)	NOT NULL DEFAULT 'confirmado',

	CONSTRAINT	pk_pedidos			PRIMARY KEY (id),
	CONSTRAINT	chk_pedidos_estado	CHECK (estado IN ('confirmado', 'enviado_parcial', 'enviado', 'cancelado')),
	CONSTRAINT	fk_pedidos_cliente
		FOREIGN KEY (cliente_id) REFERENCES clientes (id)
			ON UPDATE RESTRICT
			ON DELETE RESTRICT
) ENGINE = InnoDB;

CREATE TABLE lineas_pedido(
	id				INT				NOT NULL AUTO_INCREMENT,
	pedido_id		INT				NOT NULL,
	chip_id			INT				NOT NULL,
	cantidad		INT				NOT NULL,
	precio_unitario	DECIMAL(10,2)	NOT NULL,
	descuento_pct	DECIMAL(5,2)	NOT NULL DEFAULT 0,
	total_linea		DECIMAL(14,2)	GENERATED ALWAYS AS (ROUND(cantidad * precio_unitario * (1 - descuento_pct / 100), 2)) STORED,

	CONSTRAINT	pk_lineas_pedido				PRIMARY KEY (id),
	CONSTRAINT	uq_lineas_pedido_pedido_chip	UNIQUE (pedido_id, chip_id),
	CONSTRAINT	chk_lineas_pedido_cantidad		CHECK (cantidad > 0),
	CONSTRAINT	chk_lineas_pedido_precio		CHECK (precio_unitario >= 0),
	CONSTRAINT	chk_lineas_pedido_descuento		CHECK (descuento_pct BETWEEN 0 AND 100),
	CONSTRAINT	fk_lineas_pedido_pedido
		FOREIGN KEY (pedido_id) REFERENCES pedidos (id)
			ON UPDATE RESTRICT
			ON DELETE RESTRICT,
	CONSTRAINT	fk_lineas_pedido_chip
		FOREIGN KEY (chip_id) REFERENCES chips (id)
			ON UPDATE RESTRICT
			ON DELETE RESTRICT
) ENGINE = InnoDB;

-- Cada envío indica de qué lote salen los chips (trazabilidad):
CREATE TABLE envios(
	id				INT		NOT NULL AUTO_INCREMENT,
	linea_pedido_id	INT		NOT NULL,
	lote_id			INT		NOT NULL,
	fecha_envio		DATE	NOT NULL,
	cantidad		INT		NOT NULL,

	CONSTRAINT	pk_envios			PRIMARY KEY (id),
	CONSTRAINT	chk_envios_cantidad	CHECK (cantidad > 0),
	CONSTRAINT	fk_envios_linea_pedido
		FOREIGN KEY (linea_pedido_id) REFERENCES lineas_pedido (id)
			ON UPDATE RESTRICT
			ON DELETE RESTRICT,
	CONSTRAINT	fk_envios_lote
		FOREIGN KEY (lote_id) REFERENCES lotes (id)
			ON UPDATE RESTRICT
			ON DELETE RESTRICT
) ENGINE = InnoDB;

-- Devoluciones (RMA): se pueden rastrear hasta el lote de obleas de origen:
CREATE TABLE devoluciones(
	id				INT			NOT NULL AUTO_INCREMENT,
	envio_id		INT			NOT NULL,
	fecha_apertura	DATE		NOT NULL,
	motivo			VARCHAR(25)	NOT NULL,
	unidades		INT			NOT NULL,
	estado			VARCHAR(15)	NOT NULL DEFAULT 'abierta',

	CONSTRAINT	pk_devoluciones				PRIMARY KEY (id),
	CONSTRAINT	chk_devoluciones_motivo		CHECK (motivo IN ('defecto_de_fabrica', 'fallo_termico', 'error_memoria', 'rendimiento', 'otro')),
	CONSTRAINT	chk_devoluciones_estado		CHECK (estado IN ('abierta', 'en_analisis', 'reemplazada', 'reembolsada', 'rechazada')),
	CONSTRAINT	chk_devoluciones_unidades	CHECK (unidades > 0),
	CONSTRAINT	fk_devoluciones_envio
		FOREIGN KEY (envio_id) REFERENCES envios (id)
			ON UPDATE RESTRICT
			ON DELETE RESTRICT
) ENGINE = InnoDB;