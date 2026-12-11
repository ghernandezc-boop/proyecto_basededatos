SET search_path TO vetaustin, public;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_analista_vet') THEN
        CREATE ROLE rol_analista_vet NOLOGIN;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_operador_vet') THEN
        CREATE ROLE rol_operador_vet NOLOGIN;
    END IF;
END $$;

GRANT USAGE ON SCHEMA vetaustin TO rol_analista_vet, rol_operador_vet;
GRANT SELECT ON vw_resumen_gerencial_sedes, mv_metricas_mensuales TO rol_analista_vet;
REVOKE INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA vetaustin FROM rol_analista_vet;
GRANT SELECT, INSERT, UPDATE ON atencion_ingreso, detalle_tratamiento TO rol_operador_vet;
