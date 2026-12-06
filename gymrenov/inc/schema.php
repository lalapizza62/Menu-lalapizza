<?php
/** Création des tables (idempotente) et valeurs par défaut. */

function schema_ensure(PDO $pdo): void
{
    $pdo->exec(<<<SQL
CREATE TABLE IF NOT EXISTS settings (k TEXT PRIMARY KEY, v TEXT);
CREATE TABLE IF NOT EXISTS admins (
  id INTEGER PRIMARY KEY AUTOINCREMENT, email TEXT UNIQUE NOT NULL, name TEXT,
  password_hash TEXT NOT NULL, created_at TEXT
);
CREATE TABLE IF NOT EXISTS clients (
  id INTEGER PRIMARY KEY AUTOINCREMENT, company TEXT NOT NULL, contact TEXT, email TEXT UNIQUE COLLATE NOCASE,
  phone TEXT, address TEXT, notes TEXT, password_hash TEXT, must_change_pw INTEGER DEFAULT 1,
  active INTEGER DEFAULT 1, last_login TEXT, created_at TEXT
);
CREATE TABLE IF NOT EXISTS models (
  id INTEGER PRIMARY KEY AUTOINCREMENT, family TEXT NOT NULL, brand TEXT, name TEXT NOT NULL,
  photo TEXT, sort INTEGER DEFAULT 0
);
CREATE TABLE IF NOT EXISTS equipment (
  id INTEGER PRIMARY KEY AUTOINCREMENT, client_id INTEGER NOT NULL REFERENCES clients(id) ON DELETE CASCADE,
  model_id INTEGER REFERENCES models(id) ON DELETE SET NULL, label TEXT, serial TEXT,
  firmware_ok INTEGER DEFAULT 0, firmware_date TEXT, firmware_version TEXT,
  state TEXT DEFAULT 'ok', notes TEXT, photo TEXT, sort INTEGER DEFAULT 0, created_at TEXT
);
CREATE TABLE IF NOT EXISTS interventions (
  id INTEGER PRIMARY KEY AUTOINCREMENT, client_id INTEGER NOT NULL REFERENCES clients(id) ON DELETE CASCADE,
  date TEXT NOT NULL, time TEXT, title TEXT NOT NULL, details TEXT, status TEXT DEFAULT 'planned',
  series_id TEXT, report TEXT, observations TEXT, done_at TEXT, created_at TEXT
);
CREATE INDEX IF NOT EXISTS idx_int_date ON interventions(date);
CREATE INDEX IF NOT EXISTS idx_int_client ON interventions(client_id);
CREATE TABLE IF NOT EXISTS intervention_photos (
  id INTEGER PRIMARY KEY AUTOINCREMENT, intervention_id INTEGER NOT NULL REFERENCES interventions(id) ON DELETE CASCADE,
  file TEXT NOT NULL, caption TEXT
);
CREATE TABLE IF NOT EXISTS intervention_items (
  id INTEGER PRIMARY KEY AUTOINCREMENT, intervention_id INTEGER NOT NULL REFERENCES interventions(id) ON DELETE CASCADE,
  equipment_id INTEGER NOT NULL REFERENCES equipment(id) ON DELETE CASCADE,
  state TEXT DEFAULT 'ok', note TEXT, UNIQUE(intervention_id, equipment_id)
);
CREATE TABLE IF NOT EXISTS requests (
  id INTEGER PRIMARY KEY AUTOINCREMENT, intervention_id INTEGER NOT NULL REFERENCES interventions(id) ON DELETE CASCADE,
  client_id INTEGER NOT NULL REFERENCES clients(id) ON DELETE CASCADE, kind TEXT NOT NULL,
  old_date TEXT, old_time TEXT, old_title TEXT,
  new_date TEXT, new_time TEXT, new_title TEXT, new_details TEXT, message TEXT,
  status TEXT DEFAULT 'pending', admin_note TEXT, created_at TEXT, decided_at TEXT, seen_by_client INTEGER DEFAULT 0
);
CREATE TABLE IF NOT EXISTS gallery (
  id INTEGER PRIMARY KEY AUTOINCREMENT, type TEXT NOT NULL, file TEXT NOT NULL, title TEXT, caption TEXT,
  sort INTEGER DEFAULT 0, visible INTEGER DEFAULT 1, created_at TEXT
);
CREATE TABLE IF NOT EXISTS messages (
  id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, email TEXT, phone TEXT, company TEXT, body TEXT,
  is_read INTEGER DEFAULT 0, created_at TEXT
);
CREATE TABLE IF NOT EXISTS series (
  id TEXT PRIMARY KEY, client_id INTEGER NOT NULL REFERENCES clients(id) ON DELETE CASCADE, step TEXT NOT NULL,
  start_date TEXT NOT NULL, until TEXT, time TEXT, title TEXT, details TEXT, last_n INTEGER DEFAULT 0,
  active INTEGER DEFAULT 1, created_at TEXT
);
CREATE TABLE IF NOT EXISTS login_attempts (id INTEGER PRIMARY KEY AUTOINCREMENT, ip TEXT, area TEXT, at TEXT);
CREATE TABLE IF NOT EXISTS workspaces (
  client_id INTEGER PRIMARY KEY REFERENCES clients(id) ON DELETE CASCADE, data TEXT, updated_at TEXT
);
CREATE TABLE IF NOT EXISTS client_history (
  id INTEGER PRIMARY KEY AUTOINCREMENT, client_id INTEGER NOT NULL REFERENCES clients(id) ON DELETE CASCADE,
  type TEXT, title TEXT, data TEXT, created_at TEXT
);
CREATE INDEX IF NOT EXISTS idx_hist_client ON client_history(client_id);
CREATE TABLE IF NOT EXISTS documents (
  id INTEGER PRIMARY KEY AUTOINCREMENT, client_id INTEGER NOT NULL REFERENCES clients(id) ON DELETE CASCADE,
  type TEXT NOT NULL, title TEXT, number TEXT, file TEXT NOT NULL, amount TEXT, link TEXT,
  intervention_id INTEGER REFERENCES interventions(id) ON DELETE SET NULL, visible INTEGER DEFAULT 1, created_at TEXT
);
CREATE INDEX IF NOT EXISTS idx_doc_client ON documents(client_id);
SQL);

    $ver = (int) $pdo->query('PRAGMA user_version')->fetchColumn();
    if ($ver < 2) migrate_v2($pdo);

    if ((int) $pdo->query('SELECT COUNT(*) FROM models')->fetchColumn() === 0) {
        $seed = [
            ['rower', 'Concept2', 'RowErg'], ['rower', 'Rogue', 'Echo Rower'], ['rower', 'Assault', 'AssaultRower'],
            ['ski', 'Concept2', 'SkiErg'], ['ski', 'Rogue', 'Echo SKI'],
            ['bike', 'Concept2', 'BikeErg'], ['bike', 'Rogue', 'Echo Bike'], ['bike', 'Assault', 'AssaultBike'],
            ['treadmill', 'Assault', 'AssaultRunner'], ['strength', 'Concept2', 'StrengthErg'],
        ];
        $st = $pdo->prepare('INSERT INTO models(family, brand, name, sort) VALUES(?,?,?,?)');
        foreach ($seed as $i => $m) $st->execute([$m[0], $m[1], $m[2], $i]);
    }
    if ($ver < 3) {
        if (!isset(table_columns($pdo, 'series')['days'])) $pdo->exec('ALTER TABLE series ADD COLUMN days TEXT');
        if ($ver >= 2) $pdo->exec('PRAGMA user_version = 3');
    }
    if ($ver < 4) migrate_v4($pdo);
    if ($ver < 5) migrate_v5($pdo);
    if ($ver < 2) {
        // Lien entre le catalogue du site et les modèles de l'appli Devis / Intervention
        foreach (APP_MODEL_MAP as $appId => [$brand, $name]) {
            $pdo->prepare('UPDATE models SET app_id = ? WHERE app_id IS NULL AND brand = ? AND name = ?')->execute([$appId, $brand, $name]);
        }
        $pdo->exec('PRAGMA user_version = 5');
    }
}

