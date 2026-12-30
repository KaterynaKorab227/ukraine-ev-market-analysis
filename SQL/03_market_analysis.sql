-- 1. Дослідження реєстраційних операцій

-- Необхідно отримати перелік операцій, які проводилися з електромобілями та їх кількість за весь досліджуваний період

-- title: Розподіл операцій електромобілів
SELECT
    o.OPER_CODE,
    o.OPER_NAME,
    COUNT(*) AS registrations_count
FROM registrations r JOIN operations o ON r.OPERATION_ID = o.OPERATION_ID
WHERE r.FUEL = 'ЕЛЕКТРО' AND r.IS_DUPLICATE = 0
GROUP BY o.OPER_CODE, o.OPER_NAME
ORDER BY registrations_count DESC;

-- Класифікуємо реєстраційні операції
CREATE OR REPLACE VIEW ev_market AS
SELECT
    r.*,
    CASE WHEN o.OPER_CODE IN (70, 71, 72, 100, 105, 180, 182)
            THEN 'primary_registration'
        WHEN o.OPER_CODE IN (50, 186, 307, 308, 313, 314, 315, 327, 328, 331)
            THEN 'resale'
        ELSE 'other' END AS market_type
FROM registrations r
JOIN operations o ON r.OPERATION_ID = o.OPERATION_ID
WHERE r.FUEL = 'ЕЛЕКТРО' AND r.IS_DUPLICATE = 0;

-- title: Розподіл операцій за категоріями ринку
SELECT
    market_type,
    COUNT(*) AS operations_count
FROM ev_market
GROUP BY market_type
ORDER BY operations_count DESC;

-- Як змінилася кількість первинних реєстрацій електромобілів після повернення ПДВ?

-- 2. Аналіз динаміки первинних реєстрацій та внутрішніх перепродажів

-- title: Помісячна динаміка ринку електромобілів
SELECT
    YEAR(D_REG) AS reg_year,
    MONTH(D_REG) AS reg_month,
    SUM(CASE WHEN market_type = 'primary_registration' THEN 1 ELSE 0 END) AS primary_registrations,
    SUM(CASE WHEN market_type = 'resale'THEN 1 ELSE 0 END) AS resales
FROM ev_market
WHERE market_type IN ('primary_registration', 'resale')
GROUP BY YEAR(D_REG), MONTH(D_REG)
ORDER BY reg_year, reg_month;

-- 3. Порівняння показників ринку за січень–листопад 2024–2026 років
-- title: Річна динаміка первинних реєстрацій та перепродажів
WITH yearly_market AS (
SELECT
    YEAR(D_REG) AS reg_year,
    SUM(CASE WHEN market_type = 'primary_registration' THEN 1 ELSE 0 END) AS primary_registrations,
    SUM(CASE WHEN market_type = 'resale'THEN 1 ELSE 0 END) AS resales
FROM ev_market
WHERE market_type IN ('primary_registration','resale') AND MONTH(D_REG) BETWEEN 1 AND 11
GROUP BY YEAR(D_REG)
ORDER BY reg_year),
-- отримуємо показники попереднього року
previous_year AS (
    SELECT *,
        LAG(primary_registrations) OVER (ORDER BY reg_year) AS prev_primary,
        LAG(resales) OVER (ORDER BY reg_year) AS prev_resales
    FROM yearly_market
)
SELECT
    reg_year,
    primary_registrations,
    resales,
-- Зміна первинних реєстрацій у %
    ROUND((primary_registrations - prev_primary)/ prev_primary * 100, 2) AS primary_change_pct,
-- Зміна внутрішніх перепродажів у %
    ROUND((resales - prev_resales)/ prev_resales * 100, 2) AS resale_change_pct,
-- Рівень компенсації скорочення первинних реєстрацій,%
    CASE WHEN primary_registrations < prev_primary 
         THEN ROUND((resales - prev_resales)/ (prev_primary - primary_registrations) * 100, 2)
         END AS compensation_pct
FROM previous_year
ORDER BY reg_year;

-- За січень-листопад 2026 року порівняно з аналогічним періодом 2025 року кількість первинних реєстрацій
-- імпортованих електромобілів скоротилася на 53,27%.

