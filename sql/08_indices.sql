SET search_path TO vetaustin, public;

DROP INDEX IF EXISTS idx_atencion_fecha;
DROP INDEX IF EXISTS idx_atencion_sucursal_fecha;
DROP INDEX IF EXISTS idx_atencion_en_tratamiento;
DROP INDEX IF EXISTS idx_mascota_especie_baja_sel;

EXPLAIN ANALYZE SELECT * FROM atencion_ingreso WHERE fecha_ingreso >= '2024-01-01';
CREATE INDEX idx_atencion_fecha ON atencion_ingreso(fecha_ingreso);
EXPLAIN ANALYZE SELECT * FROM atencion_ingreso WHERE fecha_ingreso >= '2024-01-01';

EXPLAIN ANALYZE SELECT COUNT(*) FROM atencion_ingreso WHERE id_sucursal = 4 AND fecha_ingreso >= '2023-01-01';
CREATE INDEX idx_atencion_sucursal_fecha ON atencion_ingreso(id_sucursal, fecha_ingreso);
EXPLAIN ANALYZE SELECT COUNT(*) FROM atencion_ingreso WHERE id_sucursal = 4 AND fecha_ingreso >= '2023-01-01';

EXPLAIN ANALYZE SELECT id_atencion, animal_id FROM atencion_ingreso WHERE estado_salida = 'En Tratamiento';
CREATE INDEX idx_atencion_en_tratamiento ON atencion_ingreso(id_sucursal) WHERE estado_salida = 'En Tratamiento';
EXPLAIN ANALYZE SELECT id_atencion, animal_id FROM atencion_ingreso WHERE estado_salida = 'En Tratamiento';

CREATE INDEX idx_mascota_especie_baja_sel ON mascota(especie);
EXPLAIN ANALYZE SELECT * FROM mascota WHERE especie = 'Dog';
