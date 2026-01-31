# ===============================
# ВАРИАНТ A — БЕЗ Tkinter
# ===============================
import matplotlib
matplotlib.use("Agg")  # <<< КЛЮЧЕВОЕ
import matplotlib.pyplot as plt

import pandas as pd
import numpy as np

# ===============================
# Пути к файлам
# ===============================
SALES_PATH = "data.csv"
WEATHER_PATH = "погода.csv"

# ===============================
# 1. Загрузка продаж
# ===============================
df = pd.read_csv(SALES_PATH)

DATE_COL = "Дата"
WH_COL = "Склад"
PRODUCT_COL = "Номенклатура"
QTY_COL = "Количество"

df[DATE_COL] = pd.to_datetime(df[DATE_COL], errors="coerce", dayfirst=True)
df = df.dropna(subset=[DATE_COL]).copy()

# ===============================
# 2. Группировка по дате
# ===============================
grouped_df = (
    df.groupby(df[DATE_COL].dt.date)
      .size()
      .reset_index(name="Количество продаж")
)

grouped_df.rename(columns={grouped_df.columns[0]: "Дата"}, inplace=True)
grouped_df["Дата"] = pd.to_datetime(grouped_df["Дата"])
grouped_df = grouped_df.sort_values("Дата")

print("Первые строки grouped_df:")
print(grouped_df.head(10))

# ===============================
# 3. График продаж (SAVE)
# ===============================
plt.figure(figsize=(10, 4))
plt.plot(grouped_df["Дата"], grouped_df["Количество продаж"])
plt.title("Количество продаж по дням")
plt.xlabel("Дата")
plt.ylabel("Количество продаж")
plt.xticks(rotation=45)
plt.tight_layout()
plt.savefig("01_sales_by_day.png", dpi=150)
plt.close()

# ===============================
# 4. Описание графика (статистика)
# ===============================
s = grouped_df["Количество продаж"]

print("\nОписание продаж:")
print({
    "start": grouped_df["Дата"].min().date(),
    "end": grouped_df["Дата"].max().date(),
    "days": int(s.count()),
    "min": int(s.min()),
    "max": int(s.max()),
    "mean": round(float(s.mean()), 2),
    "median": round(float(s.median()), 2),
    "std": round(float(s.std()), 2),
})

# ===============================
# 5. Максимальный выброс
# ===============================
max_row = grouped_df.loc[s.idxmax()]
print("\nМаксимальный выброс:")
print(max_row)

# ===============================
# 6. Топ-товар по средам (июнь–август), склад 3
# ===============================
d6 = df.copy()
d6["dow"] = d6[DATE_COL].dt.dayofweek   # Monday=0
d6["month"] = d6[DATE_COL].dt.month

# Среда + нужные месяцы
d6 = d6[(d6["dow"] == 2) & (d6["month"].isin([6, 7, 8]))]

# Склад 3
wh = d6[WH_COL].astype(str)
d6 = d6[(wh == "3") | (wh.str.contains(r"\b3\b"))]

d6[QTY_COL] = pd.to_numeric(d6[QTY_COL], errors="coerce").fillna(0)

top_rows = []
for m, name in [(6, "Июнь"), (7, "Июль"), (8, "Август")]:
    sub = d6[d6["month"] == m]
    if sub.empty:
        top_rows.append({"Месяц": name, "Товар": None, "Продано": 0})
        continue
    g = sub.groupby(PRODUCT_COL)[QTY_COL].sum().sort_values(ascending=False)
    top_rows.append({"Месяц": name, "Товар": g.index[0], "Продано": int(g.iloc[0])})

top_products = pd.DataFrame(top_rows)
print("\nТоповый товар по средам (склад 3):")
print(top_products)

# ===============================
# 7. Погода RP5 → средняя температура за день
# ===============================
rp5 = pd.read_csv(
    WEATHER_PATH,
    sep=";",
    comment="#",
    quotechar='"',
    encoding="utf-8",
    engine="python"
)

DT_COL = "Местное время в Астане"
T_COL = "T"

rp5[DT_COL] = pd.to_datetime(rp5[DT_COL], errors="coerce", dayfirst=True)
rp5[T_COL] = pd.to_numeric(
    rp5[T_COL].astype(str).str.replace(",", ".", regex=False),
    errors="coerce"
)

rp5 = rp5.dropna(subset=[DT_COL, T_COL])

rp5_daily = (
    rp5.groupby(rp5[DT_COL].dt.date)[T_COL]
       .mean()
       .reset_index()
       .rename(columns={DT_COL: "Дата", T_COL: "T"})
)

rp5_daily["Дата"] = pd.to_datetime(rp5_daily["Дата"])
rp5_daily = rp5_daily.sort_values("Дата")

# ===============================
# 8. Объединение продаж + температура
# ===============================
merged = grouped_df.merge(rp5_daily, on="Дата", how="left")

# ===============================
# 9. График: продажи + температура
# ===============================
plt.figure(figsize=(10, 4))
plt.plot(merged["Дата"], merged["Количество продаж"], label="Количество продаж")
plt.plot(merged["Дата"], merged["T"], label="Температура")
plt.title("Продажи и температура по дням")
plt.xlabel("Дата")
plt.legend()
plt.xticks(rotation=45)
plt.tight_layout()
plt.savefig("02_sales_vs_temperature.png", dpi=150)
plt.close()

# ===============================
# 10. Отдельный график температуры
# ===============================
plt.figure(figsize=(10, 4))
plt.plot(rp5_daily["Дата"], rp5_daily["T"])
plt.title("Средняя температура по дням (Астана)")
plt.xlabel("Дата")
plt.ylabel("T")
plt.xticks(rotation=45)
plt.tight_layout()
plt.savefig("03_temperature.png", dpi=150)
plt.close()

print("\nГотово.")
print("Сохранены файлы:")
print("01_sales_by_day.png")
print("02_sales_vs_temperature.png")
print("03_temperature.png")
