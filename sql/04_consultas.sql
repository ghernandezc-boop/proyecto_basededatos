SET search_path TO vetaustin, public;

-- Q01: Rendimiento financiero y operativo por sucursal (JOIN de 3+ tablas)
SELECT s.nombre AS sucursal, s.zona, s.capacidad_box,
       COUNT(DISTINCT a.id_atencion) AS total_atenciones,
       COALESCE(SUM(dt.cantidad * dt.costo_cobrado), 0) AS ingresos_clp,
       ROUND(COALESCE(SUM(dt.cantidad * dt.costo_cobrado), 0) / NULLIF(COUNT(DISTINCT a.id_atencion), 0), 0) AS ticket_promedio
FROM sucursal s
JOIN atencion_ingreso a ON s.id_sucursal = a.id_sucursal
JOIN detalle_tratamiento dt ON a.id_atencion = dt.id_atencion
GROUP BY s.id_sucursal, s.nombre, s.zona, s.capacidad_box
ORDER BY ingresos_clp DESC;

-- Q02: Jerarquía médica y carga asistencial (CTE Recursivo)
WITH RECURSIVE jerarquia_medica AS (
    SELECT id_veterinario, nombre, especialidad, id_supervisor,
           1 AS nivel, nombre::TEXT AS cadena_mando
    FROM veterinario WHERE id_supervisor IS NULL
    UNION ALL
    SELECT v.id_veterinario, v.nombre, v.especialidad, v.id_supervisor,
           jm.nivel + 1, jm.cadena_mando || ' -> ' || v.nombre
    FROM veterinario v
    JOIN jerarquia_medica jm ON v.id_supervisor = jm.id_veterinario
)
SELECT jm.nivel, jm.cadena_mando, jm.especialidad, COUNT(a.id_atencion) AS total_atenciones
FROM jerarquia_medica jm
LEFT JOIN atencion_ingreso a ON jm.id_veterinario = a.id_veterinario
GROUP BY jm.nivel, jm.cadena_mando, jm.especialidad
ORDER BY jm.nivel, total_atenciones DESC;

-- Q03: Ranking de tratamientos por categoría y participación global (Ventanas RANK y SUM OVER)
SELECT ti.categoria, ti.nombre AS tratamiento,
       COUNT(*) AS veces_aplicado,
       SUM(dt.cantidad * dt.costo_cobrado) AS recaudacion_clp,
       RANK() OVER (PARTITION BY ti.categoria ORDER BY SUM(dt.cantidad * dt.costo_cobrado) DESC) AS ranking_categoria,
       ROUND(100.0 * SUM(dt.cantidad * dt.costo_cobrado) / SUM(SUM(dt.cantidad * dt.costo_cobrado)) OVER (), 2) AS pct_ingreso_total
FROM tratamiento_insumo ti
JOIN detalle_tratamiento dt ON ti.id_tratamiento = dt.id_tratamiento
GROUP BY ti.categoria, ti.nombre
ORDER BY recaudacion_clp DESC;

