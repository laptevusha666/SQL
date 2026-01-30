create database customer_transactions;
update customers set Gender = null where Gender = '';
update customers set age = null where age = '';
Alter table customers modify age int null;

select * from customers;

create table Transactions
(date_new date,
Id_check int,
ID_client int, 
Count_products decimal (10,3),
Sum_payment decimal (10,2));

load data infile "C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\TRANSACTIONS_final.csv"
into table Transactions
Fields terminated by ','
lines terminated by '\n'
ignore 1 rows;
show variables like 'secure_file_priv';


# список клиентов с непрерывной историей за год
SELECT
    c.ID_client,
    AVG(c.check_amount) AS avg_check,
    SUM(c.check_amount) / 12 AS avg_monthly_spend,
    COUNT(DISTINCT c.Id_check) AS operations_count
FROM
(SELECT
        ID_client,
        Id_check,
        DATE_FORMAT(date_new, '%Y-%m-01') AS month_dt,
        SUM(Sum_payment) AS check_amount
    FROM transactions WHERE date_new >= '2015-06-01' AND date_new <  '2016-06-01'
    GROUP BY
        ID_client,
        Id_check,
        DATE_FORMAT(date_new, '%Y-%m-01')
) AS c
GROUP BY c.ID_client
HAVING COUNT(DISTINCT c.month_dt) = 12
ORDER BY operations_count DESC;


#средняя сумма чека в месяц;
SELECT
    month_dt,
    AVG(check_amount) AS avg_check_amount_month
FROM (
    SELECT
        DATE_FORMAT(date_new, '%Y-%m-01') AS month_dt,
        ID_client,
        Id_check,
        SUM(Sum_payment) AS check_amount
    FROM transactions
    WHERE date_new >= '2015-06-01'
      AND date_new <  '2016-06-01'
    GROUP BY
        DATE_FORMAT(date_new, '%Y-%m-01'),
        ID_client,
        Id_check
) c
GROUP BY month_dt
ORDER BY month_dt;

#среднее количество операций в месяц;
SELECT
    AVG(month_ops) AS avg_operations_per_month
FROM (
    SELECT
        DATE_FORMAT(date_new, '%Y-%m-01') AS month_dt,
        COUNT(DISTINCT Id_check) AS month_ops
    FROM transactions
    WHERE date_new >= '2015-06-01'
      AND date_new <  '2016-06-01'
    GROUP BY DATE_FORMAT(date_new, '%Y-%m-01')
) t;

# среднее количество клиентов, которые совершали операции;
SELECT
    AVG(month_clients) AS avg_active_clients_per_month
FROM (
    SELECT
        DATE_FORMAT(date_new, '%Y-%m-01') AS month_dt,
        COUNT(DISTINCT ID_client) AS month_clients
    FROM transactions
    WHERE date_new >= '2015-06-01'
      AND date_new <  '2016-06-01'
    GROUP BY DATE_FORMAT(date_new, '%Y-%m-01')
) t;

#долю от общего количества операций за год и долю в месяц от общей суммы операций;

SELECT
    m.month_dt,
    m.month_ops,
    m.month_amount,
    m.month_ops / NULLIF(y.year_ops, 0) AS share_ops_of_year,
    m.month_amount / NULLIF(y.year_amount, 0) AS share_amount_of_year
FROM
( SELECT
        DATE_FORMAT(date_new, '%Y-%m-01') AS month_dt,
        COUNT(DISTINCT Id_check) AS month_ops,
        SUM(Sum_payment) AS month_amount
    FROM transactions
    WHERE date_new >= '2015-06-01'
      AND date_new <  '2016-06-01'
    GROUP BY DATE_FORMAT(date_new, '%Y-%m-01')
) AS m
CROSS JOIN
(
    SELECT
        COUNT(DISTINCT Id_check) AS year_ops,
        SUM(Sum_payment) AS year_amount
    FROM transactions
    WHERE date_new >= '2015-06-01'
      AND date_new <  '2016-06-01'
) AS y
ORDER BY m.month_dt;

#вывести % соотношение M/F/NA в каждом месяце с их долей затрат;

SELECT
    m.month_dt,
    m.active_clients,
    100 * m.m_clients  / NULLIF(m.active_clients, 0) AS pct_clients_m,
    100 * m.f_clients  / NULLIF(m.active_clients, 0) AS pct_clients_f,
    100 * m.na_clients / NULLIF(m.active_clients, 0) AS pct_clients_na,
    m.total_amount,
    m.m_amount,
    m.f_amount,
    m.na_amount,
    100 * m.m_amount  / NULLIF(m.total_amount, 0) AS pct_amount_m,
    100 * m.f_amount  / NULLIF(m.total_amount, 0) AS pct_amount_f,
    100 * m.na_amount / NULLIF(m.total_amount, 0) AS pct_amount_na

