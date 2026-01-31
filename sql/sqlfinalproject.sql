use finalproject;
select * from customers;
select * from transactions;


#Клиенты с непрерывной историей 12/12 месяцев + метрики по клиенту
WITH params AS (
  SELECT CAST('2015-06-01' AS DATE) AS d_from,
         CAST('2016-06-01' AS DATE) AS d_to
),
tx AS (
  SELECT
    t.ID_client,
    t.Id_check,
    t.Sum_payment,
    t.date_new
  FROM transactions t
  JOIN params p
    ON t.date_new >= p.d_from AND t.date_new < p.d_to
),
checks AS (
  /* агрегируем чек, т.к. в transactions несколько строк на один Id_check */
  SELECT
    ID_client,
    Id_check,
    MIN(date_new) AS check_date,
    DATE_FORMAT(MIN(date_new), '%Y-%m-01') AS month_dt,
    SUM(Sum_payment) AS check_amount
  FROM tx
  GROUP BY ID_client, Id_check
),
client_months AS (
  SELECT ID_client, month_dt
  FROM checks
  GROUP BY ID_client, month_dt
),
continuous_clients AS (
  SELECT ID_client
  FROM client_months
  GROUP BY ID_client
  HAVING COUNT(*) = 12
)
SELECT
  c.ID_client,
  COUNT(*) AS operations,                        -- кол-во чеков
  SUM(ch.check_amount) AS total_amount,          -- сумма за период
  AVG(ch.check_amount) AS avg_check_amount,      -- средний чек за период
  SUM(ch.check_amount) / 12.0 AS avg_month_amount
FROM continuous_clients c
JOIN checks ch ON ch.ID_client = c.ID_client
GROUP BY c.ID_client
ORDER BY total_amount DESC;


#средняя сумма чека в месяц

#количество операций (чеков) в месяц

#количество клиентов с операциями

#доля операций месяца от общего числа операций за год

#доля суммы месяца от общей суммы за год
WITH params AS (
  SELECT CAST('2015-06-01' AS DATE) AS d_from,
         CAST('2016-06-01' AS DATE) AS d_to
),
tx AS (
  SELECT
    t.ID_client,
    t.Id_check,
    t.Sum_payment,
    t.date_new
  FROM transactions t
  JOIN params p
    ON t.date_new >= p.d_from AND t.date_new < p.d_to
),
checks AS (
  SELECT
    ID_client,
    Id_check,
    DATE_FORMAT(MIN(date_new), '%Y-%m-01') AS month_dt,
    SUM(Sum_payment) AS check_amount
  FROM tx
  GROUP BY ID_client, Id_check
),
m AS (
  SELECT
    month_dt,
    AVG(check_amount) AS avg_check_amount_month,
    COUNT(*) AS operations_month,
    COUNT(DISTINCT ID_client) AS clients_month,
    SUM(check_amount) AS amount_month
  FROM checks
  GROUP BY month_dt
),
tot AS (
  SELECT
    SUM(operations_month) AS operations_year,
    SUM(amount_month) AS amount_year
  FROM m
)
SELECT
  m.month_dt,
  m.avg_check_amount_month,
  m.operations_month,
  m.clients_month,
  (m.operations_month / NULLIF(tot.operations_year,0)) AS share_ops_year,
  (m.amount_month / NULLIF(tot.amount_year,0)) AS share_amount_year
FROM m
CROSS JOIN tot
ORDER BY m.month_dt;
#% соотношение M / F / NA по месяцам + доля затрат и операций
WITH params AS (
  SELECT CAST('2015-06-01' AS DATE) AS d_from,
         CAST('2016-06-01' AS DATE) AS d_to
),
tx AS (
  SELECT
    t.ID_client,
    t.Id_check,
    t.Sum_payment,
    t.date_new
  FROM transactions t
  JOIN params p
    ON t.date_new >= p.d_from AND t.date_new < p.d_to
),
checks AS (
  -- агрегируем чек (в transactions несколько строк на один Id_check)
  SELECT
    ID_client,
    Id_check,
    DATE_FORMAT(MIN(date_new), '%Y-%m-01') AS month_dt,
    SUM(Sum_payment) AS check_amount
  FROM tx
  GROUP BY ID_client, Id_check
),
cust AS (
  SELECT
    Id_client,
    CASE WHEN Gender IN ('M','F') THEN Gender ELSE 'NA' END AS gender
  FROM customers
),
checks_g AS (
  SELECT
    ch.month_dt,
    COALESCE(c.gender, 'NA') AS gender,
    ch.ID_client,
    ch.Id_check,
    ch.check_amount
  FROM checks ch
  LEFT JOIN cust c ON c.Id_client = ch.ID_client
),
month_tot AS (
  SELECT
    month_dt,
    COUNT(*) AS ops_m,
    COUNT(DISTINCT ID_client) AS clients_m,
    SUM(check_amount) AS amt_m
  FROM checks_g
  GROUP BY month_dt
),
gender_m AS (
  SELECT
    month_dt,
    gender,
    COUNT(*) AS ops_g,
    COUNT(DISTINCT ID_client) AS clients_g,
    SUM(check_amount) AS amt_g
  FROM checks_g
  GROUP BY month_dt, gender
)
SELECT
  g.month_dt,
  g.gender,
  ROUND(g.clients_g * 100.0 / NULLIF(t.clients_m,0), 2) AS pct_clients,
  ROUND(g.amt_g * 100.0 / NULLIF(t.amt_m,0), 2) AS pct_spend,
  ROUND(g.ops_g * 100.0 / NULLIF(t.ops_m,0), 2) AS pct_ops
