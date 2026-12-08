import random
import pandas as pd
from faker import Faker

# Semilla fija obligatoria
random.seed(2026)
Faker.seed(2026)
fake = Faker("es_CL")

print("Leyendo dataset real de Austin Animal Center...")
df_raw = pd.read_csv("datos/datos_crudos.csv").dropna(subset=["animal_id"])

# Muestra reproducible de 30.000 ingresos reales
df_sample = df_raw.sample(n=30000, random_state=2026).reset_index(drop=True)

# 1. Tabla SUCURSAL (4 sedes)
sucursales = pd.DataFrame([
    {"id_sucursal": 1, "nombre": "Sede Central", "zona": "Centro", "capacidad_box": 120},
    {"id_sucursal": 2, "nombre": "Sede Norte", "zona": "Norte", "capacidad_box": 80},
    {"id_sucursal": 3, "nombre": "Sede Sur", "zona": "Sur", "capacidad_box": 95},
    {"id_sucursal": 4, "nombre": "Hospital Urgencias", "zona": "Este", "capacidad_box": 60},
])
sucursales.to_csv("datos/sucursales.csv", index=False)

# 2. Tabla VETERINARIO (15 médicos con jerarquía recursiva id_supervisor)
veterinarios = []
for i in range(1, 16):
    veterinarios.append({
        "id_veterinario": i,
        "nombre": fake.name(),
        "especialidad": random.choice(["Medicina General", "Cirugía", "Urgencias", "Dermatología", "Exóticos"]),
        "id_sucursal": random.randint(1, 4),
        "id_supervisor": None if i <= 3 else random.randint(1, 3)
    })
df_vet = pd.DataFrame(veterinarios)
df_vet["id_supervisor"] = df_vet["id_supervisor"].astype("Int64")
df_vet.to_csv("datos/veterinarios.csv", index=False)

# 3. Tabla DUENO_TUTOR (3.500 personas)
duenos = []
for i in range(1, 3501):
    duenos.append({
        "id_dueno": i,
        "rut_doc": f"{random.randint(8000000, 24000000)}-{random.choice('0123456789K')}",
        "nombre": fake.name(),
        "email": fake.email() if random.random() > 0.03 else None,
        "comuna": random.choice(["Centro", "Norte", "Sur", "Este", "Oeste"]),
        "fecha_registro": fake.date_between(start_date="-5y", end_date="today")
    })
pd.DataFrame(duenos).to_csv("datos/duenos.csv", index=False)

# 4. Tabla MASCOTA (animales únicos del CSV real)
mascotas_unicas = df_sample.drop_duplicates(subset=["animal_id"]).copy()
mascotas_unicas["id_dueno"] = pd.Series(
    [random.randint(1, 3500) if random.random() > 0.35 else None for _ in range(len(mascotas_unicas))],
    index=mascotas_unicas.index,
    dtype="Int64"
)
mascotas_unicas.loc[mascotas_unicas.sample(frac=0.02, random_state=2026).index, "animal_type"] = "  dog "
mascotas_df = mascotas_unicas[[
    "animal_id", "name", "animal_type", "breed", "color", "sex_upon_intake", "id_dueno"
]].rename(columns={
    "name": "nombre", "animal_type": "especie", "breed": "raza", "sex_upon_intake": "sexo_estado"
})
mascotas_df.to_csv("datos/mascotas.csv", index=False)

# 5. Tabla TRATAMIENTO_INSUMO (catálogo de servicios médicos)
tratamientos = pd.DataFrame([
    {"id_tratamiento": 1, "nombre": "Consulta General", "categoria": "Consulta", "precio_base": 25000},
    {"id_tratamiento": 2, "nombre": "Vacuna Séxtuple", "categoria": "Prevención", "precio_base": 18000},
    {"id_tratamiento": 3, "nombre": "Vacuna Antirrábica", "categoria": "Prevención", "precio_base": 15000},
    {"id_tratamiento": 4, "nombre": "Desparasitación Interna", "categoria": "Prevención", "precio_base": 12000},
    {"id_tratamiento": 5, "nombre": "Esterilización", "categoria": "Cirugía", "precio_base": 85000},
    {"id_tratamiento": 6, "nombre": "Hemograma Completo", "categoria": "Laboratorio", "precio_base": 22000},
    {"id_tratamiento": 7, "nombre": "Curación Herida", "categoria": "Urgencia", "precio_base": 30000},
    {"id_tratamiento": 8, "nombre": "Microchip Identificación", "categoria": "Prevención", "precio_base": 14000},
])
tratamientos.to_csv("datos/tratamientos.csv", index=False)

# 6. Tabla ATENCION_INGRESO (30.000 registros reales enriquecidos)
atenciones = df_sample[[
    "animal_id", "datetime", "found_location", "intake_type", "intake_condition", "age_upon_intake"
]].copy()
atenciones.insert(0, "id_atencion", range(1, len(atenciones) + 1))
atenciones["id_sucursal"] = [random.randint(1, 4) for _ in range(len(atenciones))]
atenciones["id_veterinario"] = [random.randint(1, 15) for _ in range(len(atenciones))]
atenciones["estado_salida"] = [
    random.choices(["Adoptado", "Devuelto a Dueño", "Transferido", "En Tratamiento"], weights=[45, 25, 20, 10])[0]
    for _ in range(len(atenciones))
]
duplicadas = atenciones.sample(n=15, random_state=2026)
atenciones = pd.concat([atenciones, duplicadas], ignore_index=True)
atenciones.loc[0:9, "datetime"] = "2029-12-31T00:00:00.000"
atenciones.to_csv("datos/atenciones.csv", index=False)

# 7. Tabla DETALLE_TRATAMIENTO (Relación N:M con atributos propios)
detalles = []
for id_at in range(1, 30001):
    trats = random.sample(range(1, 9), k=random.randint(1, 3))
    for t in trats:
        precio = tratamientos.loc[tratamientos["id_tratamiento"] == t, "precio_base"].values[0]
        detalles.append({
            "id_atencion": id_at,
            "id_tratamiento": t,
            "cantidad": random.randint(1, 2),
            "costo_cobrado": precio,
            "dosis_aplicada": random.choice(["1 dosis", "Estándar", "Refuerzo", None])
        })
detalles_df = pd.DataFrame(detalles)
detalles_df.loc[0:4, "costo_cobrado"] = -5000
detalles_df.to_csv("datos/detalle_tratamientos.csv", index=False)

print("¡Listo! CSVs regenerados sin nulos en animal_id.")