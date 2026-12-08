-- ============================================================================
-- 02_carga.sql — Carga masiva desde CSV a tablas Staging (stg_*)
-- Nota: Ejecutar siempre desde la raíz del proyecto para respetar rutas relativas.
-- ============================================================================

DROP TABLE IF EXISTS stg_detalle_tratamiento;
DROP TABLE IF EXISTS stg_atencion_ingreso;
DROP TABLE IF EXISTS stg_mascota;
DROP TABLE IF EXISTS stg_dueno_tutor;
DROP TABLE IF EXISTS stg_veterinario;
DROP TABLE IF EXISTS stg_tratamiento_insumo;
DROP TABLE IF EXISTS stg_sucursal;

-- Creación de tablas staging (espejo de los archivos CSV)
CREATE TABLE stg_sucursal (LIKE sucursal);
CREATE TABLE stg_veterinario (LIKE veterinario);
CREATE TABLE stg_dueno_tutor (LIKE dueno_tutor);
CREATE TABLE stg_mascota (LIKE mascota);
CREATE TABLE stg_tratamiento_insumo (LIKE tratamiento_insumo);
CREATE TABLE stg_atencion_ingreso (LIKE atencion_ingreso);
CREATE TABLE stg_detalle_tratamiento (
    id_atencion    INT,
    id_tratamiento INT,
    cantidad       INT,
    costo_cobrado  NUMERIC(10, 2),
    dosis_aplicada VARCHAR(60)
);

-- Carga masiva usando \copy (cliente psql)
\copy stg_sucursal FROM 'datos/sucursales.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy stg_veterinario FROM 'datos/veterinarios.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy stg_dueno_tutor FROM 'datos/duenos.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy stg_mascota FROM 'datos/mascotas.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy stg_tratamiento_insumo FROM 'datos/tratamientos.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy stg_atencion_ingreso FROM 'datos/atenciones.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy stg_detalle_tratamiento FROM 'datos/detalle_tratamientos.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

-- Verificación rápida de filas cargadas en staging
SELECT 'stg_sucursal' AS tabla, COUNT(*) AS filas FROM stg_sucursal
UNION ALL SELECT 'stg_veterinario', COUNT(*) FROM stg_veterinario
UNION ALL SELECT 'stg_dueno_tutor', COUNT(*) FROM stg_dueno_tutor
UNION ALL SELECT 'stg_mascota', COUNT(*) FROM stg_mascota
UNION ALL SELECT 'stg_tratamiento_insumo', COUNT(*) FROM stg_tratamiento_insumo
UNION ALL SELECT 'stg_atencion_ingreso', COUNT(*) FROM stg_atencion_ingreso
UNION ALL SELECT 'stg_detalle_tratamiento', COUNT(*) FROM stg_detalle_tratamiento;