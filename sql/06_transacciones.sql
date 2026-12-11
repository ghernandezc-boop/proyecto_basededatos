SET search_path TO vetaustin, public;

BEGIN;
    INSERT INTO dueno_tutor(id_dueno, rut_doc, nombre, email, comuna, fecha_registro)
    VALUES (99999, '99.999.999-9', 'Cliente Prueba ACID', 'acid@test.cl', 'Santiago', CURRENT_DATE);
ROLLBACK;

SELECT COUNT(*) AS existe_cliente_abortado FROM dueno_tutor WHERE id_dueno = 99999;