/** Modèles de l'appli (identifiant => marque, nom dans le catalogue). */
const APP_MODEL_MAP = [
    'c2row' => ['Concept2', 'RowErg'], 'echorow' => ['Rogue', 'Echo Rower'], 'arow' => ['Assault', 'AssaultRower'],
    'ski' => ['Concept2', 'SkiErg'], 'echoski' => ['Rogue', 'Echo SKI'],
    'bike' => ['Concept2', 'BikeErg'], 'echobike' => ['Rogue', 'Echo Bike'], 'abike' => ['Assault', 'AssaultBike'],
    'arun' => ['Assault', 'AssaultRunner'], 'str' => ['Concept2', 'StrengthErg'],
];
/** Modèle de l'appli à utiliser par défaut pour une famille du catalogue (liste des travaux). */
const APP_FAMILY_DEFAULT = ['rower' => 'c2row', 'ski' => 'ski', 'bike' => 'bike', 'treadmill' => 'arun', 'strength' => 'str', 'other' => 'str'];

function table_columns(PDO $pdo, string $table): array
{
    $cols = [];
    foreach ($pdo->query("PRAGMA table_info($table)")->fetchAll(PDO::FETCH_ASSOC) as $c) $cols[$c['name']] = $c;
    return $cols;
}

/** Version 2 : fiches clients complètes (facturation, Qonto), e-mail facultatif. */
function migrate_v2(PDO $pdo): void
{
    $cols = table_columns($pdo, 'clients');
    if (!empty($cols['email']['notnull'])) {
        // L'e-mail devient facultatif (prospects créés depuis un devis) : on reconstruit la table.
        $pdo->exec('PRAGMA foreign_keys = OFF');
        $pdo->beginTransaction();
        $pdo->exec(<<<SQL
CREATE TABLE clients_v2 (
  id INTEGER PRIMARY KEY AUTOINCREMENT, company TEXT NOT NULL, contact TEXT, email TEXT UNIQUE COLLATE NOCASE,
  phone TEXT, address TEXT, notes TEXT, password_hash TEXT, must_change_pw INTEGER DEFAULT 1,
  active INTEGER DEFAULT 1, last_login TEXT, created_at TEXT
);
INSERT INTO clients_v2(id, company, contact, email, phone, address, notes, password_hash, must_change_pw, active, last_login, created_at)
  SELECT id, company, contact, NULLIF(email, ''), phone, address, notes, password_hash, must_change_pw, active, last_login, created_at FROM clients;
DROP TABLE clients;
ALTER TABLE clients_v2 RENAME TO clients;
SQL);
        $pdo->commit();
        $pdo->exec('PRAGMA foreign_keys = ON');
        $cols = table_columns($pdo, 'clients');
    }
    foreach (['kind' => "TEXT DEFAULT 'pro'", 'siren' => 'TEXT', 'first_name' => 'TEXT', 'last_name' => 'TEXT', 'street' => 'TEXT',
              'zip' => 'TEXT', 'city' => 'TEXT', 'qonto_id' => 'TEXT', 'qonto_name' => 'TEXT'] as $c => $def) {
        if (!isset($cols[$c])) $pdo->exec("ALTER TABLE clients ADD COLUMN $c $def");
    }
    if (!isset(table_columns($pdo, 'models')['app_id'])) $pdo->exec('ALTER TABLE models ADD COLUMN app_id TEXT');
    if (!isset(table_columns($pdo, 'intervention_items')['tasks'])) $pdo->exec('ALTER TABLE intervention_items ADD COLUMN tasks TEXT');
    if (!isset(table_columns($pdo, 'interventions')['tech'])) $pdo->exec('ALTER TABLE interventions ADD COLUMN tech TEXT');
}

