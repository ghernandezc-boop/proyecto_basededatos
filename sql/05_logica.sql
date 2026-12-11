SET search_path TO vetaustin, public;

CREATE OR REPLACE VIEW vw_resumen_gerencial_sedes AS
SELECT s.nombre AS sucursal,
       s.zona,
       COUNT(DISTINCT a.id_atencion) AS atenciones_totales,
       SUM(dt.cantidad * dt.costo_cobrado) AS facturacion_clp
FROM sucursal s
JOIN atencion_ingreso a ON s.id_sucursal = a.id_sucursal
JOIN detalle_tratamiento dt ON a.id_atencion = dt.id_atencion
GROUP BY s.nombre, s.zona;

DROP MATERIALIZED VIEW IF EXISTS mv_metricas_mensuales;
CREATE MATERIALIZED VIEW mv_metricas_mensuales AS
SELECT DATE_TRUNC('month', a.fecha_ingreso)::DATE AS mes,
       COUNT(DISTINCT a.id_atencion) AS total_atenciones,
       SUM(dt.cantidad * dt.costo_cobrado) AS ingresos_clp
FROM atencion_ingreso a
JOIN detalle_tratamiento dt ON a.id_atencion = dt.id_atencion
GROUP BY 1
ORDER BY 1;

REFRESH MATERIALIZED VIEW mv_metricas_mensuales;

CREATE OR REPLACE FUNCTION fn_gasto_total_tutor(p_id_dueno INT)
RETURNS NUMERIC AS $$
DECLARE
    v_total NUMERIC;
BEGIN
    SELECT COALESCE(SUM(dt.cantidad * dt.costo_cobrado), 0)
    INTO v_total
    FROM mascota m
    JOIN atencion_ingreso a ON m.animal_id = a.animal_id
    JOIN detalle_tratamiento dt ON a.id_atencion = dt.id_atencion
    WHERE m.id_dueno = p_id_dueno;
    RETURN v_total;
END;
$$ LANGUAGE plpgsql;

SELECT fn_gasto_total_tutor(1) AS gasto_tutor_1;

CREATE OR REPLACE PROCEDURE sp_registrar_atencion_completa(
    p_id_atencion INT,
    p_animal_id VARCHAR,
    p_id_sucursal INT,
    p_id_veterinario INT,
    p_condicion VARCHAR,
    p_id_tratamiento INT,
    p_cantidad INT
)
LANGUAGE plpgsql AS $$
DECLARE
    v_precio NUMERIC;
BEGIN
    SELECT precio_base INTO v_precio FROM tratamiento_insumo WHERE id_tratamiento = p_id_tratamiento;
    IF v_precio IS NULL THEN
        RAISE EXCEPTION 'Tratamiento % no existe en el catálogo.', p_id_tratamiento;
    END IF;

    INSERT INTO atencion_ingreso(id_atencion, animal_id, id_sucursal, id_veterinario, fecha_ingreso, condicion_ingreso, edad_al_ingreso, estado_salida)
    VALUES (p_id_atencion, p_animal_id, p_id_sucursal, p_id_veterinario, CURRENT_TIMESTAMP, p_condicion, '2 years', 'En Tratamiento');

    INSERT INTO detalle_tratamiento(id_atencion, id_tratamiento, cantidad, costo_cobrado, dosis_aplicada)
    VALUES (p_id_atencion, p_id_tratamiento, p_cantidad, v_precio, 'Dosis estándar');
END;
$$;

CALL sp_registrar_atencion_completa(999991, (SELECT animal_id FROM mascota LIMIT 1), 1, 1, 'Normal', 1, 1);
DELETE FROM atencion_ingreso WHERE id_atencion = 999991;

CREATE OR REPLACE FUNCTION fn_auditar_cambio_estado()
RETURNS TRIGGER AS $$
BEGIN
    IF OLD.estado_salida IS DISTINCT FROM NEW.estado_salida THEN
        INSERT INTO auditoria_atenciones(id_atencion, estado_anterior, estado_nuevo, usuario_bd, fecha_cambio)
        VALUES (NEW.id_atencion, OLD.estado_salida, NEW.estado_salida, CURRENT_USER, CURRENT_TIMESTAMP);
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_auditoria_estado_atencion ON atencion_ingreso;
CREATE TRIGGER trg_auditoria_estado_atencion
AFTER UPDATE ON atencion_ingreso
FOR EACH ROW EXECUTE FUNCTION fn_auditar_cambio_estado();

UPDATE atencion_ingreso SET estado_salida = 'Adoptado' WHERE id_atencion = (SELECT id_atencion FROM atencion_ingreso LIMIT 1);
SELECT * FROM auditoria_atenciones ORDER BY id_auditoria DESC LIMIT 1;
