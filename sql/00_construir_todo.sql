-- ============================================================================
-- ORQUESTADOR MAESTRO: RECONSTRUCCIÓN COMPLETA DESDE CERO
-- Ejecutar en psql sobre una base vacía: \i sql/00_construir_todo.sql
-- ============================================================================
\set ON_ERROR_STOP on
\timing on

\echo '>>> [1/9] Creando esquema y tablas productivas (M3)...'
\i sql/01_esquema.sql

\echo '>>> [2/9] Cargando datos crudos en staging (M4)...'
\i sql/02_carga.sql

\echo '>>> [3/9] Ejecutando auditoría y limpieza transaccional (M4)...'
\i sql/03_calidad.sql

\echo '>>> [4/9] Ejecutando consultas analíticas Q01-Q12 (M5)...'
\i sql/04_consultas.sql

\echo '>>> [5/9] Creando vistas, funciones, procedimientos y triggers (M6)...'
\i sql/05_logica.sql

\echo '>>> [6/9] Ejecutando pruebas de transacciones ACID (M7)...'
\i sql/06_transacciones.sql

\echo '>>> [7/9] Configurando roles y seguridad (M7)...'
\i sql/07_seguridad.sql

\echo '>>> [8/9] Evaluando índices con EXPLAIN ANALYZE (M8)...'
\i sql/08_indices.sql

\echo '>>> [9/9] Construyendo tabla analítica para Python (M9)...'
\i sql/09_tabla_analitica.sql

\echo '>>> CONSTRUCCIÓN COMPLETA EXITOSA.'