function default_settings(): array
{
    return [
        'company_name' => 'GymRénov',
        'contact_phone' => '06 77 46 72 21',
        'contact_email' => 'gymrenov@gmail.com',
        'notify_email' => '',
        'zone' => 'Nord et Pas-de-Calais · Déplacement compris jusqu’à 30 km',
        'brands' => 'Concept2 · Rogue Echo · Assault',
        'hero_kicker' => 'Nettoyage · Révision · Mise à jour des ergos',
        'hero_title' => 'Vos ergos prêts à l’effort.',
        'hero_text' => 'Nettoyage, démontage, révision et mise à jour des moniteurs de vos rameurs, SkiErg et vélos. Hors créneaux de cours, avec un rapport photo à chaque passage.',
        'about_title' => 'Un parc machine qui tourne comme au premier jour',
        'about_text' => "La poussière, la sueur et la magnésie usent vos machines bien plus vite qu’on ne le croit. GymRénov intervient dans votre box, en dehors des créneaux de cours, pour démonter, nettoyer, désinfecter et réviser chaque appareil.\n\nÀ chaque passage, vous recevez un compte rendu détaillé avec l’état de chaque machine, les photos et les points à surveiller. Tout est consultable dans votre espace client.",
        'steps' => "Démontage|Carters ouverts, ventilateur et volant d’inertie dégagés.\nNettoyage & désinfection|Aspiration, dégraissage, désinfection de toutes les surfaces de contact.\nRévision mécanique|Chaîne graissée et tendue, câbles, sangles, visserie, piles du moniteur.\nMoniteurs à jour|Mise à jour des programmes, numéro de série et rapport photo à chaque passage.",
        'offers' => "Mensuel|dès 250 €|HT / mois|Votre parc entretenu toute l’année, passages planifiés et suivi en ligne.|1\nPack ergo|dès 13 €|HT / appareil|Remise en état ponctuelle, appareil par appareil.|0\nJournée|dès 100 €|HT / jour|Grand nettoyage, préparation d’une réouverture ou d’un événement.|0",
        'prices' => "Rameur Concept2 RowErg|14 €|19 €\nRameur Rogue Echo / AssaultRower|16 €|22 €\nSkiErg Concept2|15 €|21 €\nSkiErg Rogue Echo SKI|17 €|24 €\nVélo Concept2 BikeErg|13 €|18 €\nVélo Rogue Echo Bike|15 €|20 €\nVélo AssaultBike|15 €|21 €\nTapis AssaultRunner|20 €|29 €\nConcept2 StrengthErg|15 €|22 €",
        'prices_note' => 'Prix HT par appareil et par passage, TVA 20 % en sus. Remise volume : −5 % dès 4 machines, −10 % dès 10, −15 % dès 20. En contrat : trimestriel −10 %, 2 fois par an −5 %.',
        'portal_pitch' => 'Chaque client dispose de son espace sécurisé : planning des interventions, comptes rendus avec photos, inventaire complet de ses machines avec numéros de série et état des mises à jour.',
        'footer_text' => 'Nettoyage, désinfection et entretien de matériel sportif.',
        'legal_text' => '',
    ];
}

