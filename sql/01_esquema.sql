-- ============================================================================
-- 01_esquema.sql — Definición del Modelo Relacional (VetAustin Chile)
-- Curso: Sistemas de Bases de Datos para Ciencia de Datos (UTEM)
-- ============================================================================

-- Limpieza previa para ejecución idempotente
DROP TABLE IF EXISTS auditoria_atenciones CASCADE;
DROP TABLE IF EXISTS detalle_tratamiento CASCADE;
DROP TABLE IF EXISTS atencion_ingreso CASCADE;
DROP TABLE IF EXISTS mascota CASCADE;
DROP TABLE IF EXISTS tratamiento_insumo CASCADE;
DROP TABLE IF EXISTS veterinario CASCADE;
DROP TABLE IF EXISTS dueno_tutor CASCADE;
DROP TABLE IF EXISTS sucursal CASCADE;

-- 1. SUCURSAL (Sedes clínicas)
CREATE TABLE sucursal (
    id_sucursal   INT PRIMARY KEY,
    nombre        VARCHAR(100) NOT NULL UNIQUE,
    zona          VARCHAR(50) NOT NULL CHECK (zona IN ('Centro', 'Norte', 'Sur', 'Este', 'Oeste')),
    capacidad_box INT NOT NULL CHECK (capacidad_box > 0)
);
COMMENT ON TABLE sucursal IS 'Sedes físicas de atención veterinaria y hospitalización.';

-- 2. VETERINARIO (Estructura especial: jerarquía recursiva via id_supervisor)
CREATE TABLE veterinario (
    id_veterinario INT PRIMARY KEY,
    nombre         VARCHAR(120) NOT NULL,
    especialidad   VARCHAR(80) NOT NULL,
    id_sucursal    INT NOT NULL REFERENCES sucursal(id_sucursal) ON UPDATE CASCADE,
    id_supervisor  INT NULL REFERENCES veterinario(id_veterinario) ON DELETE SET NULL
);
COMMENT ON TABLE veterinario IS 'Médicos veterinarios; incluye relación recursiva de supervisión clínica.';

-- 3. DUENO_TUTOR (Entidad principal para tabla analítica)
CREATE TABLE dueno_tutor (
    id_dueno       INT PRIMARY KEY,
    rut_doc        VARCHAR(20) NOT NULL UNIQUE,
    nombre         VARCHAR(120) NOT NULL,
    email          VARCHAR(150),
    comuna         VARCHAR(60) NOT NULL,
    fecha_registro DATE NOT NULL
);
COMMENT ON TABLE dueno_tutor IS 'Tutores responsables o adoptantes registrados en la clínica.';

-- 4. MASCOTA (Pacientes animales provenientes del dataset Austin Animal Center)
CREATE TABLE mascota (
    animal_id    VARCHAR(20) PRIMARY KEY,
    nombre       VARCHAR(100),
    especie      VARCHAR(50) NOT NULL,
    raza         VARCHAR(120) NOT NULL,
    color        VARCHAR(80) NOT NULL,
    sexo_estado  VARCHAR(60),
    id_dueno     INT NULL REFERENCES dueno_tutor(id_dueno) ON DELETE SET NULL
);
COMMENT ON TABLE mascota IS 'Registro único de animales ingresados o atendidos.';

-- 5. TRATAMIENTO_INSUMO (Catálogo de prestaciones e insumos médicos)
CREATE TABLE tratamiento_insumo (
    id_tratamiento INT PRIMARY KEY,
    nombre         VARCHAR(120) NOT NULL UNIQUE,
    categoria      VARCHAR(60) NOT NULL,
    precio_base    NUMERIC(10, 2) NOT NULL CHECK (precio_base >= 0)
);
COMMENT ON TABLE tratamiento_insumo IS 'Catálogo tarifado de consultas, vacunas, cirugías e insumos.';

-- 6. ATENCION_INGRESO (Tabla de hechos transaccionales: > 29.000 registros)
CREATE TABLE atencion_ingreso (
    id_atencion      INT PRIMARY KEY,
    animal_id        VARCHAR(20) NOT NULL REFERENCES mascota(animal_id) ON UPDATE CASCADE,
    fecha_ingreso    TIMESTAMP NOT NULL,
    lugar_hallazgo   TEXT,
    tipo_ingreso     VARCHAR(60) NOT NULL,
    condicion_ingreso VARCHAR(60) NOT NULL,
    edad_al_ingreso  VARCHAR(50),
    id_sucursal      INT NOT NULL REFERENCES sucursal(id_sucursal),
    id_veterinario   INT NOT NULL REFERENCES veterinario(id_veterinario),
    estado_salida    VARCHAR(60) NOT NULL CHECK (
        estado_salida IN ('Adoptado', 'Devuelto a Dueño', 'Transferido', 'En Tratamiento')
    )
);
COMMENT ON TABLE atencion_ingreso IS 'Registro histórico de ingresos y atenciones clínicas por paciente.';

-- 7. DETALLE_TRATAMIENTO (Relación N:M con atributos propios: > 60.000 registros)
CREATE TABLE detalle_tratamiento (
    id_atencion    INT NOT NULL REFERENCES atencion_ingreso(id_atencion) ON DELETE CASCADE,
    id_tratamiento INT NOT NULL REFERENCES tratamiento_insumo(id_tratamiento) ON UPDATE CASCADE,
    cantidad       INT NOT NULL CHECK (cantidad > 0),
    costo_cobrado  NUMERIC(10, 2) NOT NULL CHECK (costo_cobrado >= 0),
    dosis_aplicada VARCHAR(60),
    PRIMARY KEY (id_atencion, id_tratamiento)
);
COMMENT ON TABLE detalle_tratamiento IS 'Detalle N:M de procedimientos aplicados en cada atención clínica.';

-- 8. AUDITORIA_ATENCIONES (Tabla de respaldo poblada automáticamente por Trigger)
CREATE TABLE auditoria_atenciones (
    id_auditoria    SERIAL PRIMARY KEY,
    id_atencion     INT NOT NULL,
    estado_anterior VARCHAR(60),
    estado_nuevo    VARCHAR(60),
    usuario_bd      VARCHAR(80) DEFAULT CURRENT_USER,
    fecha_cambio    TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
COMMENT ON TABLE auditoria_atenciones IS 'Bitácora de auditoría disparada ante cambios de estado_salida en atencion_ingreso.';