-- Водночас кількість внутрішніх перепродажів зросла на 61,83%, що компенсувало 48,53% скорочення первинних реєстрацій
-- за кількістю операцій.

-- Гіпотеза H3 підтверджується у межах прийнятої класифікації реєстраційних операцій.

-- 4. Аналіз помісячної динаміки первинних реєстрацій
-- Перевіряємо  приріст реєстрацій в грудні 2025р. і на скільки він відрізнявся від інших місяців досліджуваного періоду.

-- title: Темпи зростання первинних реєстрацій (MoM)
WITH monthly_market AS (
    SELECT
        YEAR(D_REG) AS reg_year,
        MONTH(D_REG) AS reg_month,
        COUNT(*) AS primary_registrations
    FROM ev_market
    WHERE market_type = 'primary_registration'
    GROUP BY YEAR(D_REG), MONTH(D_REG)
),
-- Отримуємо кількість реєстрацій попереднього місяця
previous_month AS (
    SELECT *,
           LAG(primary_registrations) OVER (ORDER BY reg_year, reg_month) AS prev_month
    FROM monthly_market)
SELECT
    reg_year,
    reg_month,
    primary_registrations,
    prev_month,
    ROUND((primary_registrations - prev_month)/ prev_month * 100, 2) AS mom_pct
FROM previous_month
ORDER BY reg_year, reg_month;

-- У грудні 2025 року кількість первинних реєстрацій електромобілів зросла на 187,54% порівняно з листопадом.
-- Це найбільший місячний приріст за досліджуваний період.
-- Цікаво, що, в грудні 2024 року приріст становив 3,95%, а в січні 2026 року зафіксовано падіння на 92,59%.
-- Отримані результати підтримують гіпотезу H1 щодо аномального зростання реєстрацій у грудні 2025 року та можуть свідчити про випереджувальний попит.

-- 5. Оцінка впливу випереджувального попиту

-- title: Оцінка випереджувального попиту
WITH market_data AS (
    SELECT
        YEAR(D_REG) AS reg_year,
        SUM(CASE WHEN MONTH(D_REG) = 11 THEN 1 ELSE 0 END) AS november,
        SUM(CASE WHEN MONTH(D_REG) = 12 THEN 1 ELSE 0 END) AS december,
        SUM(CASE WHEN MONTH(D_REG) BETWEEN 1 AND 11 THEN 1 ELSE 0 END) AS jan_nov
    FROM ev_market
    WHERE market_type = 'primary_registration'
    GROUP BY YEAR(D_REG)
),
-- очікувані обсяги реєстрацій
scenarios AS (
    SELECT
        b.december AS actual_december,
        b.november * a.december / a.november AS expected_seasonal,
        a.december * b.jan_nov / a.jan_nov AS expected_yearly,
        b.jan_nov - c.jan_nov AS registrations_decline
    FROM market_data a JOIN market_data b ON b.reg_year = 2025
         JOIN market_data c ON c.reg_year = 2026
    WHERE a.reg_year = 2024)
SELECT
    actual_december,
    ROUND(expected_seasonal) AS expected_seasonal,
    ROUND(expected_yearly) AS expected_yearly,
    registrations_decline,
-- Частка скорочення за сезонним сценарієм
    ROUND((actual_december - expected_seasonal)/ registrations_decline * 100, 2) AS seasonal_pct,
-- Частка скорочення за річним сценарієм
    ROUND((actual_december - expected_yearly)/ registrations_decline * 100, 2) AS yearly_pct
FROM scenarios;

-- Фактична кількість первинних реєстрацій у грудні 2025 року становила 30 888 автомобілів.
-- За сезонним сценарієм, очікувана кількість реєстрацій становила 11 166, за сценарієм річного зростання – 6 072.

-- За умови перенесення всього надлишкового грудневого попиту з січня–листопада 2026 року випереджувальний попит міг би
-- пояснити від 48,54% до 61,08% скорочення первинних реєстрацій.

-- Результати обох сценаріїв підтримують гіпотезу H2.
-- Оцінка має увоний сценарний характер, вона не доводить причинно-наслідкового зв'язку.