-- Q04: Evolución anual y promedio móvil trienal (Ventana deslizante AVG OVER)
WITH resumen_anual AS (
    SELECT EXTRACT(YEAR FROM a.fecha_ingreso)::INT AS anio,
           COUNT(DISTINCT a.id_atencion) AS atenciones,
           SUM(dt.cantidad * dt.costo_cobrado) AS ingresos_clp
    FROM atencion_ingreso a
    JOIN detalle_tratamiento dt ON a.id_atencion = dt.id_atencion
    GROUP BY 1
)
SELECT anio, atenciones, ingresos_clp,
       ROUND(AVG(ingresos_clp) OVER (ORDER BY anio ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 0) AS promedio_movil_3a
FROM resumen_anual
ORDER BY anio;

-- Q05: Tasa de adopción y egreso por especie (Agregación condicional FILTER)
SELECT m.especie,
       COUNT(*) AS total_ingresos,
       COUNT(*) FILTER (WHERE a.estado_salida = 'Adoptado') AS adoptados,
       ROUND(100.0 * COUNT(*) FILTER (WHERE a.estado_salida = 'Adoptado') / COUNT(*), 2) AS tasa_adopcion_pct
FROM mascota m
JOIN atencion_ingreso a ON m.animal_id = a.animal_id
GROUP BY m.especie
ORDER BY total_ingresos DESC;

-- Q06: Tutores registrados sin atenciones clínicas asociadas (LEFT JOIN para encontrar ausentes)
SELECT d.id_dueno, d.rut_doc, d.nombre, d.comuna, d.fecha_registro
FROM dueno_tutor d
LEFT JOIN mascota m ON d.id_dueno = m.id_dueno
LEFT JOIN atencion_ingreso a ON m.animal_id = a.animal_id
WHERE a.id_atencion IS NULL
ORDER BY d.fecha_registro;

-- Q07: Tutores de alta frecuencia y alto gasto (JOIN 4 tablas + GROUP BY + HAVING)
SELECT d.id_dueno, d.nombre, d.comuna,
       COUNT(DISTINCT m.animal_id) AS mascotas,
       COUNT(DISTINCT a.id_atencion) AS visitas,
       SUM(dt.cantidad * dt.costo_cobrado) AS gasto_total_clp
FROM dueno_tutor d
JOIN mascota m ON d.id_dueno = m.id_dueno
JOIN atencion_ingreso a ON m.animal_id = a.animal_id
JOIN detalle_tratamiento dt ON a.id_atencion = dt.id_atencion
GROUP BY d.id_dueno, d.nombre, d.comuna
HAVING COUNT(DISTINCT a.id_atencion) >= 10 AND SUM(dt.cantidad * dt.costo_cobrado) > 1200000
ORDER BY gasto_total_clp DESC;

-- Q08: Pacientes atendidos que nunca recibieron cirugía (Subconsulta NOT EXISTS)
SELECT m.animal_id, m.nombre AS mascota, m.especie, m.raza
FROM mascota m
WHERE EXISTS (SELECT 1 FROM atencion_ingreso a WHERE a.animal_id = m.animal_id)
  AND NOT EXISTS (
      SELECT 1
      FROM atencion_ingreso a
      JOIN detalle_tratamiento dt ON a.id_atencion = dt.id_atencion
      JOIN tratamiento_insumo ti ON dt.id_tratamiento = ti.id_tratamiento
      WHERE a.animal_id = m.animal_id AND ti.categoria = 'Cirugía'
  )
LIMIT 20;

-- Q09: Tutores activos en 2023 que no regresaron en 2024 (Operador de conjuntos EXCEPT)
SELECT DISTINCT d.id_dueno, d.nombre, d.comuna
FROM dueno_tutor d
JOIN mascota m ON d.id_dueno = m.id_dueno
JOIN atencion_ingreso a ON m.animal_id = a.animal_id
WHERE EXTRACT(YEAR FROM a.fecha_ingreso) = 2023
EXCEPT
SELECT DISTINCT d.id_dueno, d.nombre, d.comuna
FROM dueno_tutor d
JOIN mascota m ON d.id_dueno = m.id_dueno
JOIN atencion_ingreso a ON m.animal_id = a.animal_id
WHERE EXTRACT(YEAR FROM a.fecha_ingreso) = 2024
ORDER BY id_dueno
LIMIT 25;

-- Q10: Variación interanual de ingresos por sucursal (Función de ventana LAG)
WITH ventas_sede_anio AS (
    SELECT s.nombre AS sucursal,
           EXTRACT(YEAR FROM a.fecha_ingreso)::INT AS anio,
           SUM(dt.cantidad * dt.costo_cobrado) AS ingresos_clp
    FROM sucursal s
    JOIN atencion_ingreso a ON s.id_sucursal = a.id_sucursal
    JOIN detalle_tratamiento dt ON a.id_atencion = dt.id_atencion
    GROUP BY 1, 2
)
SELECT sucursal, anio, ingresos_clp,
       LAG(ingresos_clp) OVER (PARTITION BY sucursal ORDER BY anio) AS ingreso_anio_anterior,
       ROUND(100.0 * (ingresos_clp - LAG(ingresos_clp) OVER (PARTITION BY sucursal ORDER BY anio))
             / NULLIF(LAG(ingresos_clp) OVER (PARTITION BY sucursal ORDER BY anio), 0), 2) AS variacion_pct
FROM ventas_sede_anio
ORDER BY sucursal, anio;

-- Q11: Cohorte anual de registro de tutores y activación clínica (CTE multipaso + fechas)
WITH cohorte_tutores AS (
    SELECT id_dueno, DATE_TRUNC('year', fecha_registro)::DATE AS anio_cohorte
    FROM dueno_tutor
),
actividad_cohorte AS (
    SELECT ct.anio_cohorte,
           COUNT(DISTINCT ct.id_dueno) AS tutores_registrados,
           COUNT(DISTINCT m.id_dueno) AS tutores_con_atencion
    FROM cohorte_tutores ct
    LEFT JOIN mascota m ON ct.id_dueno = m.id_dueno
    LEFT JOIN atencion_ingreso a ON m.animal_id = a.animal_id
    GROUP BY ct.anio_cohorte
)
SELECT anio_cohorte, tutores_registrados, tutores_con_atencion,
       ROUND(100.0 * tutores_con_atencion / NULLIF(tutores_registrados, 0), 2) AS tasa_activacion_pct
FROM actividad_cohorte
ORDER BY anio_cohorte;

-- Q12: Demostración de cambio de granularidad tras JOIN (1 atención -> N tratamientos)
SELECT '1. Granularidad Atención (1 fila = 1 visita)' AS nivel_granularidad,
       COUNT(*) AS total_filas,
       COUNT(DISTINCT id_atencion) AS atenciones_unicas
FROM atencion_ingreso
UNION ALL
SELECT '2. Granularidad Detalle tras JOIN (1 fila = 1 prestación aplicada)',
       COUNT(*),
       COUNT(DISTINCT a.id_atencion)
FROM atencion_ingreso a
JOIN detalle_tratamiento dt ON a.id_atencion = dt.id_atencion;
