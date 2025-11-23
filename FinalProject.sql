create database final_project;
use final_project
SHOW CREATE TABLE customers;
ALTER TABLE customers
ADD PRIMARY KEY (Id_client);
SET SQL_SAFE_UPDATES = 1;
SET GLOBAL local_infile = 1;


UPDATE customers SET Gender = NULL WHERE Gender = '';
UPDATE customers SET Age = NULL WHERE Age = '';
ALTER TABLE customers modify AGE INT NULL;
SELECT * FROM customers
DROP TABLE Transactions
CREATE TABLE Transactions (
    date_new      DATE,
    Id_check      INT,
    ID_client     INT,
    Count_products DECIMAL(10,3),
    Sum_payment    DECIMAL(10,2)
);


LOAD DATA LOCAL INFILE '/Users//meruert//Desktop//Kaggle//transactions_info.csv'
INTO TABLE Transactions
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

# Задача 1. список клиентов с непрерывной историей за год, то есть каждый месяц на регулярной основе без пропусков 
# за указанный годовой период, средний чек за период 
# с 01.06.2015 по 01.06.2016, средняя сумма покупок за месяц, количество всех операций по клиенту за период;

SELECT
    s.ID_client,
    s.avg_check AS average_check_year,      # средний чек за весь период
    s.total_sum / 12 AS avg_sum_per_month,  # средняя сумма покупок в месяц
    s.total_ops                             # всего операций за период
FROM (
    SELECT
        t.ID_client,
        COUNT(*) AS total_ops,                                    # количество операций
        SUM(t.Sum_payment) AS total_sum,                          # общая сумма за период
        AVG(t.Sum_payment) AS avg_check,                          # средний чек
        COUNT(DISTINCT DATE_FORMAT(t.date_new, '%Y-%m')) AS m_cnt # кол-во месяцев с покупками
    FROM Transactions t
    WHERE t.date_new >= '2015-06-01'
      AND t.date_new <  '2016-06-01'
    GROUP BY t.ID_client
) AS s
WHERE s.m_cnt = 12
ORDER BY s.total_sum DESC;

# Задача 2. информацию в разрезе месяцев:
# средняя сумма чека в месяц;
# среднее количество операций в месяц;
# среднее количество клиентов, которые совершали операции;
# вывести % соотношение M/F/NA в каждом месяце с их долей затрат;

SELECT
    DATE_FORMAT(t.date_new, '%Y-%m') AS month,
    AVG(t.Sum_payment) AS avg_check_in_month,               # средний чек
    COUNT(*) AS ops_count,                                  # операций в месяц
    COUNT(DISTINCT t.ID_client) AS clients_count,           # уникальных клиентов
    COUNT(*) / (SELECT COUNT(*) 
                FROM Transactions 
                WHERE date_new >= '2015-06-01'
                  AND date_new <  '2016-06-01') AS ops_share_year,   # доля операций от года
    SUM(t.Sum_payment) /
        (SELECT SUM(Sum_payment) 
         FROM Transactions
         WHERE date_new >= '2015-06-01'
           AND date_new <  '2016-06-01') AS amount_share_year        # доля суммы от года
FROM Transactions t
WHERE t.date_new >= '2015-06-01'
  AND t.date_new <  '2016-06-01'
GROUP BY DATE_FORMAT(t.date_new, '%Y-%m')
ORDER BY month;

# % соотношение M / F / NA по каждому месяцу
-- агрегаты по месяцам и полу

SELECT
    mg.month,
    mg.gender,
    mg.ops_count,
    mg.total_amount,
    mg.ops_count / mt.total_ops       AS ops_share_in_month,    # доля операций в месяце
    mg.total_amount / mt.total_amount AS amount_share_in_month  # доля суммы в месяце
