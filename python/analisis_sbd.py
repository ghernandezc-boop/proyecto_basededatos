import os
import sys
import pandas as pd
import psycopg2
import matplotlib.pyplot as plt
import matplotlib.ticker as ticker
from dotenv import load_dotenv

# Cargar variables de entorno desde python/.env
load_dotenv("python/.env")

conn = psycopg2.connect(
    host=os.getenv("PGHOST", "localhost"),
    port=os.getenv("PGPORT", "5432"),
    dbname=os.getenv("PGDATABASE", "sbd_tf"),
    user=os.getenv("PGUSER", "postgres"),
    password=os.getenv("PGPASSWORD", "25251114"),
)

# 1. Extraer tabla analítica de tutores desde la vista SQL
df_tutores = pd.read_sql("SELECT * FROM vw_perfil_analitico_tutores;", conn)
conn.close()

if df_tutores.empty:
    print("ERROR: La vista vw_perfil_analitico_tutores está vacía. Reejecuta sql/03_calidad.sql y sql/04_consultas.sql.")
    sys.exit(1)

# Asegurar tipos numéricos limpios
df_tutores["gasto_total_clp"] = pd.to_numeric(df_tutores["gasto_total_clp"], errors="coerce").fillna(0.0)
df_tutores["cant_mascotas"] = pd.to_numeric(df_tutores["cant_mascotas"], errors="coerce").fillna(0)
df_tutores["comuna"] = df_tutores["comuna"].fillna("Sin comuna").astype(str)

# Segmentación analítica según gasto histórico
orden_segmentos = ["Sin visitas", "Básico", "Frecuente", "VIP"]
df_tutores["segmento_valor"] = pd.cut(
    df_tutores["gasto_total_clp"],
    bins=[-1, 0, 250000, 600000, float("inf")],
    labels=orden_segmentos,
)

# Exportar dataset limpio
df_tutores.to_csv("datos/dataset_analitico_tutores.csv", index=False)

# Crear carpeta evidencia/ si no existe
os.makedirs("evidencia", exist_ok=True)
plt.style.use("seaborn-v0_8-whitegrid")

# ============================================================================
# GRÁFICO 1: Cantidad de Tutores y Gasto Medio por Segmento de Cliente
# ============================================================================
resumen_seg = (
    df_tutores.groupby("segmento_valor", observed=False)
    .agg(
        cantidad_tutores=("id_dueno", "count"),
        gasto_medio_clp=("gasto_total_clp", "mean"),
    )
    .reindex(orden_segmentos)
    .fillna(0.0)
    .reset_index()
)

fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(13, 5.2))
colores_seg = ["#95a5a6", "#3498db", "#2ecc71", "#f39c12"]

bars1 = ax1.bar(resumen_seg["segmento_valor"], resumen_seg["cantidad_tutores"], color=colores_seg, edgecolor="black", alpha=0.9)
ax1.set_title("Cantidad de Tutores por Segmento", fontsize=12, fontweight="bold")
ax1.set_xlabel("Segmento de Cliente")
ax1.set_ylabel("Número de Tutores")
ax1.margins(y=0.15)
for bar in bars1:
    h = 0 if pd.isna(bar.get_height()) else bar.get_height()
    ax1.annotate(f"{int(h):,}".replace(",", "."), xy=(bar.get_x() + bar.get_width() / 2, h),
                 xytext=(0, 4), textcoords="offset points", ha="center", fontweight="bold")

