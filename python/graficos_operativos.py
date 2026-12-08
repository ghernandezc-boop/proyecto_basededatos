import os
import sys
import pandas as pd
import psycopg2
import matplotlib.pyplot as plt
import matplotlib.ticker as ticker
from dotenv import load_dotenv

load_dotenv("python/.env")

conn = psycopg2.connect(
    host=os.getenv("PGHOST", "localhost"),
    port=os.getenv("PGPORT", "5432"),
    dbname=os.getenv("PGDATABASE", "sbd_tf"),
    user=os.getenv("PGUSER", "postgres"),
    password=os.getenv("PGPASSWORD", "25251114"),
)

# 1. Desempeño financiero por sucursal (Q1)
query_sucursales = """
SELECT
    s.nombre AS sucursal,
    s.capacidad_box,
    SUM(dt.cantidad * dt.costo_cobrado) AS ingresos_totales_clp,
    ROUND(SUM(dt.cantidad * dt.costo_cobrado) / NULLIF(COUNT(DISTINCT a.id_atencion), 0), 0) AS ticket_promedio_clp
FROM sucursal s
LEFT JOIN atencion_ingreso a ON a.id_sucursal = s.id_sucursal
LEFT JOIN detalle_tratamiento dt ON dt.id_atencion = a.id_atencion
GROUP BY s.id_sucursal, s.nombre, s.capacidad_box
ORDER BY ingresos_totales_clp DESC;
"""
df_sucursales = pd.read_sql(query_sucursales, conn)

# 2. Evolución anual y promedio móvil 3 años (Q4)
query_anual = """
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
"""
df_anual = pd.read_sql(query_anual, conn)
conn.close()

if df_sucursales.empty or df_anual.empty:
    print("ERROR: Faltan datos en la base de datos.")
    sys.exit(1)

# Limpieza segura de tipos numéricos
df_sucursales["ingresos_millones"] = pd.to_numeric(df_sucursales["ingresos_totales_clp"], errors="coerce").fillna(0.0) / 1_000_000.0
df_sucursales["ticket_promedio_clp"] = pd.to_numeric(df_sucursales["ticket_promedio_clp"], errors="coerce").fillna(0.0)
df_sucursales["capacidad_box"] = pd.to_numeric(df_sucursales["capacidad_box"], errors="coerce").fillna(0)

df_anual["ingresos_millones"] = pd.to_numeric(df_anual["ingresos_clp"], errors="coerce").fillna(0.0) / 1_000_000.0
df_anual["promedio_movil_millones"] = pd.to_numeric(df_anual["promedio_movil_3_anios"], errors="coerce").fillna(0.0) / 1_000_000.0
df_anual["atenciones"] = pd.to_numeric(df_anual["atenciones"], errors="coerce").fillna(0)

os.makedirs("evidencia", exist_ok=True)
plt.style.use("seaborn-v0_8-whitegrid")

# ============================================================================
# GRÁFICO 4: Ingresos Totales y Ticket Promedio por Sucursal
# ============================================================================
fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(13.5, 5.2))
colores_suc = ["#e74c3c", "#34495e", "#2980b9", "#27ae60"]

bars1 = ax1.bar(df_sucursales["sucursal"], df_sucursales["ingresos_millones"], color=colores_suc, edgecolor="black", alpha=0.9)
ax1.set_title("Ingresos Totales por Sucursal (Millones CLP)", fontsize=12, fontweight="bold")
ax1.set_xlabel("Sucursal")
ax1.set_ylabel("Ingresos Totales (Millones CLP)")
ax1.tick_params(axis="x", rotation=12)
ax1.margins(y=0.18)
for bar, boxes in zip(bars1, df_sucursales["capacidad_box"]):
    h = 0 if pd.isna(bar.get_height()) else bar.get_height()
    ax1.annotate(f"${h:,.1f}M\n({int(boxes)} boxes)".replace(",", "."),
                 xy=(bar.get_x() + bar.get_width() / 2, h),
                 xytext=(0, 4), textcoords="offset points", ha="center", fontweight="bold", fontsize=9)

bars2 = ax2.bar(df_sucursales["sucursal"], df_sucursales["ticket_promedio_clp"], color=colores_suc, edgecolor="black", alpha=0.9)
ax2.set_title("Ticket Promedio por Atención (CLP)", fontsize=12, fontweight="bold")
ax2.set_xlabel("Sucursal")
ax2.set_ylabel("Ticket Promedio (CLP)")
ax2.tick_params(axis="x", rotation=12)
ax2.margins(y=0.18)
ax2.yaxis.set_major_formatter(ticker.FuncFormatter(lambda x, _: f"${int(x):,}".replace(",", ".")))
for bar in bars2:
    h = 0 if pd.isna(bar.get_height()) else bar.get_height()
    ax2.annotate(f"${int(h):,}".replace(",", "."),
                 xy=(bar.get_x() + bar.get_width() / 2, h),
                 xytext=(0, 4), textcoords="offset points", ha="center", fontweight="bold", fontsize=9)

plt.suptitle("VetAustin Chile — Desempeño Financiero y Eficiencia por Sede", fontsize=14, fontweight="bold", y=1.02)
plt.tight_layout()
plt.savefig("evidencia/04_desempeno_sucursales.png", dpi=300, bbox_inches="tight")
plt.close()

# ============================================================================
# GRÁFICO 5: Evolución Anual de Atenciones e Ingresos (2013 - 2025)
# ============================================================================
fig, ax1 = plt.subplots(figsize=(12, 5.5))

anios_str = df_anual["anio"].astype(str)
bars = ax1.bar(anios_str, df_anual["ingresos_millones"], color="#5dade2", edgecolor="black", alpha=0.75, label="Ingresos Anuales (Millones CLP)")
ax1.plot(anios_str, df_anual["promedio_movil_millones"], color="#d35400", marker="o", linewidth=2.5, label="Promedio Móvil 3 Años (Millones CLP)")

ax1.set_title("Evolución Anual de Ingresos, Promedio Móvil Trienal y Atenciones (2013–2025)", fontsize=13, fontweight="bold")
ax1.set_xlabel("Año de Ingreso")
ax1.set_ylabel("Ingresos (Millones CLP)", color="#1b4f72", fontweight="bold")
ax1.margins(y=0.20)

for bar in bars:
    h = 0 if pd.isna(bar.get_height()) else bar.get_height()
    ax1.annotate(f"${h:,.0f}M".replace(",", "."),
                 xy=(bar.get_x() + bar.get_width() / 2, h),
                 xytext=(0, 4), textcoords="offset points", ha="center", fontsize=8, fontweight="bold", color="#1b4f72")

ax2 = ax1.twinx()
ax2.grid(False)
ax2.plot(anios_str, df_anual["atenciones"], color="#1e8449", linestyle="--", marker="s", linewidth=2, label="Total Atenciones")
ax2.set_ylabel("Cantidad de Atenciones", color="#1e8449", fontweight="bold")
ax2.margins(y=0.22)

handles1, labels1 = ax1.get_legend_handles_labels()
handles2, labels2 = ax2.get_legend_handles_labels()
ax1.legend(handles1 + handles2, labels1 + labels2, loc="upper right", frameon=True, facecolor="white", framealpha=0.9)

plt.tight_layout()
plt.savefig("evidencia/05_evolucion_anual.png", dpi=300, bbox_inches="tight")
plt.close()

print("¡Gráficos operativos guardados exitosamente en evidencia/:")
print("- evidencia/04_desempeno_sucursales.png")
print("- evidencia/05_evolucion_anual.png")