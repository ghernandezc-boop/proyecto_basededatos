# VetAustin Chile — Sistema de Gestión Clínica y Analítica Veterinaria

Proyecto Final de **Sistemas de Bases de Datos para Ciencia de Datos (UTEM)** implementado en **PostgreSQL 17** y **Python 3**.

## 1. Modelo Entidad-Relación (MER)

El modelo relacional integra registros reales del *Austin Animal Center* (`30.000` atenciones y `29.323` mascotas únicas) con la gestión multicentro de una red clínica veterinaria, incorporando una relación recursiva de supervisión médica (`veterinario.id_supervisor`), una relación N:M con atributos propios (`detalle_tratamiento`) y auditoría automática mediante triggers.

```mermaid
erDiagram
    SUCURSAL ||--o{ VETERINARIO : "emplea"
    SUCURSAL ||--o{ ATENCION_INGRESO : "recibe"
    VETERINARIO ||--o{ VETERINARIO : "supervisa (recursiva)"
    VETERINARIO ||--o{ ATENCION_INGRESO : "atiende"
    DUENO_TUTOR ||--o{ MASCOTA : "es_tutor_de"
    MASCOTA ||--o{ ATENCION_INGRESO : "ingresa_en"
    ATENCION_INGRESO ||--|{ DETALLE_TRATAMIENTO : "incluye"
    TRATAMIENTO_INSUMO ||--o{ DETALLE_TRATAMIENTO : "se_aplica_en"

    SUCURSAL {
        int id_sucursal PK
        varchar nombre
        varchar zona
        int capacidad_box
    }
    VETERINARIO {
        int id_veterinario PK
        varchar nombre
        varchar especialidad
        int id_sucursal FK
        int id_supervisor FK
    }
    DUENO_TUTOR {
        int id_dueno PK
        varchar rut_doc UK
        varchar nombre
        varchar email
        varchar comuna
        date fecha_registro
    }
    MASCOTA {
        varchar animal_id PK
        varchar nombre
        varchar especie
        varchar raza
        varchar color
        varchar sexo_estado
        int id_dueno FK
    }
    TRATAMIENTO_INSUMO {
        int id_tratamiento PK
        varchar nombre UK
        varchar categoria
        numeric precio_base
    }
    ATENCION_INGRESO {
        int id_atencion PK
        varchar animal_id FK
        timestamp fecha_ingreso
        text lugar_hallazgo
        varchar tipo_ingreso
        varchar condicion_ingreso
        varchar edad_al_ingreso
        int id_sucursal FK
        int id_veterinario FK
        varchar estado_salida
    }
    DETALLE_TRATAMIENTO {
        int id_atencion PK,FK
        int id_tratamiento PK,FK
        int cantidad
        numeric costo_cobrado
        varchar dosis_aplicada
    }