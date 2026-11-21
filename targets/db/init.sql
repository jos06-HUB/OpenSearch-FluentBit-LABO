-- Base de la boutique (exécuté automatiquement au PREMIER démarrage de PostgreSQL)
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE IF NOT EXISTS users (
    id            SERIAL PRIMARY KEY,
    username      VARCHAR(50) UNIQUE NOT NULL,
    password_hash TEXT NOT NULL,
    role          VARCHAR(20) NOT NULL DEFAULT 'client',
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS products (
    id       SERIAL PRIMARY KEY,
    name     VARCHAR(100) NOT NULL,
    category VARCHAR(50)  NOT NULL,
    price    NUMERIC(10,2) NOT NULL,
    stock    INTEGER NOT NULL DEFAULT 0
);

INSERT INTO products (name, category, price, stock) VALUES
  ('Ordinateur portable 14"', 'informatique', 450000, 12),
  ('Souris sans fil',         'informatique',   8500, 80),
  ('Clavier mécanique',       'informatique',  35000, 25),
  ('Écran 24 pouces',         'informatique', 120000, 10),
  ('Disque SSD 1 To',         'stockage',      55000, 30),
  ('Clé USB 64 Go',           'stockage',       6000, 150),
  ('Routeur Wi-Fi 6',         'reseau',        65000, 15),
  ('Switch 8 ports',          'reseau',        25000, 20),
  ('Câble RJ45 5 m',          'reseau',         2500, 200),
  ('Casque audio',            'accessoires',   18000, 40),
  ('Webcam HD',               'accessoires',   22000, 18),
  ('Onduleur 1000 VA',        'energie',       75000,  8);

-- Les comptes utilisateurs ne sont PAS créés ici (pas de mot de passe dans Git) :
-- l'API crée le compte de démonstration au démarrage à partir de la variable
-- APP_DEMO_PASSWORD du .env.