FROM gender_m g
JOIN month_tot t ON t.month_dt = g.month_dt
ORDER BY g.month_dt, g.gender;
#Возрастные группы (шаг 10 лет + NA) — за весь период
WITH params AS (
  SELECT CAST('2015-06-01' AS DATE) AS d_from,
         CAST('2016-06-01' AS DATE) AS d_to
),
tx AS (
  SELECT t.ID_client, t.Id_check, t.Sum_payment, t.date_new
  FROM transactions t
  JOIN params p
    ON t.date_new >= p.d_from AND t.date_new < p.d_to
),
checks AS (
  SELECT
    ID_client,
    Id_check,
    SUM(Sum_payment) AS check_amount
  FROM tx
  GROUP BY ID_client, Id_check
),
age_map AS (
  SELECT
    Id_client,
    CASE
      WHEN Age IS NULL OR Age < 0 OR Age > 120 THEN 'NA'
      ELSE CONCAT(FLOOR(Age/10)*10, '-', FLOOR(Age/10)*10 + 9)
    END AS age_group
  FROM customers
),
checks_a AS (
  SELECT
    ch.ID_client,
    ch.Id_check,
    ch.check_amount,
    am.age_group
  FROM checks ch
  LEFT JOIN age_map am ON am.Id_client = ch.ID_client
),
tot AS (
  SELECT
    COUNT(*) AS ops_total,
    SUM(check_amount) AS amt_total
  FROM checks_a
)
SELECT
  age_group,
  COUNT(*) AS operations,
  SUM(check_amount) AS amount,
  ROUND(COUNT(*) / NULLIF(tot.ops_total,0) * 100, 2) AS ops_share_pct,
  ROUND(SUM(check_amount) / NULLIF(tot.amt_total,0) * 100, 2) AS amount_share_pct
FROM checks_a
CROSS JOIN tot
GROUP BY age_group, tot.ops_total, tot.amt_total
ORDER BY age_group;
#Возрастные группы поквартально: средние показатели и %

WITH params AS (
  SELECT CAST('2015-06-01' AS DATE) AS d_from,
         CAST('2016-06-01' AS DATE) AS d_to
),
tx AS (
  SELECT t.ID_client, t.Id_check, t.Sum_payment, t.date_new
  FROM transactions t
  JOIN params p
    ON t.date_new >= p.d_from AND t.date_new < p.d_to
),
checks AS (
  SELECT
    ID_client,
    Id_check,
    MAKEDATE(YEAR(MIN(date_new)), 1)
      + INTERVAL (QUARTER(MIN(date_new)) - 1) * 3 MONTH AS quarter_dt,
    SUM(Sum_payment) AS check_amount
  FROM tx
  GROUP BY ID_client, Id_check
),
age_map AS (
  SELECT
    Id_client,
    CASE
      WHEN Age IS NULL OR Age < 0 OR Age > 120 THEN 'NA'
      ELSE CONCAT(FLOOR(Age/10)*10, '-', FLOOR(Age/10)*10 + 9)
    END AS age_group
  FROM customers
),
checks_a AS (
  SELECT
    ch.ID_client,
    ch.Id_check,
    ch.quarter_dt,
    ch.check_amount,
    am.age_group
  FROM checks ch
  LEFT JOIN age_map am ON am.Id_client = ch.ID_client
),
q_tot AS (
  SELECT
    quarter_dt,
    COUNT(*) AS ops_q,
    SUM(check_amount) AS amt_q
  FROM checks_a
  GROUP BY quarter_dt
),
q_age AS (
  SELECT
    quarter_dt,
    age_group,
    COUNT(DISTINCT ID_client) AS clients,
    COUNT(*) AS operations,
    SUM(check_amount) AS amount,
    AVG(check_amount) AS avg_check_amount,
    COUNT(*) / NULLIF(COUNT(DISTINCT ID_client),0) AS avg_ops_per_client
  FROM checks_a
  GROUP BY quarter_dt, age_group
)
SELECT
  qa.quarter_dt,
  qa.age_group,
  qa.avg_check_amount,
  qa.avg_ops_per_client,
  ROUND(qa.operations / NULLIF(qt.ops_q,0) * 100, 2) AS ops_share_pct,
  ROUND(qa.amount / NULLIF(qt.amt_q,0) * 100, 2) AS amount_share_pct
FROM q_age qa
JOIN q_tot qt ON qt.quarter_dt = qa.quarter_dt
ORDER BY qa.quarter_dt, qa.age_group;
