// === Базові запити ===

// Запит 1. Знайти всі фільми жанру «Thriller» із середнім рейтингом вище 4.0
// (LIMIT 20 додано для зручності перегляду)
RETURN "--- Завдання 1: Фільми жанру Thriller з рейтингом > 4.0 ---" AS task;
MATCH (g:Genre {name: 'Thriller'})<-[:HAS_GENRE]-(m:Movie)
MATCH (m)<-[r:RATED]-()
WITH m.title AS title, avg(r.rating) AS avgRating, count(r) AS votes
WHERE avgRating > 4.0
RETURN title, avgRating, votes
ORDER BY avgRating DESC
LIMIT 20;

// Запит 2. Знайти користувачів, які поставили оцінку 5 більш ніж 50 фільмам
RETURN "--- Завдання 2: Найактивніші користувачі (більше 50 п'ятірок) ---" AS task;
MATCH (u:User)-[r:RATED {rating: 5}]->(:Movie)
WITH u.userId AS userId, count(r) AS numFives
WHERE numFives > 50
RETURN userId, numFives
ORDER BY numFives DESC
LIMIT 20;


// === Запити середнього рівня ===

// Запит 3. Знайти фільми, які обидва користувачі (userId=1 і userId=2) оцінили високо (≥ 4)
RETURN "--- Завдання 3: Спільні вподобання користувачів 1 та 2 ---" AS task;
MATCH (u1:User {userId: 1})-[r1:RATED]->(m:Movie)<-[r2:RATED]-(u2:User {userId: 2})
WHERE r1.rating >= 4 AND r2.rating >= 4
RETURN m.title AS title, r1.rating AS ratingUser1, r2.rating AS ratingUser2;

// Запит 4. Знайти жанри, чиї фільми стабільно отримують високі оцінки
// (Беремо ТОП-10 за середнім рейтингом серед популярних жанрів)
RETURN "--- Завдання 4: Найпопулярніші жанри за середнім рейтингом ---" AS task;
MATCH (g:Genre)<-[:HAS_GENRE]-(:Movie)<-[r:RATED]-()
WITH g.name AS genreName, avg(r.rating) AS averageRating, count(r) AS ratingCount
WHERE ratingCount > 10000 // Поріг популярності для стабільності
RETURN genreName, averageRating, ratingCount
ORDER BY averageRating DESC
LIMIT 10;


// === Складні запити ===

// Запит 5. Рекомендація «користувачі зі схожими смаками також дивилися»
// Для заданого користувача (userId=1) знайти непереглянуті фільми, високо оцінені схожими користувачами
RETURN "--- Завдання 5: Персоналізовані рекомендації для User 1 ---" AS task;
MATCH (target:User {userId: 1})
// Крок 1: Знаходимо "схожих" користувачів через спільні улюблені фільми
MATCH (target)-[r1:RATED]->(m:Movie)<-[r2:RATED]-(peer:User)
WHERE r1.rating >= 4 AND r2.rating >= 4 AND target <> peer
WITH target, peer, count(m) AS sharedHighRatedMovies
WHERE sharedHighRatedMovies > 10 // Міра схожості

// Крок 2: Знаходимо фільми, які подобаються цим "схожим" користувачам
MATCH (peer)-[r3:RATED]->(rec:Movie)
WHERE r3.rating >= 4
// Крок 3: Виключаємо ті, що цільовий користувач вже бачив
AND NOT (target)-[:RATED]->(rec)

// Крок 4: Агрегуємо та сортуємо рекомендації
RETURN rec.title AS recommendedMovie, count(DISTINCT peer) AS likedByXSimilarUsers, avg(r3.rating) AS avgPeerRating
ORDER BY likedByXSimilarUsers DESC, avgPeerRating DESC
LIMIT 15;

// Запит 6. Знайти найкоротший ланцюжок зв’язку між двома користувачами через спільні фільми
// (Використовуємо userId=1 та userId=100 для прикладу)
RETURN "--- Завдання 6: Найкоротший шлях між User 1 та User 100 ---" AS task;
MATCH p = shortestPath((u1:User {userId: 1})-[:RATED*..6]-(u2:User {userId: 100}))
WHERE u1 <> u2
RETURN p;