FROM (
    SELECT
        DATE_FORMAT(t.date_new, '%Y-%m') AS month,
        COALESCE(c.Gender, 'NA') AS gender,
        COUNT(*) AS ops_count,
        SUM(t.Sum_payment) AS total_amount
    FROM Transactions t
    LEFT JOIN customers c ON c.Id_client = t.ID_client
    WHERE t.date_new >= '2015-06-01'
      AND t.date_new <  '2016-06-01'
    GROUP BY
        DATE_FORMAT(t.date_new, '%Y-%m'),
        COALESCE(c.Gender, 'NA')
) AS mg
JOIN (
    SELECT
        DATE_FORMAT(t.date_new, '%Y-%m') AS month,
        COUNT(*) AS total_ops,
        SUM(t.Sum_payment) AS total_amount
    FROM Transactions t
    WHERE t.date_new >= '2015-06-01'
      AND t.date_new <  '2016-06-01'
    GROUP BY DATE_FORMAT(t.date_new, '%Y-%m')
) AS mt
  ON mt.month = mg.month
ORDER BY
    mg.month,
    mg.gender;

# Задача 3 возрастные группы клиентов с шагом 10 лет и отдельно клиентов, 
# у которых нет данной информации, с параметрами сумма и количество операций 
# за весь период, и поквартально - средние показатели и %.

SELECT
    t_age.age_group,
    COUNT(*) AS ops_count,          -- количество операций
    SUM(t_age.Sum_payment) AS total_amount  -- сумма операций
FROM (
    SELECT
        t.date_new,
        t.ID_client,
        t.Sum_payment,
        CASE
            WHEN c.Age IS NULL OR c.Age = '' THEN 'NA'
            ELSE CONCAT(
                FLOOR(CAST(c.Age AS UNSIGNED) / 10) * 10, '-',
                FLOOR(CAST(c.Age AS UNSIGNED) / 10) * 10 + 9
            )
        END AS age_group
    FROM Transactions t
    LEFT JOIN customers c ON c.Id_client = t.ID_client
    WHERE t.date_new >= '2015-06-01'
      AND t.date_new <  '2016-06-01'
) AS t_age
GROUP BY t_age.age_group
ORDER BY t_age.age_group;

# по квартально

SELECT
    q.year_quarter,
    q.age_group,
    q.ops_count,
    q.total_amount,
    q.avg_check,
    q.ops_count / qt.quarter_ops       AS ops_share_quarter,    # доля операций в квартале
    q.total_amount / qt.quarter_amount AS amount_share_quarter  # доля суммы в квартале
FROM (
    # агрегаты по кварталу и возрастной группе
    SELECT
        CONCAT(YEAR(t.date_new), 'Q', QUARTER(t.date_new)) AS year_quarter,
        CASE
            WHEN c.Age IS NULL OR c.Age = '' THEN 'NA'
            ELSE CONCAT(
                FLOOR(CAST(c.Age AS UNSIGNED) / 10) * 10, '-',
                FLOOR(CAST(c.Age AS UNSIGNED) / 10) * 10 + 9
            )
        END AS age_group,
        COUNT(*) AS ops_count,
        SUM(t.Sum_payment) AS total_amount,
        AVG(t.Sum_payment) AS avg_check
    FROM Transactions t
    LEFT JOIN customers c ON c.Id_client = t.ID_client
    WHERE t.date_new >= '2015-06-01'
      AND t.date_new <  '2016-06-01'
    GROUP BY
        CONCAT(YEAR(t.date_new), 'Q', QUARTER(t.date_new)),
        CASE
            WHEN c.Age IS NULL OR c.Age = '' THEN 'NA'
            ELSE CONCAT(
                FLOOR(CAST(c.Age AS UNSIGNED) / 10) * 10, '-',
                FLOOR(CAST(c.Age AS UNSIGNED) / 10) * 10 + 9
            )
        END
) AS q
JOIN (
    # итоги по кварталу (для расчёта процентов)
    SELECT
        CONCAT(YEAR(t.date_new), 'Q', QUARTER(t.date_new)) AS year_quarter,
        COUNT(*) AS quarter_ops,
        SUM(t.Sum_payment) AS quarter_amount
    FROM Transactions t
    WHERE t.date_new >= '2015-06-01'
      AND t.date_new <  '2016-06-01'
    GROUP BY CONCAT(YEAR(t.date_new), 'Q', QUARTER(t.date_new))
) AS qt
  ON qt.year_quarter = q.year_quarter
ORDER BY
    q.year_quarter,
    q.age_group;
