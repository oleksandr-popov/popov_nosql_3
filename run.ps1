# run.ps1 - Скрипт автоматизації для Neo4j MovieLens (popov_nosql_3)
$ErrorActionPreference = "Stop"

# Шлях до .env файлу
$envPath = if (Test-Path ".env") { ".env" } elseif (Test-Path "../.env") { "../.env" } else { $null }

if ($envPath) {
    Write-Host "Завантаження змінних з $envPath..." -ForegroundColor Cyan
    Get-Content $envPath | ForEach-Object {
        if ($_ -match '^([^#=]+)=(.+)$') {
            [System.Environment]::SetEnvironmentVariable($matches[1], $matches[2])
        }
    }
}

# Налаштування за замовчуванням
$USER = if ($env:NEO4J_USERNAME) { $env:NEO4J_USERNAME } else { "neo4j" }
$PASS = if ($env:NEO4J_PASSWORD) { $env:NEO4J_PASSWORD } else { "password" }
$CONTAINER = "neo4j_movielens"

function Prepare-LocalData {
    Write-Host "`n=== Підготовка локальних даних (MovieLens 1M) ===" -ForegroundColor Yellow
    $URL = "https://files.grouplens.org/datasets/movielens/ml-1m.zip"
    $RAW_DIR = "import/raw"
    $DATA_FILE = Join-Path $RAW_DIR "movies.dat"
    $ZIP_FILE = Join-Path $RAW_DIR "ml-1m.zip"

    if (!(Test-Path $RAW_DIR)) {
        New-Item -ItemType Directory -Path $RAW_DIR | Out-Null
    }

    if (Test-Path $DATA_FILE) {
        Write-Host "Датасет вже завантажено та розпаковано у $RAW_DIR" -ForegroundColor Green
    } else {
        Write-Host "Завантаження датасету з $URL..." -ForegroundColor Cyan
        Invoke-WebRequest -Uri $URL -OutFile $ZIP_FILE
        
        Write-Host "Розпакування архіву..." -ForegroundColor Cyan
        $tempDir = Join-Path $RAW_DIR "tmp"
        Expand-Archive -Path $ZIP_FILE -DestinationPath $tempDir -Force
        Move-Item -Path (Join-Path $tempDir "ml-1m/*") -Destination $RAW_DIR -Force
        Remove-Item -Path $tempDir -Recurse -Force
        
        Remove-Item $ZIP_FILE
        Write-Host "Датасет успішно підготовлено." -ForegroundColor Green
    }

    # Перевірка наявності локальних файлів
    if (!(Test-Path "import/local/movies.csv") -or !(Test-Path "import/local/ratings.csv") -or !(Test-Path "import/local/users.csv")) {
        Write-Host "Локальні CSV файли не знайдено в import/local. Запуск конвертації: python scripts/convert.py" -ForegroundColor Yellow
        python scripts/convert.py
        Write-Host "Конвертація успішно завершена." -ForegroundColor Green
    }
}


Write-Host "`n=== 1. Перевірка інфраструктури (Neo4j) ===" -ForegroundColor Yellow
$running = docker ps --format '{{.Names}}' | Select-String "^${CONTAINER}$"
if ($running) {
    Write-Host "Контейнер $CONTAINER вже працює." -ForegroundColor Green
} else {
    Write-Host "Контейнер не знайдено або зупинено. Запуск через docker compose..." -ForegroundColor Cyan
    docker compose up -d neo4j
    Write-Host "Чекаємо 20 секунд для повної ініціалізації бази даних та плагінів..." -ForegroundColor Cyan
    Start-Sleep -Seconds 20
}

# Функція для запуску Cypher-скриптів
function Exec-Cypher($file) {
    if (Test-Path $file) {
        $timestamp = Get-Date -Format "HH:mm:ss"
        Write-Host "--------------------------------------------------------------------------------"
        Write-Host "[$timestamp] ПОЧАТОК: $file" -ForegroundColor Cyan
        Write-Host "--------------------------------------------------------------------------------"
        
        Get-Content $file | docker exec -i "$CONTAINER" cypher-shell -u "$USER" -p "$PASS" --format verbose
        
        Write-Host "--------------------------------------------------------------------------------"
        Write-Host "[$timestamp] ЗАВЕРШЕНО: $file" -ForegroundColor Cyan
        Write-Host "--------------------------------------------------------------------------------`n"
    } else {
        Write-Host "ПОПЕРЕДЖЕННЯ: Файл $file не знайдено. Пропускаємо." -ForegroundColor Yellow
        $global:LASTEXITCODE = 1
        return
    }
}

Write-Host "`n=== 2. ЗАВАНТАЖЕННЯ ДАНИХ ТА ІНДЕКСАЦІЯ (Cloud) ===" -ForegroundColor Yellow
$ErrorActionPreference = "Continue" # Тимчасово дозволяємо помилки для перевірки статусу
Exec-Cypher "queries/part2_load_cloud.cypher"
if ($LASTEXITCODE -ne 0 -or !(Test-Path "queries/part2_load_cloud.cypher")) {
    Write-Host "--------------------------------------------------------------------------------" -ForegroundColor Red
    Write-Host "ПОМИЛКА Cloud завантаження або файл відсутній. Перехід до локального завантаження..." -ForegroundColor Red
    Write-Host "--------------------------------------------------------------------------------" -ForegroundColor Red
    
    Prepare-LocalData
    
    Write-Host "Запуск локального завантаження (queries/part2_load.cypher)..." -ForegroundColor Cyan
    Exec-Cypher "queries/part2_load.cypher"
}
$ErrorActionPreference = "Stop" # Повертаємо строгий режим


Write-Host "=== 3. ВИКОНАННЯ АНАЛІТИЧНИХ ЗАПИТІВ (ЧАСТИНА 3) ===" -ForegroundColor Yellow
Exec-Cypher "queries/part3.cypher"

Write-Host "=== 4. АНАЛІЗ СУПЕРВУЗЛІВ (ЧАСТИНА 4) ===" -ForegroundColor Yellow
Exec-Cypher "queries/part4_supernodes.cypher"

Write-Host "=== 5. ГРАФОВІ АЛГОРИТМИ GDS (ЧАСТИНА 5) ===" -ForegroundColor Yellow
Exec-Cypher "queries/part5_gds.cypher"

Write-Host "=== РОБОТУ СКРИПТА УСПІШНО ЗАВЕРШЕНО! ===" -ForegroundColor Green
