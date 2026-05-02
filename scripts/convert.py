import csv
import os

# Шляхи до вхідних файлів (MovieLens 1M)
RAW_PATH = "import/raw"
OUTPUT_PATH = "import/local"

def get_input_file(filename):
    """Шукає файл у RAW_PATH, інакше повертає локальний шлях."""
    raw_file = os.path.join(RAW_PATH, filename)
    if os.path.exists(raw_file):
        return raw_file
    return filename

# Створюємо директорії, якщо їх немає
os.makedirs(RAW_PATH, exist_ok=True)
os.makedirs(OUTPUT_PATH, exist_ok=True)

# movies.dat: MovieID::Title::Genres
movies_in = get_input_file('movies.dat')
print(f"Конвертація {movies_in} -> {OUTPUT_PATH}/movies.csv")
with open(movies_in, encoding='latin-1') as f_in, open(os.path.join(OUTPUT_PATH, 'movies.csv'), 'w', newline='', encoding='utf-8') as f_out:
    writer = csv.writer(f_out)
    writer.writerow(['movieId', 'title', 'genres'])
    for line in f_in:
        parts = line.strip().split('::')
        writer.writerow(parts)

# ratings.dat: UserID::MovieID::Rating::Timestamp
ratings_in = get_input_file('ratings.dat')
print(f"Конвертація {ratings_in} -> {OUTPUT_PATH}/ratings.csv")
with open(ratings_in, encoding='latin-1') as f_in, open(os.path.join(OUTPUT_PATH, 'ratings.csv'), 'w', newline='', encoding='utf-8') as f_out:
    writer = csv.writer(f_out)
    writer.writerow(['userId', 'movieId', 'rating', 'timestamp'])
    count = 0
    for line in f_in:
        if count >= 200000:  # обмежуємо для швидкого тестування
            break
        parts = line.strip().split('::')
        writer.writerow(parts)
        count += 1

# users.dat: UserID::Gender::Age::Occupation::Zip
users_in = get_input_file('users.dat')
print(f"Конвертація {users_in} -> {OUTPUT_PATH}/users.csv")
with open(users_in, encoding='latin-1') as f_in, open(os.path.join(OUTPUT_PATH, 'users.csv'), 'w', newline='', encoding='utf-8') as f_out:
    writer = csv.writer(f_out)
    writer.writerow(['userId', 'gender', 'age', 'occupation'])
    for line in f_in:
        parts = line.strip().split('::')
        writer.writerow(parts[:4])  # zip не потрібен
