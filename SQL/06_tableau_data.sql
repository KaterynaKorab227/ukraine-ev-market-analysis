-- Підготовка єдиного набору даних
-- для інтерактивних дашбордів Tableau

-- Класифікація палива та реєстраційних операцій
WITH market_data AS (
    SELECT
        REGISTRATION_ID,
        VEHICLE_ID,
        D_REG,
        BRAND,
        MODEL,
        MAKE_YEAR,
        YEAR(D_REG) - MAKE_YEAR AS vehicle_age,
        COLOR,
        PERSON,
        CASE WHEN FUEL = 'ЕЛЕКТРО' THEN 'Електро'
             WHEN FUEL LIKE '%ЕЛЕКТРО%' THEN 'Гібрид'
             WHEN FUEL IS NULL THEN 'Невідомо'
             ELSE 'Інші' END AS fuel_type,
        CASE WHEN OPER_CODE IN (70, 71, 72, 100, 105, 180, 182) THEN 'Первинна реєстрація'
             WHEN OPER_CODE IN (50, 186, 307, 308, 313, 314, 315, 327, 328, 331) THEN 'Перепродаж'
        END AS market_type
    FROM registrations
    JOIN operations USING (OPERATION_ID)
    WHERE IS_DUPLICATE = 0),
-- Визначаємо послідовність первинних реєстрацій
first_registration AS (
    SELECT
        REGISTRATION_ID,
        VEHICLE_ID,
        D_REG,
        ROW_NUMBER() OVER (PARTITION BY VEHICLE_ID ORDER BY D_REG, REGISTRATION_ID) AS rn
    FROM ev_market
    JOIN vehicles USING (VEHICLE_ID)
    WHERE market_type = 'primary_registration'
        AND VIN_CONFLICT = 0
        AND VIN_FORMAT_OK = 1),
-- Визначаємо дату першого перепродажу
first_resale AS (
    SELECT
        f.REGISTRATION_ID,
        MIN(e.D_REG) AS first_resale_date
    FROM first_registration f
    LEFT JOIN ev_market e ON f.VEHICLE_ID = e.VEHICLE_ID
        AND e.market_type = 'resale'
        AND e.D_REG > f.D_REG
    WHERE f.rn = 1
    GROUP BY f.REGISTRATION_ID)
    
-- Формуємо фінальний набір даних для Tableau
SELECT
    m.D_REG,
    m.BRAND,
    m.MODEL,
    m.MAKE_YEAR,
    m.vehicle_age,
    m.COLOR,
    m.PERSON,
    m.fuel_type,
    m.market_type,
    f.first_resale_date,
    DATEDIFF(f.first_resale_date, m.D_REG) AS days_to_resale,
    CASE WHEN f.REGISTRATION_ID IS NOT NULL THEN 1 ELSE 0 END AS cohort_eligible
FROM market_data m
LEFT JOIN first_resale f ON m.REGISTRATION_ID = f.REGISTRATION_ID
WHERE m.market_type = 'Первинна реєстрація'
    OR (m.market_type = 'Перепродаж'
    AND m.fuel_type = 'Електро');

