#!/bin/bash

# Зупиняємо скрипт при першій помилці
set -e

# Шлях до .env файлу (перевіряємо поточну та батьківську директорії)
ENV_PATH=""
if [ -f ".env" ]; then
    ENV_PATH=".env"
elif [ -f "../.env" ]; then
    ENV_PATH="../.env"
fi

if [ -n "$ENV_PATH" ]; then
    echo "Завантаження змінних з $ENV_PATH..."
    # Експортуємо змінні, ігноруючи коментарі
    export $(grep -v '^#' "$ENV_PATH" | xargs)
fi

# Налаштування за замовчуванням
USER=${NEO4J_USERNAME:-neo4j}
PASS=${NEO4J_PASSWORD:-password}
CONTAINER="neo4j_movielens"

prepare_local_data() {
    URL="https://files.grouplens.org/datasets/movielens/ml-1m.zip"
    RAW_DIR="import/raw"
    DATA_FILE="$RAW_DIR/movies.dat"

    echo "=== Підготовка локальних даних (MovieLens 1M) ==="
    mkdir -p "$RAW_DIR"

    if [ -f "$DATA_FILE" ]; then
        echo "Датасет вже завантажено та розпаковано у $RAW_DIR"
    else
        echo "Завантаження датасету з $URL..."
        curl -L "$URL" -o "$RAW_DIR/ml-1m.zip"
        
        echo "Розпакування архіву..."
        unzip -q -j "$RAW_DIR/ml-1m.zip" "ml-1m/*" -d "$RAW_DIR"
        
        rm "$RAW_DIR/ml-1m.zip"
        echo "Датасет успішно підготовлено."
    fi

    # Перевірка наявності локальних CSV файлів
    if [ ! -f "import/local/movies.csv" ] || [ ! -f "import/local/ratings.csv" ] || [ ! -f "import/local/users.csv" ]; then
        echo "Локальні CSV файли не знайдено в import/local. Запуск конвертації: python3 scripts/convert.py"
        python3 scripts/convert.py
        echo "Конвертація успішно завершена."
    fi
}


echo "=== 1. Перевірка інфраструктури (Neo4j) ==="
if docker ps --format '{{.Names}}' | grep -Eq "^${CONTAINER}$"; then
    echo "Контейнер $CONTAINER вже працює."
else
    echo "Контейнер не знайдено або зупинено. Запуск через docker compose..."
    docker compose up -d neo4j
    echo "Чекаємо 20 секунд для повної ініціалізації бази даних та плагінів..."
    sleep 20
fi

# Функція для запуску Cypher-скриптів з виводом часу
exec_cypher() {
    local file=$1
    if [ -f "$file" ]; then
        echo "--------------------------------------------------------------------------------"
        echo "[$(date +%T)] ПОЧАТОК: $file"
        echo "--------------------------------------------------------------------------------"
        # Використовуємо docker exec для запуску cypher-shell всередині контейнера
        docker exec -i "$CONTAINER" cypher-shell -u "$USER" -p "$PASS" --format verbose < "$file"
        echo "--------------------------------------------------------------------------------"
        echo "[$(date +%T)] ЗАВЕРШЕНО: $file"
        echo "--------------------------------------------------------------------------------"
        echo ""
    else
        echo "[$(date +%T)] ПОПЕРЕДЖЕННЯ: Файл $file не знайдено. Пропускаємо."
        return 1
    fi
}

echo "=== [$(date +%T)] 2. ЗАВАНТАЖЕННЯ ДАНИХ ТА ІНДЕКСАЦІЯ (Cloud) ==="
if ! exec_cypher "queries/part2_load_cloud.cypher"; then
    echo "--------------------------------------------------------------------------------"
    echo "[$(date +%T)] ПОМИЛКА Cloud завантаження. Перехід до локального завантаження..."
    echo "--------------------------------------------------------------------------------"
    
    prepare_local_data
    
    echo "Запуск локального завантаження (queries/part2_load.cypher)..."
    exec_cypher "queries/part2_load.cypher"
fi

echo "=== [$(date +%T)] 3. ВИКОНАННЯ АНАЛІТИЧНИХ ЗАПИТІВ (ЧАСТИНА 3) ==="
exec_cypher "queries/part3.cypher"

echo "=== [$(date +%T)] 4. АНАЛІЗ СУПЕРВУЗЛІВ (ЧАСТИНА 4) ==="
exec_cypher "queries/part4_supernodes.cypher"

echo "=== [$(date +%T)] 5. ГРАФОВІ АЛГОРИТМИ GDS (ЧАСТИНА 5) ==="
exec_cypher "queries/part5_gds.cypher"

echo "=== [$(date +%T)] РОБОТУ СКРИПТА УСПІШНО ЗАВЕРШЕНО! ==="
