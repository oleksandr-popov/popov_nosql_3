// ==============================================================================
// Частина 5 — Графові алгоритми через GDS
// ==============================================================================

// ==============================================================================
// 5.1. PageRank на графі фільмів
// ==============================================================================

// Крок 1: матеріалізуємо ребра фільм-фільм через спільних користувачів (пакетно)
// Збільшено batchSize для прискорення, parallel: true для використання всіх ядер
CALL apoc.periodic.iterate(
  "MATCH (m1:Movie) RETURN m1",
  "MATCH (m1)<-[r1:RATED]-(u:User)-[r2:RATED]->(m2:Movie)
   WHERE r1.rating >= 4 AND r2.rating >= 4 AND elementId(m1) < elementId(m2)
   WITH m1, m2, count(u) AS weight
   WHERE weight > 15
   MERGE (m1)-[co:CO_RATED]-(m2) SET co.weight = weight",
  {batchSize: 2000, parallel: true, concurrency: 4}
);

// Крок 2: створюємо проєкцію (Native Map syntax)
CALL gds.graph.project(
  'movieGraph',
  'Movie',
  {
    CO_RATED: {
      orientation: 'UNDIRECTED',
      properties: ['weight']
    }
  }
)
YIELD graphName, nodeCount, relationshipCount;

// Крок 3: Запускаємо PageRank
CALL gds.pageRank.stream('movieGraph', {
  relationshipWeightProperty: 'weight'
})
YIELD nodeId, score
MATCH (m:Movie) WHERE elementId(m) = nodeId
RETURN m.title AS title, score
ORDER BY score DESC
LIMIT 20;

// Крок 4: Очищення
CALL gds.graph.drop('movieGraph');
CALL apoc.periodic.iterate("MATCH ()-[co:CO_RATED]-() RETURN co", "DELETE co", {batchSize: 5000, parallel: true});


// ==============================================================================
// 5.2. Виявлення спільнот (Louvain)
// ==============================================================================

// Крок 1: матеріалізуємо ребра користувач-користувач (пакетно)
// Використовуємо вищий поріг (weight > 15) для прискорення та чистіших кластерів
CALL apoc.periodic.iterate(
  "MATCH (u:User) RETURN u",
  "MATCH (u)-[r1:RATED]->(m:Movie)<-[r2:RATED]-(peer:User)
   WHERE r1.rating >= 4 AND r2.rating >= 4 AND elementId(u) < elementId(peer)
   WITH u, peer, count(m) AS weight
   WHERE weight > 15
   MERGE (u)-[sim:SIMILAR]-(peer) SET sim.weight = weight",
  {batchSize: 20, parallel: true, concurrency: 4}
);

// Крок 2: створюємо проєкцію
CALL gds.graph.project(
  'userSimilarity',
  'User',
  {
    SIMILAR: {
      orientation: 'UNDIRECTED',
      properties: ['weight']
    }
  }
)
YIELD graphName, nodeCount, relationshipCount;

// Крок 3: Запускаємо Louvain
CALL gds.louvain.write('userSimilarity', {
  writeProperty: 'louvainCommunity'
})
YIELD communityCount, modularity;

// Крок 4а: Аналіз кластерів
MATCH (u:User)
WHERE u.louvainCommunity IS NOT NULL
RETURN u.louvainCommunity AS communityId, count(u) AS size
ORDER BY size DESC
LIMIT 10;

// Крок 4б: Аналіз жанрів
MATCH (u:User)
WHERE u.louvainCommunity IS NOT NULL
WITH u.louvainCommunity AS commId, u
MATCH (u)-[r:RATED]->(m:Movie)-[:HAS_GENRE]->(g:Genre)
WHERE r.rating >= 4
WITH commId, g.name AS genreName, count(*) AS genreVotes
WITH commId, genreName, genreVotes
ORDER BY genreVotes DESC
WITH commId, collect({genre: genreName, votes: genreVotes})[0..3] AS topGenres
RETURN commId, topGenres
ORDER BY commId;

// Крок 5: Очищення
CALL gds.graph.drop('userSimilarity');
CALL apoc.periodic.iterate("MATCH ()-[sim:SIMILAR]-() RETURN sim", "DELETE sim", {batchSize: 5000, parallel: true});
MATCH (u:User) REMOVE u.louvainCommunity;


// ==============================================================================
// 5.3. Найкоротший шлях між користувачами (Dijkstra)
// ==============================================================================

// Крок 1: матеріалізуємо ребра
CALL apoc.periodic.iterate(
  "MATCH (u:User) RETURN u",
  "MATCH (u)-[r1:RATED]->(m:Movie)<-[r2:RATED]-(peer:User)
   WHERE r1.rating >= 4 AND r2.rating >= 4 AND elementId(u) < elementId(peer)
   WITH u, peer, count(m) AS weight
   WHERE weight > 15
   MERGE (u)-[sim:SIMILAR]-(peer)
   SET sim.weight = weight, sim.cost = 1.0 / toFloat(weight)",
  {batchSize: 5000, parallel: true, concurrency: 4}
);

// Крок 2: проєкція
CALL gds.graph.project(
  'userGraph',
  'User',
  {
    SIMILAR: {
      orientation: 'UNDIRECTED',
      properties: ['cost']
    }
  }
)
YIELD graphName, nodeCount, relationshipCount;

// Крок 3: Запуск Дейкстри
MATCH (source:User {userId: 1}), (target:User {userId: 1000})
CALL gds.shortestPath.dijkstra.stream('userGraph', {
    sourceNode: source,
    targetNode: target,
    relationshipWeightProperty: 'cost'
})
YIELD index, sourceNode, targetNode, totalCost, nodeIds, costs
RETURN
    gds.util.asNode(sourceNode).userId AS sourceUserId,
    gds.util.asNode(targetNode).userId AS targetUserId,
    totalCost,
    [nodeId IN nodeIds | gds.util.asNode(nodeId).userId] AS pathUserIds;

// Очищення
CALL gds.graph.drop('userGraph');
CALL apoc.periodic.iterate("MATCH ()-[sim:SIMILAR]-() RETURN sim", "DELETE sim", {batchSize: 5000, parallel: true});