// === Частина 4. Запити для виявлення супервузлів ===

// Крок 1. Загальний пошук ТОП-20 вузлів з найбільшою кількістю зв'язків (будь-якого типу та напрямку)
MATCH (n)
RETURN labels(n) AS labels, coalesce(n.title, n.userId, n.name) AS nodeIdent, COUNT { (n)--() } AS degree
ORDER BY degree DESC
LIMIT 20;

// Аналіз за типами вузлів для деталізації відповіді в README:

// 1. ТОП-10 найбільш оцінюваних ФІЛЬМІВ (Вхідні ребра :RATED)
MATCH (m:Movie)<-[r:RATED]-()
RETURN m.title AS title, count(r) AS numRatings
ORDER BY numRatings DESC
LIMIT 10;

// 2. ТОП-10 найактивніших КОРИСТУВАЧІВ (Вихідні ребра :RATED)
MATCH (u:User)-[r:RATED]->()
RETURN u.userId AS userId, count(r) AS numRatings
ORDER BY numRatings DESC
LIMIT 10;

// 3. Ступінь вузлів ЖАНРІВ (Вхідні ребра :HAS_GENRE)
MATCH (g:Genre)<-[r:HAS_GENRE]-()
RETURN g.name AS genre, count(r) AS numMovies
ORDER BY numMovies DESC;