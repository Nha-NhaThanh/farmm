-- Farm app schema (MySQL 8+). Run in MySQL Workbench AFTER your flutter_auth.users table exists.
-- Uses your existing database `flutter_auth`; it does NOT drop anything.
USE flutter_auth;

-- ONE-TIME: extend your existing users table for roles (run once; errors if re-run).
ALTER TABLE users ADD COLUMN role ENUM('user','admin') NOT NULL DEFAULT 'user';
ALTER TABLE users ADD COLUMN is_active TINYINT(1) NOT NULL DEFAULT 1;
-- After you register your own account in the app, make it the first admin:
-- UPDATE users SET role = 'admin' WHERE username = 'your_username';

CREATE TABLE IF NOT EXISTS user_profiles (
  user_id        INT NOT NULL PRIMARY KEY,
  full_name      VARCHAR(100) NULL,
  date_of_birth  DATE NULL,                 -- age is computed, never stored
  gender         ENUM('male','female','other') NULL,
  phone          VARCHAR(30) NULL,
  address_line   VARCHAR(255) NULL,
  district       VARCHAR(100) NULL,
  province       VARCHAR(100) NULL,
  country        VARCHAR(100) NULL,
  updated_at     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_profile_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS lands (
  id            BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id       INT NOT NULL,
  name          VARCHAR(150) NOT NULL,
  crop_type     VARCHAR(100) NULL,
  area          DECIMAL(12,2) NULL,
  area_unit     ENUM('m2','ha','acre') NOT NULL DEFAULT 'ha',
  soil_type     VARCHAR(100) NULL,
  location_note VARCHAR(255) NULL,
  latitude      DECIMAL(10,7) NULL,
  longitude     DECIMAL(10,7) NULL,
  status        ENUM('active','fallow','archived') NOT NULL DEFAULT 'active',
  notes         TEXT NULL,
  created_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_lands_user (user_id),
  CONSTRAINT fk_land_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- Log types and their form fields are DATA, not code.
-- A new log type (e.g. irrigation) = new rows here. No schema change, no app release.
CREATE TABLE IF NOT EXISTS log_types (
  id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  code        VARCHAR(50) NOT NULL UNIQUE,
  name        VARCHAR(100) NOT NULL,
  icon        VARCHAR(50) NULL,
  sort_order  INT NOT NULL DEFAULT 0,
  is_active   TINYINT(1) NOT NULL DEFAULT 1
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS log_fields (
  id           INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  log_type_id  INT UNSIGNED NOT NULL,
  field_key    VARCHAR(50) NOT NULL,
  label        VARCHAR(100) NOT NULL,
  field_type   ENUM('text','textarea','number','date','select','boolean') NOT NULL,
  options      JSON NULL,            -- for select: ["manual","chemical"]
  unit         VARCHAR(20) NULL,
  is_required  TINYINT(1) NOT NULL DEFAULT 0,
  sort_order   INT NOT NULL DEFAULT 0,
  stt_hint     VARCHAR(255) NULL,    -- future: helps the voice parser map speech to this field
  UNIQUE KEY uq_type_key (log_type_id, field_key),
  CONSTRAINT fk_field_type FOREIGN KEY (log_type_id) REFERENCES log_types(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS activity_logs (
  id            BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  land_id       BIGINT UNSIGNED NOT NULL,
  log_type_id   INT UNSIGNED NOT NULL,
  log_date      DATE NOT NULL,
  data          JSON NOT NULL,                              -- {field_key: value}
  input_source  ENUM('manual','voice') NOT NULL DEFAULT 'manual',
  transcript    TEXT NULL,                                  -- future: raw STT text
  created_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_logs_land_date (land_id, log_date),
  INDEX idx_logs_type (log_type_id),
  CONSTRAINT fk_log_land FOREIGN KEY (land_id) REFERENCES lands(id) ON DELETE CASCADE,
  CONSTRAINT fk_log_type FOREIGN KEY (log_type_id) REFERENCES log_types(id)
) ENGINE=InnoDB;

-- ---------- Seed: initial log types ----------
INSERT IGNORE INTO log_types (code, name, icon, sort_order) VALUES
 ('planting','Soil preparation & planting','grass',1),
 ('weeding','Weeding','content_cut',2),
 ('harvest','Harvesting','agriculture',3);

SET @planting := (SELECT id FROM log_types WHERE code='planting');
SET @weeding  := (SELECT id FROM log_types WHERE code='weeding');
SET @harvest  := (SELECT id FROM log_types WHERE code='harvest');

INSERT IGNORE INTO log_fields (log_type_id, field_key, label, field_type, options, unit, is_required, sort_order, stt_hint) VALUES
 (@planting,'soil_prep_method','Soil preparation','select','["plowing","tilling","no-till","raised beds"]',NULL,1,1,'how the soil was prepared'),
 (@planting,'crop_variety','Crop / seed variety','text',NULL,NULL,1,2,'seed or variety name'),
 (@planting,'seed_quantity','Seed quantity','number',NULL,'kg',0,3,'amount of seed used'),
 (@planting,'planting_method','Planting method','select','["direct sowing","transplanting","broadcasting"]',NULL,0,4,NULL),
 (@planting,'spacing_cm','Plant spacing','number',NULL,'cm',0,5,NULL),
 (@planting,'fertilizer','Basal fertilizer','text',NULL,NULL,0,6,NULL),
 (@planting,'notes','Notes','textarea',NULL,NULL,0,7,NULL),

 (@weeding,'method','Weeding method','select','["manual","mechanical","chemical"]',NULL,1,1,NULL),
 (@weeding,'area_covered','Area covered','number',NULL,'ha',0,2,NULL),
 (@weeding,'labor_count','Number of workers','number',NULL,NULL,0,3,NULL),
 (@weeding,'herbicide','Herbicide used','text',NULL,NULL,0,4,NULL),
 (@weeding,'notes','Notes','textarea',NULL,NULL,0,5,NULL),

 (@harvest,'yield_quantity','Yield','number',NULL,NULL,1,1,'total amount harvested'),
 (@harvest,'yield_unit','Yield unit','select','["kg","ton","bag"]',NULL,1,2,NULL),
 (@harvest,'quality','Quality','select','["poor","average","good","excellent"]',NULL,0,3,NULL),
 (@harvest,'labor_count','Number of workers','number',NULL,NULL,0,4,NULL),
 (@harvest,'notes','Notes','textarea',NULL,NULL,0,5,NULL);