FROM (
    SELECT
        DATE_FORMAT(t.date_new, '%Y-%m-01') AS month_dt,

        COUNT(DISTINCT t.ID_client) AS active_clients,

        COUNT(DISTINCT CASE WHEN c.Gender = 'M' THEN t.ID_client END) AS m_clients,
        COUNT(DISTINCT CASE WHEN c.Gender = 'F' THEN t.ID_client END) AS f_clients,
        COUNT(DISTINCT CASE WHEN c.Gender IS NULL OR c.Gender NOT IN ('M','F')
                            THEN t.ID_client END) AS na_clients,

        SUM(t.Sum_payment) AS total_amount,

        SUM(CASE WHEN c.Gender = 'M' THEN t.Sum_payment ELSE 0 END) AS m_amount,
        SUM(CASE WHEN c.Gender = 'F' THEN t.Sum_payment ELSE 0 END) AS f_amount,
        SUM(CASE WHEN c.Gender IS NULL OR c.Gender NOT IN ('M','F')
                 THEN t.Sum_payment ELSE 0 END) AS na_amount

    FROM transactions t
    LEFT JOIN customers c
           ON c.Id_client = t.ID_client
    WHERE t.date_new >= '2015-06-01'
      AND t.date_new <  '2016-06-01'
    GROUP BY DATE_FORMAT(t.date_new, '%Y-%m-01')
) AS m
ORDER BY m.month_dt;

#возрастные группы клиенто

SELECT
    age_group,
    SUM(check_amount) AS total_amount,
    COUNT(*)          AS operations_count,
    100 * SUM(check_amount) / NULLIF(MAX(totals.all_amount), 0) AS pct_amount_of_total,
    100 * COUNT(*)          / NULLIF(MAX(totals.all_ops), 0)    AS pct_ops_of_total
FROM
(SELECT CASE
            WHEN c.Age IS NULL THEN 'NA'
            ELSE CONCAT(FLOOR(c.Age / 10) * 10, '-', FLOOR(c.Age / 10) * 10 + 9)
        END AS age_group,
        x.check_amount
    FROM
    (SELECT
            t.ID_client,
            t.Id_check,
            SUM(t.Sum_payment) AS check_amount
        FROM transactions t
        WHERE t.date_new >= '2015-06-01'
          AND t.date_new <  '2016-06-01'
        GROUP BY t.ID_client, t.Id_check
    ) x
    LEFT JOIN customers c
           ON c.Id_client = x.ID_client
) g
CROSS JOIN
(SELECT
        SUM(check_amount) AS all_amount,
        COUNT(*)          AS all_ops
    FROM
    (SELECT
            t.ID_client,
            t.Id_check,
            SUM(t.Sum_payment) AS check_amount
        FROM transactions t
        WHERE t.date_new >= '2015-06-01'
          AND t.date_new <  '2016-06-01'
        GROUP BY t.ID_client, t.Id_check
    ) z
) totals
GROUP BY age_group
ORDER BY
    CASE WHEN age_group = 'NA' THEN 9999 ELSE CAST(SUBSTRING_INDEX(age_group, '-', 1) AS UNSIGNED) END;

# Поквартально
SELECT
    q.year_qtr,
    q.age_group,
    q.quarter_amount,
    q.quarter_ops,
    q.quarter_amount / NULLIF(q.quarter_ops, 0) AS avg_check_in_quarter,
    100 * q.quarter_amount / NULLIF(MAX(tq.total_amount_qtr), 0) AS pct_amount_in_quarter,
    100 * q.quarter_ops    / NULLIF(MAX(tq.total_ops_qtr), 0)    AS pct_ops_in_quarter

FROM
(SELECT
        CONCAT(YEAR(x.any_date), '-Q', QUARTER(x.any_date)) AS year_qtr,
        CASE
            WHEN c.Age IS NULL THEN 'NA'
            ELSE CONCAT(FLOOR(c.Age / 10) * 10, '-', FLOOR(c.Age / 10) * 10 + 9)
        END AS age_group,
        SUM(x.check_amount) AS quarter_amount,
        COUNT(*)            AS quarter_ops
    FROM
    (SELECT
            t.ID_client,
            t.Id_check,
            MIN(t.date_new)    AS any_date,
            SUM(t.Sum_payment) AS check_amount
        FROM transactions t
        WHERE t.date_new >= '2015-06-01'
          AND t.date_new <  '2016-06-01'
        GROUP BY t.ID_client, t.Id_check
    ) x
    LEFT JOIN customers c
           ON c.Id_client = x.ID_client
    GROUP BY
        CONCAT(YEAR(x.any_date), '-Q', QUARTER(x.any_date)),
        CASE
            WHEN c.Age IS NULL THEN 'NA'
            ELSE CONCAT(FLOOR(c.Age / 10) * 10, '-', FLOOR(c.Age / 10) * 10 + 9) END
) q
JOIN
(SELECT
        year_qtr,
        SUM(quarter_amount) AS total_amount_qtr,
        SUM(quarter_ops)    AS total_ops_qtr
    FROM
    (SELECT
            CONCAT(YEAR(x.any_date), '-Q', QUARTER(x.any_date)) AS year_qtr,
            SUM(x.check_amount) AS quarter_amount,
            COUNT(*)            AS quarter_ops
        FROM
        (SELECT
                t.ID_client,
                t.Id_check,
                MIN(t.date_new)    AS any_date,
                SUM(t.Sum_payment) AS check_amount
            FROM transactions t
            WHERE t.date_new >= '2015-06-01'
              AND t.date_new <  '2016-06-01'
            GROUP BY t.ID_client, t.Id_check
        ) x
        GROUP BY CONCAT(YEAR(x.any_date), '-Q', QUARTER(x.any_date))
    ) s
    GROUP BY year_qtr
) tq
  ON tq.year_qtr = q.year_qtr
GROUP BY
    q.year_qtr,
    q.age_group,
    q.quarter_amount,
    q.quarter_ops
ORDER BY
    q.year_qtr,
    CASE WHEN q.age_group = 'NA' THEN 9999 ELSE CAST(SUBSTRING_INDEX(q.age_group, '-', 1) AS UNSIGNED) END;

