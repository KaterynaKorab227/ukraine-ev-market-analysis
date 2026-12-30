SELECT *
FROM ev_market

-- Питання 7. Як змінився вік електромобілів на момент первинної реєстрації
-- Гіпотеза H5. У 2026 році медіанний вік електромобілів на момент первинної реєстрації збільшився

-- 1. Аналіз віку електромобілів на момент первинної реєстрації

-- title: Середній та медіанний вік електромобілів
WITH vehicle_age AS (
    SELECT
        YEAR(D_REG) AS reg_year,
        YEAR(D_REG) - MAKE_YEAR AS age,
        ROW_NUMBER() OVER (PARTITION BY YEAR(D_REG) ORDER BY MAKE_YEAR DESC) AS rn,
        COUNT(*) OVER (PARTITION BY YEAR(D_REG)) AS cnt
    FROM ev_market
    WHERE market_type = 'primary_registration'
        AND MONTH(D_REG) <= 11
        AND MAKE_YEAR BETWEEN 1 AND YEAR(D_REG))
SELECT
    reg_year,
    COUNT(*) AS total_vehicles,
    ROUND(AVG(age), 2) AS avg_age,
    AVG(CASE WHEN rn IN ((cnt+1) DIV 2, (cnt+2) DIV 2) THEN age END) AS median_age
FROM vehicle_age
GROUP BY reg_year
ORDER BY reg_year;

-- У січні -листопаді 2026 року середній вік електромобілів на момент первинної реєстрації збільшився з 3,88 до 4,74 року
-- порівняно з таким же періодом 2025 року.
-- Медіанний вік зріс із 3 до 4 років,що свідчить про зміщення структури первинних реєстрацій
-- у бік старших автомобілів.
-- Гіпотеза H5 підтвердилася.

-- 2. Аналіз первинних реєстрацій за типом власника

-- title: Розподіл реєстрацій за типом власника
SELECT
    PERSON,
    COUNT(*) AS registrations_count
FROM ev_market
WHERE market_type = 'primary_registration'
GROUP BY PERSON;

-- title: Структура первинних реєстрацій за типом власника
SELECT
    YEAR(D_REG) AS reg_year,
    SUM(CASE WHEN PERSON = 'P' THEN 1 ELSE 0 END) AS individuals,
    SUM(CASE WHEN PERSON = 'J' THEN 1 ELSE 0 END) AS legal_entities,
    ROUND(AVG(CASE WHEN PERSON = 'P' THEN 1 ELSE 0 END)* 100, 2) AS individuals_pct,
    ROUND(AVG(CASE WHEN PERSON = 'J' THEN 1 ELSE 0 END)* 100, 2) AS legal_entities_pct
FROM ev_market
WHERE market_type = 'primary_registration'
    AND MONTH(D_REG) <= 11
GROUP BY YEAR(D_REG)
ORDER BY reg_year;

-- Протягом нашого періоду понад 95% первинних реєстрацій електромобілів здійснили фізичні особі.
-- У 2026 році частка юридичних осіб зросла з 3,24% до 4,42% порівняно з аналогічним періодом 2025 року.
-- Кількість реєстрацій скоротилася в обох категоріях, проте серед юридичних осіб темпи скорочення були нижчими.

-- title: Перелік типів палива
SELECT
    FUEL,
    COUNT(*) AS registrations_count
FROM registrations
WHERE IS_DUPLICATE = 0
GROUP BY FUEL
ORDER BY registrations_count DESC;

-- title: Структура первинних реєстрацій за типом палива
SELECT
    YEAR(D_REG) AS reg_year,
    COUNT(*) AS total_registrations,
    SUM(CASE WHEN FUEL LIKE '%ЕЛЕКТРО%' AND FUEL <> 'ЕЛЕКТРО' THEN 1 ELSE 0 END) AS hybrid_count,
    SUM(CASE WHEN FUEL = 'ЕЛЕКТРО' THEN 1 ELSE 0 END) AS electric_count,
    ROUND(SUM(CASE WHEN FUEL LIKE '%ЕЛЕКТРО%' AND FUEL <> 'ЕЛЕКТРО' THEN 1 ELSE 0 END) / COUNT(*) * 100, 2) AS hybrid_pct,
    ROUND(SUM(CASE WHEN FUEL = 'ЕЛЕКТРО' THEN 1 ELSE 0 END) / COUNT(*) * 100, 2) AS electric_pct
FROM registrations r
JOIN operations o ON r.OPERATION_ID = o.OPERATION_ID
WHERE r.IS_DUPLICATE = 0
    AND o.OPER_CODE IN (70, 71, 72, 100, 105, 180, 182)
    AND MONTH(r.D_REG) <= 11
GROUP BY YEAR(D_REG)
ORDER BY reg_year;

-- У січні–листопаді 2026 року порівняно з аналогічним періодом 2025 року частка електромобілів скоротилася
-- з 25,09% до 12,78%, водночас частка гібридів зросла з 9,23% до 13,75%.
-- Гіпотеза H6 (У 2026р. частка гібридних авто серед первинних реєстрацій легкових атвто зросла) підтверджується.

-- 10. Аналіз стійкості брендів та моделей електромобілів

-- title: Динаміка первинних реєстрацій за брендами
WITH brand_data AS (
    SELECT
        BRAND,
        SUM(CASE WHEN YEAR(D_REG) = 2025 THEN 1 ELSE 0 END) AS reg_2025,
        SUM(CASE WHEN YEAR(D_REG) = 2026 THEN 1 ELSE 0 END) AS reg_2026
    FROM ev_market
    WHERE market_type = 'primary_registration'
        AND MONTH(D_REG) <= 11
        AND YEAR(D_REG) IN (2025, 2026)
    GROUP BY BRAND
    HAVING reg_2025 >= 100
)
SELECT
    BRAND,
    reg_2025,
    reg_2026,
    ROUND((reg_2026 - reg_2025) / reg_2025 * 100, 2) AS change_pct
FROM brand_data
ORDER BY change_pct DESC;

-- Серед 35 досліджуваних брендів лише TOYOTA +43,75% та MG +23,16% продемонстрували зростання.
-- Найменше скорочення зафіксовано у CHEVROLET -9,28%.
-- TESLA зберегла лідерство за кількістю реєстрацій, попри скорочення на 47,49%.

-- title: Динаміка первинних реєстрацій за моделями
WITH model_data AS (
    SELECT
        BRAND,
        MODEL,
        SUM(CASE WHEN YEAR(D_REG) = 2025 THEN 1 ELSE 0 END) AS reg_2025,
        SUM(CASE WHEN YEAR(D_REG) = 2026 THEN 1 ELSE 0 END) AS reg_2026
    FROM ev_market
    WHERE market_type = 'primary_registration'
        AND MONTH(D_REG) <= 11
        AND YEAR(D_REG) IN (2025, 2026)
    GROUP BY BRAND, MODEL
    HAVING reg_2025 >= 100
)
SELECT
    BRAND,
    MODEL,
    reg_2025,
    reg_2026,
    ROUND((reg_2026 - reg_2025) / reg_2025 * 100, 2) AS change_pct
FROM model_data
ORDER BY change_pct DESC;

-- Серед досліджуваних моделей лише 8 продемонстрували зростання кількості первинних реєстрацій.
-- Найбільше зростання зафіксовано у BYD SEA LION 06 +106,03% , KIA EV6 +27,15% та TOYOTA BZ4X +22,76%.
-- Результати свідчать про нерівномірну динаміку окремих моделей навіть у межах одного бренду.