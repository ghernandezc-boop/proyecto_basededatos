-- ============================================================================
-- 04_consultas.sql — Consultas Analíticas, CTE Recursivo, Ventanas y Triggers
-- Curso: Sistemas de Bases de Datos para Ciencia de Datos (UTEM)
-- ============================================================================

-- ============================================================================
-- 0. ÍNDICES DE RENDIMIENTO PARA CONSULTAS ANALÍTICAS
-- ============================================================================
CREATE INDEX IF NOT EXISTS idx_atencion_fecha ON atencion_ingreso(fecha_ingreso);
CREATE INDEX IF NOT EXISTS idx_atencion_sucursal ON atencion_ingreso(id_sucursal);
CREATE INDEX IF NOT EXISTS idx_atencion_veterinario ON atencion_ingreso(id_veterinario);
CREATE INDEX IF NOT EXISTS idx_mascota_dueno ON mascota(id_dueno);

-- ============================================================================
-- Q1. DESEMPEÑO FINANCIERO Y OPERATIVO POR SUCURSAL (JOIN + AGREGACIÓN)
-- ============================================================================
SELECT
    s.id_sucursal,
    s.nombre AS sucursal,
    s.zona,
    s.capacidad_box,
    COUNT(DISTINCT a.id_atencion) AS total_atenciones,
    COUNT(DISTINCT a.animal_id) AS pacientes_unicos,
    SUM(dt.cantidad * dt.costo_cobrado) AS ingresos_totales_clp,
    ROUND(SUM(dt.cantidad * dt.costo_cobrado) / NULLIF(COUNT(DISTINCT a.id_atencion), 0), 0) AS ticket_promedio_clp
FROM sucursal s
LEFT JOIN atencion_ingreso a ON a.id_sucursal = s.id_sucursal
LEFT JOIN detalle_tratamiento dt ON dt.id_atencion = a.id_atencion
GROUP BY s.id_sucursal, s.nombre, s.zona, s.capacidad_box
ORDER BY ingresos_totales_clp DESC;

-- ============================================================================
-- Q2. JERARQUÍA DE SUPERVISIÓN MÉDICA (CTE RECURSIVO)
-- ============================================================================
WITH RECURSIVE jerarquia_vet AS (
    -- Nivel raíz: jefes médicos sin supervisor
    SELECT
        v.id_veterinario,
        v.nombre,
        v.especialidad,
        v.id_supervisor,
        1 AS nivel_jerarquico,
        v.nombre::TEXT AS cadena_mando
    FROM veterinario v
    WHERE v.id_supervisor IS NULL

    UNION ALL

    -- Nivel subordinado: médicos supervisados
    SELECT
        sub.id_veterinario,
        sub.nombre,
        sub.especialidad,
        sub.id_supervisor,
        jv.nivel_jerarquico + 1,
        jv.cadena_mando || ' -> ' || sub.nombre
    FROM veterinario sub
    JOIN jerarquia_vet jv ON sub.id_supervisor = jv.id_veterinario
)
SELECT
    jv.nivel_jerarquico,
    jv.id_veterinario,
    jv.nombre AS veterinario,
    jv.especialidad,
    jv.cadena_mando,
    COUNT(a.id_atencion) AS atenciones_realizadas
FROM jerarquia_vet jv
LEFT JOIN atencion_ingreso a ON a.id_veterinario = jv.id_veterinario
GROUP BY jv.nivel_jerarquico, jv.id_veterinario, jv.nombre, jv.especialidad, jv.cadena_mando
ORDER BY jv.nivel_jerarquico, atenciones_realizadas DESC;

-- ============================================================================
-- Q3. RANKING DE TRATAMIENTOS POR CATEGORÍA (FUNCIONES VENTANA)
-- ============================================================================
WITH ingresos_tratamiento AS (
    SELECT
        t.categoria,
        t.nombre AS tratamiento,
        COUNT(*) AS veces_aplicado,
        SUM(dt.cantidad) AS unidades_totales,
        SUM(dt.cantidad * dt.costo_cobrado) AS recaudacion_clp
    FROM tratamiento_insumo t
    JOIN detalle_tratamiento dt ON dt.id_tratamiento = t.id_tratamiento
    GROUP BY t.categoria, t.nombre
)
SELECT
    categoria,
    tratamiento,
    veces_aplicado,
    recaudacion_clp,
    RANK() OVER (PARTITION BY categoria ORDER BY recaudacion_clp DESC) AS ranking_categoria,
    ROUND(
        100.0 * recaudacion_clp / SUM(recaudacion_clp) OVER (),
        2
    ) AS pct_ingreso_total