bars2 = ax2.bar(resumen_seg["segmento_valor"], resumen_seg["gasto_medio_clp"], color=colores_seg, edgecolor="black", alpha=0.9)
ax2.set_title("Gasto Promedio Histórico por Segmento (CLP)", fontsize=12, fontweight="bold")
ax2.set_xlabel("Segmento de Cliente")
ax2.set_ylabel("Gasto Promedio (CLP)")
ax2.margins(y=0.15)
ax2.yaxis.set_major_formatter(ticker.FuncFormatter(lambda x, _: f"${int(x):,}".replace(",", ".")))
for bar in bars2:
    h = 0 if pd.isna(bar.get_height()) else bar.get_height()
    ax2.annotate(f"${int(h):,}".replace(",", "."), xy=(bar.get_x() + bar.get_width() / 2, h),
                 xytext=(0, 4), textcoords="offset points", ha="center", fontweight="bold", fontsize=9)

plt.suptitle("VetAustin Chile — Segmentación Analítica de Clientes (N = 3.500 Tutores)", fontsize=14, fontweight="bold", y=1.02)
plt.tight_layout()
plt.savefig("evidencia/01_segmentacion_tutores.png", dpi=300, bbox_inches="tight")
plt.close()

# ============================================================================
# GRÁFICO 2: Ingresos Totales y Tutores Activos por Comuna
# ============================================================================
resumen_comuna = (
    df_tutores.groupby("comuna")
    .agg(
        tutores=("id_dueno", "count"),
        ingresos_millones=("gasto_total_clp", lambda x: x.sum() / 1_000_000.0),
    )
    .sort_values("ingresos_millones", ascending=False)
    .reset_index()
)

fig, ax = plt.subplots(figsize=(9, 5))
bars = ax.bar(resumen_comuna["comuna"], resumen_comuna["ingresos_millones"], color="#2b5c8f", edgecolor="black", width=0.55)
ax.set_title("Recaudación Total por Comuna de Residencia del Tutor", fontsize=13, fontweight="bold")
ax.set_xlabel("Comuna")
ax.set_ylabel("Ingresos Acumulados (Millones CLP)")
ax.margins(y=0.20)
for bar, tut in zip(bars, resumen_comuna["tutores"]):
    h = 0 if pd.isna(bar.get_height()) else bar.get_height()
    ax.annotate(f"${h:,.1f}M\n({tut} tutores)".replace(",", "."),
                xy=(bar.get_x() + bar.get_width() / 2, h),
                xytext=(0, 5), textcoords="offset points", ha="center", fontsize=9, fontweight="bold")
plt.tight_layout()
plt.savefig("evidencia/02_distribucion_gasto_comuna.png", dpi=300, bbox_inches="tight")
plt.close()

# ============================================================================
# GRÁFICO 3: Top 10 Tutores con Mayor Gasto Histórico
# ============================================================================
top10 = df_tutores.sort_values("gasto_total_clp", ascending=True).tail(10)
etiquetas = [f"{row['tutor']} ({int(row['cant_mascotas'])} masc.)" for _, row in top10.iterrows()]

fig, ax = plt.subplots(figsize=(10.5, 5.5))
bars = ax.barh(etiquetas, top10["gasto_total_clp"], color="#16a085", edgecolor="black")
ax.set_title("Top 10 Tutores de Mayor Valor Histórico (Gasto Total CLP)", fontsize=13, fontweight="bold")
ax.set_xlabel("Gasto Total Acumulado (CLP)")
ax.margins(x=0.18)
ax.xaxis.set_major_formatter(ticker.FuncFormatter(lambda x, _: f"${int(x):,}".replace(",", ".")))
for bar in bars:
    w = 0 if pd.isna(bar.get_width()) else bar.get_width()
    ax.annotate(f" ${int(w):,}".replace(",", "."), xy=(w, bar.get_y() + bar.get_height() / 2),
                va="center", ha="left", fontsize=9, fontweight="bold")
plt.tight_layout()
plt.savefig("evidencia/03_top10_tutores_vip.png", dpi=300, bbox_inches="tight")
plt.close()

print("¡Gráficos guardados exitosamente en la carpeta evidencia/:")
print("- evidencia/01_segmentacion_tutores.png")
print("- evidencia/02_distribucion_gasto_comuna.png")
print("- evidencia/03_top10_tutores_vip.png")