/**
 * Version 4 : synchronisation avec l'appli iPhone. Chaque client, machine et intervention
 * reçoit un identifiant stable (uuid) et une date de modification tenue à jour par SQLite
 * lui-même (déclencheurs), quelle que soit la page du site qui fait la modification.
 * Les suppressions sont notées dans sync_deleted pour être répercutées sur l'appli.
 */
const SYNC_TABLES = ['clients', 'equipment', 'interventions'];
const SQL_UUID = "(hex(randomblob(4))||'-'||hex(randomblob(2))||'-4'||substr(hex(randomblob(2)),2)||'-8'||substr(hex(randomblob(2)),2)||'-'||hex(randomblob(6)))";
const SQL_STAMP = "strftime('%Y-%m-%dT%H:%M:%fZ','now')";

function migrate_v4(PDO $pdo): void
{
    $pdo->exec('CREATE TABLE IF NOT EXISTS sync_deleted (id INTEGER PRIMARY KEY AUTOINCREMENT, kind TEXT NOT NULL, uuid TEXT NOT NULL, at TEXT NOT NULL)');
    $pdo->exec('CREATE INDEX IF NOT EXISTS idx_sync_deleted_at ON sync_deleted(at)');
    foreach (SYNC_TABLES as $t) {
        $cols = table_columns($pdo, $t);
        foreach (['uuid' => 'TEXT', 'updated_at' => 'TEXT', 'app_data' => 'TEXT'] as $c => $def) {
            if (!isset($cols[$c])) $pdo->exec("ALTER TABLE $t ADD COLUMN $c $def");
        }
        $pdo->exec("UPDATE $t SET uuid = " . SQL_UUID . " WHERE uuid IS NULL OR uuid = ''");
        $pdo->exec("UPDATE $t SET updated_at = " . SQL_STAMP . " WHERE updated_at IS NULL");
        $pdo->exec("CREATE UNIQUE INDEX IF NOT EXISTS idx_{$t}_uuid ON $t(uuid)");
        $pdo->exec("CREATE INDEX IF NOT EXISTS idx_{$t}_upd ON $t(updated_at)");
        $pdo->exec("CREATE TRIGGER IF NOT EXISTS sync_{$t}_ins AFTER INSERT ON $t BEGIN
            UPDATE $t SET uuid = COALESCE(NULLIF(NEW.uuid, ''), " . SQL_UUID . "), updated_at = " . SQL_STAMP . " WHERE id = NEW.id; END");
        $pdo->exec("CREATE TRIGGER IF NOT EXISTS sync_{$t}_upd AFTER UPDATE ON $t WHEN NEW.updated_at IS OLD.updated_at BEGIN
            UPDATE $t SET updated_at = " . SQL_STAMP . " WHERE id = NEW.id; END");
        $kind = ['clients' => 'facility', 'equipment' => 'asset', 'interventions' => 'visit'][$t];
        $pdo->exec("CREATE TRIGGER IF NOT EXISTS sync_{$t}_del AFTER DELETE ON $t WHEN OLD.uuid IS NOT NULL BEGIN
            INSERT INTO sync_deleted(kind, uuid, at) VALUES('$kind', OLD.uuid, " . SQL_STAMP . "); END");
    }
    // Un compte rendu ou une photo modifié compte comme une modification de l'intervention.
    foreach (['intervention_items', 'intervention_photos'] as $t) {
        foreach (['INSERT' => 'NEW', 'UPDATE' => 'NEW', 'DELETE' => 'OLD'] as $ev => $row) {
            $n = "sync_{$t}_" . strtolower($ev);
            $pdo->exec("CREATE TRIGGER IF NOT EXISTS $n AFTER $ev ON $t BEGIN
                UPDATE interventions SET updated_at = " . SQL_STAMP . " WHERE id = $row.intervention_id; END");
        }
    }
    $pdo->exec('PRAGMA user_version = 4');
}

/**
 * Version 5 : disponibilités. Rendez-vous du téléphone (Fred et Vitres, perso, Google…)
 * envoyés par l'appli, jours bloqués à la main, et demandes de rendez-vous des clients.
 */
function migrate_v5(PDO $pdo): void
{
    $pdo->exec(<<<SQL
CREATE TABLE IF NOT EXISTS busy (
  id INTEGER PRIMARY KEY AUTOINCREMENT, source TEXT NOT NULL, uid TEXT, title TEXT, calendar TEXT,
  start_at TEXT NOT NULL, end_at TEXT NOT NULL, all_day INTEGER DEFAULT 0, created_at TEXT
);
CREATE INDEX IF NOT EXISTS idx_busy_range ON busy(start_at, end_at);
CREATE TABLE IF NOT EXISTS bookings (
  id INTEGER PRIMARY KEY AUTOINCREMENT, client_id INTEGER NOT NULL REFERENCES clients(id) ON DELETE CASCADE,
  date TEXT NOT NULL, slot TEXT NOT NULL, title TEXT, message TEXT, status TEXT DEFAULT 'pending',
  admin_note TEXT, intervention_id INTEGER REFERENCES interventions(id) ON DELETE SET NULL,
  created_at TEXT, decided_at TEXT
);
CREATE INDEX IF NOT EXISTS idx_book_date ON bookings(date);
SQL);
    $pdo->exec('PRAGMA user_version = 5');
}
