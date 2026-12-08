-- ============================================================================
-- 03_calidad.sql — Diagnóstico, Limpieza y Migración a Tablas Definitivas
-- Curso: Sistemas de Bases de Datos para Ciencia de Datos (UTEM)
-- ============================================================================

-- ============================================================================
-- FASE 1: DIAGNÓSTICO DE CALIDAD EN STAGING (ANTES DE LIMPIAR)
-- ============================================================================
SELECT '1. Especies con espacios o minúsculas' AS regla_calidad,
       COUNT(*) AS registros_afectados
FROM stg_mascota
WHERE especie <> INITCAP(TRIM(especie))

UNION ALL
SELECT '2. Mascotas sin dueño asignado (nulos esperados)',
       COUNT(*)
FROM stg_mascota
WHERE id_dueno IS NULL

UNION ALL
SELECT '3. Atenciones duplicadas por id_atencion',
       COUNT(*) - COUNT(DISTINCT id_atencion)
FROM stg_atencion_ingreso

UNION ALL
SELECT '4. Fechas de ingreso futuras (> CURRENT_TIMESTAMP)',
       COUNT(*)
FROM stg_atencion_ingreso
WHERE fecha_ingreso > CURRENT_TIMESTAMP

UNION ALL
SELECT '5. Detalles de tratamiento con costo negativo',
       COUNT(*)
FROM stg_detalle_tratamiento
WHERE costo_cobrado < 0;

-- ============================================================================
-- FASE 2: LIMPIEZA Y MIGRACIÓN TRANSACCIONAL A TABLAS PRODUCTIVAS
-- ============================================================================
BEGIN;

TRUNCATE TABLE detalle_tratamiento, atencion_ingreso, mascota,
               tratamiento_insumo, veterinario, dueno_tutor, sucursal RESTART IDENTITY CASCADE;

-- 2.1 Catálogos directos (sin anomalías)
INSERT INTO sucursal (id_sucursal, nombre, zona, capacidad_box)
SELECT id_sucursal, TRIM(nombre), TRIM(zona), capacidad_box
FROM stg_sucursal;

INSERT INTO veterinario (id_veterinario, nombre, especialidad, id_sucursal, id_supervisor)
SELECT id_veterinario, TRIM(nombre), TRIM(especialidad), id_sucursal, id_supervisor
FROM stg_veterinario
ORDER BY id_supervisor NULLS FIRST, id_veterinario;

INSERT INTO dueno_tutor (id_dueno, rut_doc, nombre, email, comuna, fecha_registro)
SELECT id_dueno, UPPER(TRIM(rut_doc)), TRIM(nombre), LOWER(TRIM(email)), TRIM(comuna), fecha_registro
FROM stg_dueno_tutor;

INSERT INTO tratamiento_insumo (id_tratamiento, nombre, categoria, precio_base)
SELECT id_tratamiento, TRIM(nombre), TRIM(categoria), precio_base
FROM stg_tratamiento_insumo;

-- 2.2 Limpieza de MASCOTA: normalizar espacios y capitalización en especie/raza/color
INSERT INTO mascota (animal_id, nombre, especie, raza, color, sexo_estado, id_dueno)
SELECT
    TRIM(animal_id),
    NULLIF(TRIM(nombre), ''),
    INITCAP(TRIM(especie)),
    TRIM(raza),
    TRIM(color),
    TRIM(sexo_estado),
    id_dueno
FROM stg_mascota;

-- 2.3 Limpieza de ATENCION_INGRESO:
--     a) Deduplicar id_atencion mediante DISTINCT ON
--     b) Imputar fechas futuras (> CURRENT_TIMESTAMP) con la mediana histórica válida
WITH fecha_mediana AS (
    SELECT TO_TIMESTAMP(
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY EXTRACT(EPOCH FROM fecha_ingreso))
    )::TIMESTAMP AS mediana
    FROM stg_atencion_ingreso
    WHERE fecha_ingreso <= CURRENT_TIMESTAMP
)
INSERT INTO atencion_ingreso (
    id_atencion, animal_id, fecha_ingreso, lugar_hallazgo,
    tipo_ingreso, condicion_ingreso, edad_al_ingreso,
    id_sucursal, id_veterinario, estado_salida
)
SELECT DISTINCT ON (s.id_atencion)
    s.id_atencion,
    TRIM(s.animal_id),
    CASE
        WHEN s.fecha_ingreso > CURRENT_TIMESTAMP THEN fm.mediana
        ELSE s.fecha_ingreso
    END AS fecha_ingreso,
    TRIM(s.lugar_hallazgo),
    TRIM(s.tipo_ingreso),
    TRIM(s.condicion_ingreso),
    TRIM(s.edad_al_ingreso),
    s.id_sucursal,
    s.id_veterinario,
    TRIM(s.estado_salida)
FROM stg_atencion_ingreso s
CROSS JOIN fecha_mediana fm
ORDER BY s.id_atencion, s.fecha_ingreso ASC;

-- 2.4 Limpieza de DETALLE_TRATAMIENTO:
--     Reemplazar costos negativos (< 0) por el precio_base oficial del catálogo
INSERT INTO detalle_tratamiento (id_atencion, id_tratamiento, cantidad, costo_cobrado, dosis_aplicada)
SELECT
    d.id_atencion,
    d.id_tratamiento,
    d.cantidad,
    CASE
        WHEN d.costo_cobrado < 0 THEN t.precio_base
        ELSE d.costo_cobrado
    END AS costo_cobrado,
    COALESCE(TRIM(d.dosis_aplicada), 'Sin especificar')
FROM stg_detalle_tratamiento d
JOIN tratamiento_insumo t ON t.id_tratamiento = d.id_tratamiento;

COMMIT;

-- ============================================================================
-- FASE 3: VERIFICACIÓN POST-LIMPIEZA EN TABLAS DEFINITIVAS
-- ============================================================================
SELECT '1. Especies con espacios o minúsculas (post)' AS verificacion,
       COUNT(*) AS errores_restantes
FROM mascota
WHERE especie <> INITCAP(TRIM(especie))

UNION ALL
SELECT '2. Duplicados en atencion_ingreso (post)',
       COUNT(*) - COUNT(DISTINCT id_atencion)
FROM atencion_ingreso

UNION ALL
SELECT '3. Fechas futuras en atencion_ingreso (post)',
       COUNT(*)
FROM atencion_ingreso
WHERE fecha_ingreso > CURRENT_TIMESTAMP

UNION ALL
SELECT '4. Costos negativos en detalle_tratamiento (post)',
       COUNT(*)
FROM detalle_tratamiento
WHERE costo_cobrado < 0;

-- Conteo final en tablas productivas
SELECT 'sucursal' AS tabla, COUNT(*) AS filas_limpias FROM sucursal
UNION ALL SELECT 'veterinario', COUNT(*) FROM veterinario
UNION ALL SELECT 'dueno_tutor', COUNT(*) FROM dueno_tutor
UNION ALL SELECT 'mascota', COUNT(*) FROM mascota
UNION ALL SELECT 'tratamiento_insumo', COUNT(*) FROM tratamiento_insumo
UNION ALL SELECT 'atencion_ingreso', COUNT(*) FROM atencion_ingreso
UNION ALL SELECT 'detalle_tratamiento', COUNT(*) FROM detalle_tratamiento;