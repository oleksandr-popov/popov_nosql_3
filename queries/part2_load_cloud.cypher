// 1. Завантаження користувачів (User)
// Використовуємо MERGE для створення унікальних вузлів та встановлюємо властивості через ON CREATE SET.
// Конвертуємо типи даних: userId, age та occupation у Integer.
LOAD CSV WITH HEADERS FROM 'https://github.com/oleksandr-opopov/data/raw/refs/heads/main/users.csv' AS row
MERGE (u:User {userId: toInteger(row.userId)})
ON CREATE SET
  u.gender = row.gender,
  u.age = toInteger(row.age),
  u.occupation = toInteger(row.occupation)
WITH count(*) AS users_loaded
RETURN "Завантажено користувачів: " + users_loaded AS summary;

// 2. Завантаження зв'язків між Фільмами та Жанрами
// Для кожного рядка з movies.csv знаходимо існуючий вузол Movie.
// Використовуємо UNWIND та split для розділення рядка жанрів (напр. "Action|Drama") на окремі елементи.
// Створюємо (або знаходимо) вузол Genre та поєднуємо його з фільмом ребром :HAS_GENRE.
LOAD CSV WITH HEADERS FROM 'https://github.com/oleksandr-opopov/data/raw/refs/heads/main/movies.csv' AS row
MERGE (m:Movie {movieId: toInteger(row.movieId)})
ON CREATE SET m.title = row.title
WITH m, row
UNWIND split(row.genres, '|') AS genreName
MERGE (g:Genre {name: genreName})
MERGE (m)-[:HAS_GENRE]->(g)
WITH count(m) AS movies_processed
RETURN "Оброблено фільмів та жанрів: " + movies_processed AS summary;

// 3. Завантаження оцінок (Relationship :RATED)
// Використовуємо APOC periodic iterate для пакетного завантаження (batch processing). 
// Це значно пришвидшує імпорт великих CSV файлів та запобігає переповненню пам'яті.
// batchSize: 10000 документів за одну транзакцію.
CALL apoc.periodic.iterate(
  "LOAD CSV WITH HEADERS FROM 'https://github.com/oleksandr-opopov/data/raw/refs/heads/main/ratings.csv' AS row RETURN row",
  "MATCH (u:User {userId: toInteger(row.userId)})
   MATCH (m:Movie {movieId: toInteger(row.movieId)})
   MERGE (u)-[r:RATED]->(m)
   ON CREATE SET
     r.rating = toInteger(row.rating),
     r.timestamp = toInteger(row.timestamp)",
  {batchSize: 5000, parallel: false}
);

// 4. Оптимізація: Створення обмежень унікальності та індексів
// Гарантуємо унікальність ідентифікаторів користувачів та фільмів.
// Створюємо індекс для пришвидшення пошуку та фільтрації за назвою жанру.
CREATE CONSTRAINT IF NOT EXISTS FOR (u:User) REQUIRE u.userId IS UNIQUE;
CREATE CONSTRAINT IF NOT EXISTS FOR (m:Movie) REQUIRE m.movieId IS UNIQUE;
CREATE INDEX IF NOT EXISTS FOR (g:Genre) ON (g.name);

// 5. Фінальна перевірка імпортованих даних
// Виконуємо підрахунок створених вузлів та зв'язків для контролю цілісності.
// Перевірка кількості вузлів User
MATCH (u:User) RETURN count(u) AS users;

// Перевірка кількості вузлів Movie
MATCH (m:Movie) RETURN count(m) AS movies;

// Перевірка кількості ребер RATED
MATCH ()-[r:RATED]->() RETURN count(r) AS ratings;