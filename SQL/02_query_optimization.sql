USE ev_market_ukraine;

-- Перевіряємо наявні індекси
SHOW INDEX FROM registrations;

-- Оновлюємо статистику таблиці після завантаження даних
ANALYZE TABLE registrations;


-- Аналізуємо план виконання запиту до створення індексу
EXPLAIN
SELECT FUEL, COUNT(REGISTRATION_ID)
FROM registrations
GROUP BY FUEL;


-- Створюємо індекс за типом пального 
-- Індекс створено під час первинної оптимізації
-- CREATE INDEX idx_fuel
-- ON registrations (FUEL);

-- Повторно аналізуємо план виконання запиту
-- Результат: type = index, Extra = Using index
EXPLAIN
SELECT FUEL, COUNT(REGISTRATION_ID)
FROM registrations
GROUP BY FUEL;

-- Перевіряємо фактичне виконання запиту
SELECT FUEL, COUNT(REGISTRATION_ID)
FROM registrations
GROUP BY FUEL;