FROM ingresos_tratamiento
ORDER BY recaudacion_clp DESC;

-- ============================================================================
-- Q4. TENDENCIA ANUAL Y PROMEDIO MÓVIL DE INGRESOS (WINDOW FRAME)
-- ============================================================================
WITH ingresos_anuales AS (
    SELECT
        EXTRACT(YEAR FROM a.fecha_ingreso)::INT AS anio,
        COUNT(DISTINCT a.id_atencion) AS atenciones,
        SUM(dt.cantidad * dt.costo_cobrado) AS ingresos_clp
    FROM atencion_ingreso a
    JOIN detalle_tratamiento dt ON dt.id_atencion = a.id_atencion
    GROUP BY EXTRACT(YEAR FROM a.fecha_ingreso)
)
SELECT
    anio,
    atenciones,
    ingresos_clp,
    ROUND(
        AVG(ingresos_clp) OVER (ORDER BY anio ROWS BETWEEN 2 PRECEDING AND CURRENT ROW),
        0
    ) AS promedio_movil_3_anios
FROM ingresos_anuales
ORDER BY anio;

-- ============================================================================
-- Q5. INDICADORES DE ADOPCIÓN Y SALIDA POR ESPECIE (FILTER CLAUSE)
-- ============================================================================
SELECT
    m.especie,
    COUNT(a.id_atencion) AS total_ingresos,
    COUNT(*) FILTER (WHERE a.estado_salida = 'Adoptado') AS adoptados,
    COUNT(*) FILTER (WHERE a.estado_salida LIKE 'Devuelto a Due%') AS devueltos,
    COUNT(*) FILTER (WHERE a.estado_salida = 'Transferido') AS transferidos,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE a.estado_salida = 'Adoptado') / NULLIF(COUNT(a.id_atencion), 0),
        2
    ) AS tasa_adopcion_pct
FROM mascota m
JOIN atencion_ingreso a ON a.animal_id = m.animal_id
GROUP BY m.especie
ORDER BY total_ingresos DESC;

-- ============================================================================
-- Q6. VISTA ANALÍTICA DE TUTORES (BASE PARA ANÁLISIS / MODELADO EN PYTHON)
-- ============================================================================
CREATE OR REPLACE VIEW vw_perfil_analitico_tutores AS
SELECT
    d.id_dueno,
    d.rut_doc,
    d.nombre AS tutor,
    d.comuna,
    d.fecha_registro,
    COUNT(DISTINCT m.animal_id) AS cant_mascotas,
    COUNT(DISTINCT a.id_atencion) AS total_visitas,
    COALESCE(SUM(dt.cantidad * dt.costo_cobrado), 0) AS gasto_total_clp,
    ROUND(
        COALESCE(SUM(dt.cantidad * dt.costo_cobrado), 0) / NULLIF(COUNT(DISTINCT a.id_atencion), 0),
        0
    ) AS gasto_promedio_visita_clp,
    MAX(a.fecha_ingreso) AS ultima_visita
FROM dueno_tutor d
LEFT JOIN mascota m ON m.id_dueno = d.id_dueno
LEFT JOIN atencion_ingreso a ON a.animal_id = m.animal_id
LEFT JOIN detalle_tratamiento dt ON dt.id_atencion = a.id_atencion
GROUP BY d.id_dueno, d.rut_doc, d.nombre, d.comuna, d.fecha_registro;

-- Muestra de los 10 tutores con mayor gasto histórico
SELECT *
FROM vw_perfil_analitico_tutores
ORDER BY gasto_total_clp DESC
LIMIT 10;

-- ============================================================================
-- 7. TRIGGER DE AUDITORÍA SOBRE CAMBIOS DE ESTADO EN ATENCION_INGRESO
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_auditar_cambio_estado()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.estado_salida IS DISTINCT FROM OLD.estado_salida THEN
        INSERT INTO auditoria_atenciones (id_atencion, estado_anterior, estado_nuevo)
        VALUES (OLD.id_atencion, OLD.estado_salida, NEW.estado_salida);
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_auditoria_estado_atencion ON atencion_ingreso;

CREATE TRIGGER trg_auditoria_estado_atencion
AFTER UPDATE ON atencion_ingreso
FOR EACH ROW
EXECUTE FUNCTION fn_auditar_cambio_estado();

-- Prueba controlada del Trigger (actualizamos 1 registro y consultamos auditoría)
UPDATE atencion_ingreso
SET estado_salida = 'Adoptado'
WHERE id_atencion = 1 AND estado_salida <> 'Adoptado';

SELECT * FROM auditoria_atenciones;