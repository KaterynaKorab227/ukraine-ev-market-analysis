-- 1. Когортний аналіз перепродажів електромобілів

-- Порівняємо частку електромобілів, перепроданих протягом 30, 60 та 90 днів після первинної реєстрації
-- у грудні 2024 та грудні 2025 року.

-- title: Когортний аналіз перепродажів електромобілів

-- Визначаємо дату першої реєстрації кожного автомобіля
WITH first_registration AS (
    SELECT
        e.VEHICLE_ID,
        MIN(e.D_REG) AS first_reg_date
    FROM ev_market e
    JOIN vehicles v ON e.VEHICLE_ID = v.VEHICLE_ID
    WHERE e.market_type = 'primary_registration'
        AND v.VIN_CONFLICT = 0
        AND v.VIN_FORMAT_OK = 1
    GROUP BY e.VEHICLE_ID),
-- Визначаємо кількість днів до першого перепродажу
resale_days AS (
    SELECT
        f.VEHICLE_ID,
        f.first_reg_date,
        DATEDIFF(MIN(e.D_REG), f.first_reg_date) AS days_to_resale
    FROM first_registration f
    LEFT JOIN ev_market e
        ON f.VEHICLE_ID = e.VEHICLE_ID
        AND e.market_type = 'resale'
        AND e.D_REG > f.first_reg_date
    WHERE MONTH(f.first_reg_date) = 12
        AND YEAR(f.first_reg_date) IN (2024, 2025)
    GROUP BY f.VEHICLE_ID, f.first_reg_date)
-- Розраховуємо частку перепроданих автомобілів
SELECT
    DATE_FORMAT(first_reg_date, '%Y-%m') AS cohort,
    COUNT(*) AS total_vehicles,
    ROUND(AVG(CASE WHEN days_to_resale <= 30 THEN 1 ELSE 0 END) * 100, 2) AS resale_30_pct,
    ROUND(AVG(CASE WHEN days_to_resale <= 60 THEN 1 ELSE 0 END) * 100, 2) AS resale_60_pct,
    ROUND(AVG(CASE WHEN days_to_resale <= 90 THEN 1 ELSE 0 END) * 100, 2) AS resale_90_pct
FROM resale_days
GROUP BY DATE_FORMAT(first_reg_date, '%Y-%m')
ORDER BY cohort;

-- Частка електромобілів, перепроданих протягом перших 30 днів, зросла з 1,30% до 3,25%, тобто у 2,5 раза.

-- Водночас протягом 90 днів частка перепродажів становила 7,71% для грудня 2025 року, 7,86% для грудня 2024 року.

-- Отримані результати свідчать про зростання частки ранніх перепродажів без збільшення загальної частки перепродажів протягом 90 днів.

-- Гіпотеза H4 
-- (Електромобілі, вперше зареєстровані в грудні 2025 року, частіше перепродавалися протягом перших 90 днів, ніж автомобілі, зареєстровані в грудні 2024 року)
-- не підтвердилася.

-- 2. Аналіз перепродажів електромобілів за моделями

-- title: Частка перепродажів електромобілів за моделями протягом 180 днів
WITH first_reg AS (
    SELECT
        e.VEHICLE_ID, e.BRAND, e.MODEL,
        MIN(e.D_REG) AS reg_date
    FROM ev_market e
    JOIN vehicles v ON e.VEHICLE_ID = v.VEHICLE_ID
    WHERE e.market_type = 'primary_registration'
        AND v.VIN_CONFLICT = 0
        AND v.VIN_FORMAT_OK = 1
    GROUP BY e.VEHICLE_ID, e.BRAND, e.MODEL)
SELECT
    f.BRAND,
    f.MODEL,
    COUNT(DISTINCT f.VEHICLE_ID) AS total_vehicles,
    COUNT(DISTINCT r.VEHICLE_ID) AS resold_vehicles,
    ROUND(COUNT(DISTINCT r.VEHICLE_ID) * 100 /
          COUNT(DISTINCT f.VEHICLE_ID), 2) AS resale_pct
FROM first_reg f
LEFT JOIN ev_market r ON f.VEHICLE_ID = r.VEHICLE_ID
    AND r.market_type = 'resale'
    AND DATEDIFF(r.D_REG, f.reg_date) BETWEEN 1 AND 180
WHERE f.reg_date <= DATE_SUB('2026-11-30', INTERVAL 180 DAY)
GROUP BY f.BRAND, f.MODEL
HAVING COUNT(DISTINCT f.VEHICLE_ID) >= 100
ORDER BY resale_pct DESC, total_vehicles DESC;

-- Серед моделей із кількістю первинних реєстрацій від 100 найвищу частку перепродажів протягом перших 180 днів
-- зафіксовано у FCB LEOPARD 3 (42,57%), SKODA ENYAQ (29,68%) та KIA EV5 (27,78%).
-- Серед моделей ТОП-10 найбільшу кількість перепроданих автомобілів має VOLKSWAGEN ID.3 PRO – 175 із 710 (24,65%).
-- Також необхідно враховувати відмінності в обсягах вибірок за окремими моделями.

-- 3. Взаєозвязок кольору та частоти перепродажів

-- title: Частка перепродажів за кольором автомобіля

WITH first_reg AS (
    SELECT
        e.VEHICLE_ID, e.COLOR, e.D_REG,
        ROW_NUMBER() OVER (PARTITION BY e.VEHICLE_ID ORDER BY e.D_REG, e.REGISTRATION_ID) AS rn
    FROM ev_market e JOIN vehicles v ON e.VEHICLE_ID = v.VEHICLE_ID
    WHERE e.market_type = 'primary_registration'
        AND v.VIN_CONFLICT = 0 AND v.VIN_FORMAT_OK = 1)
SELECT
    CASE WHEN f.COLOR IN ('БІЛИЙ', 'ЧОРНИЙ', 'СІРИЙ')
        THEN 'Нейтральні' ELSE 'Інші' END AS color_group,
    COUNT(DISTINCT f.VEHICLE_ID) AS total_vehicles,
    COUNT(DISTINCT r.VEHICLE_ID) AS resold_vehicles,
    ROUND(COUNT(DISTINCT r.VEHICLE_ID) * 100 /COUNT(DISTINCT f.VEHICLE_ID), 2) AS resale_pct
FROM first_reg f
LEFT JOIN ev_market r ON f.VEHICLE_ID = r.VEHICLE_ID
    AND r.market_type = 'resale'
    AND DATEDIFF(r.D_REG, f.D_REG) BETWEEN 1 AND 90
WHERE f.rn = 1
    AND f.D_REG <= DATE_SUB('2026-11-30', INTERVAL 90 DAY)
GROUP BY color_group;

-- Частка перепродажів електромобілів нейтральних кольорів протягом перших 90 днів становила 8,35%, тоді як для автомобілів інших кольорів 7,85%.
-- Різниця становить 0,5%
-- Отримані результати підтримують гіпотезу H7 (Електромобілі нейтральних кольорів дійсно перепродавалися частіше, проте різниця невелика),
-- але не дозволяють встановити точний вплив кольору автомобіля на ймовірність перепродажів.