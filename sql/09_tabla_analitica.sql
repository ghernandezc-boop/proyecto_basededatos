SET search_path TO vetaustin, public;

CREATE OR REPLACE VIEW vw_perfil_analitico_tutores AS
WITH base_tutores AS (
    SELECT d.id_dueno,
           d.rut_doc,
           d.nombre,
           d.comuna,
           (CURRENT_DATE - d.fecha_registro) AS antiguedad_dias,
           COUNT(DISTINCT m.animal_id) AS total_mascotas,
           COUNT(DISTINCT a.id_atencion) AS total_visitas,
           COALESCE(SUM(dt.cantidad * dt.costo_cobrado), 0) AS gasto_total_clp,
           ROUND(COALESCE(SUM(dt.cantidad * dt.costo_cobrado), 0) / NULLIF(COUNT(DISTINCT a.id_atencion), 0), 0) AS ticket_promedio_clp,
           COALESCE(EXTRACT(DAY FROM (CURRENT_TIMESTAMP - MAX(a.fecha_ingreso)))::INT, 9999) AS recencia_dias,
           COUNT(*) FILTER (WHERE ti.categoria = 'Prevención') AS cant_preventivos,
           CASE WHEN COUNT(*) FILTER (WHERE ti.categoria = 'Cirugía') > 0 THEN 1 ELSE 0 END AS flag_cirugia
    FROM dueno_tutor d
    LEFT JOIN mascota m ON d.id_dueno = m.id_dueno
    LEFT JOIN atencion_ingreso a ON m.animal_id = a.animal_id
    LEFT JOIN detalle_tratamiento dt ON a.id_atencion = dt.id_atencion
    LEFT JOIN tratamiento_insumo ti ON dt.id_tratamiento = ti.id_tratamiento
    GROUP BY d.id_dueno, d.rut_doc, d.nombre, d.comuna, d.fecha_registro
)
SELECT *,
       CASE
           WHEN total_visitas = 0 THEN 'Sin visitas'
           WHEN gasto_total_clp >= 600000 THEN 'VIP'
           WHEN gasto_total_clp >= 250000 THEN 'Frecuente'
           ELSE 'Básico'
       END AS segmento_valor
FROM base_tutores;
