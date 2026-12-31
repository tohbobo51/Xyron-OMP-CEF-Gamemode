-- =====================================================================
-- Xyron Roleplay — Open.MP + CEF MySQL Schema (Schema v7)
-- Kompatibel dengan MySQL 5.7+ / MariaDB 10.3+ (phpMyAdmin Lemehost)
-- Import file ini langsung ke database MySQL kamu di phpMyAdmin.
-- =====================================================================

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

CREATE TABLE IF NOT EXISTS `schema_migrations` (
    `version` INT UNSIGNED NOT NULL,
    `applied_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `note` VARCHAR(120) NOT NULL,
    PRIMARY KEY (`version`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO `schema_migrations` (`version`, `note`) VALUES
    (1, 'base'),
    (2, 'data_kb'),
    (3, 'factions_atm'),
    (4, 'ucp_auth'),
    (5, 'rp_police_ems_vehicles'),
    (6, 'logs_bans_groups'),
    (7, 'bank_cards');

CREATE TABLE IF NOT EXISTS `accounts` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `username` VARCHAR(24) NOT NULL,
    `password` VARCHAR(64) NOT NULL,
    `salt` VARCHAR(16) NOT NULL,
    `money` INT NOT NULL DEFAULT 4500,
    `bank` INT NOT NULL DEFAULT 15000,
    `skin` INT NOT NULL DEFAULT 29,
    `score` INT NOT NULL DEFAULT 1,
    `pos_x` FLOAT NOT NULL DEFAULT 1642.5931,
    `pos_y` FLOAT NOT NULL DEFAULT -2241.2385,
    `pos_z` FLOAT NOT NULL DEFAULT 13.5468,
    `pos_a` FLOAT NOT NULL DEFAULT 0.0,
    `phone_number` VARCHAR(16) NOT NULL,
    `radio_freq` INT NOT NULL DEFAULT 100,
    `hunger` TINYINT UNSIGNED NOT NULL DEFAULT 90,
    `thirst` TINYINT UNSIGNED NOT NULL DEFAULT 90,
    `sleep` TINYINT UNSIGNED NOT NULL DEFAULT 95,
    `stress` TINYINT UNSIGNED NOT NULL DEFAULT 10,
    `has_kta` TINYINT(1) NOT NULL DEFAULT 1,
    `has_bpjs` TINYINT(1) NOT NULL DEFAULT 1,
    `has_sks` TINYINT(1) NOT NULL DEFAULT 1,
    `veh_model` INT NOT NULL DEFAULT 560,
    `data_kb` BIGINT NOT NULL DEFAULT 512000,
    `faction` TINYINT UNSIGNED NOT NULL DEFAULT 0,
    `faction_rank` TINYINT UNSIGNED NOT NULL DEFAULT 0,
    `admin_level` TINYINT UNSIGNED NOT NULL DEFAULT 0,
    `ucp_name` VARCHAR(24) NOT NULL DEFAULT '',
    `ic_name` VARCHAR(32) NOT NULL DEFAULT '',
    `dob` VARCHAR(16) NOT NULL DEFAULT '01/01/2000',
    `birthplace` VARCHAR(32) NOT NULL DEFAULT 'Indonesia',
    `gender` TINYINT UNSIGNED NOT NULL DEFAULT 0,
    `has_sim` TINYINT(1) NOT NULL DEFAULT 0,
    `sim_expire_ts` INT UNSIGNED NOT NULL DEFAULT 0,
    `jail_sec` INT UNSIGNED NOT NULL DEFAULT 0,
    `has_bank_card` TINYINT(1) NOT NULL DEFAULT 0,
    `bank_pin` VARCHAR(16) NOT NULL DEFAULT '',
    `bank_card_tier` TINYINT UNSIGNED NOT NULL DEFAULT 0,
    `bank_card_num` VARCHAR(24) NOT NULL DEFAULT '',
    `bank_daily_used` INT UNSIGNED NOT NULL DEFAULT 0,
    `bank_daily_day` INT UNSIGNED NOT NULL DEFAULT 0,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `last_login` TIMESTAMP NULL DEFAULT NULL,
    PRIMARY KEY (`id`),
    UNIQUE KEY `uq_accounts_username` (`username`),
    KEY `idx_accounts_phone` (`phone_number`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `player_inventory` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `account_id` INT UNSIGNED NOT NULL,
    `slot` TINYINT UNSIGNED NOT NULL,
    `item_type` TINYINT UNSIGNED NOT NULL,
    `qty` INT UNSIGNED NOT NULL DEFAULT 1,
    PRIMARY KEY (`id`),
    UNIQUE KEY `uq_inv_account_slot` (`account_id`, `slot`),
    CONSTRAINT `fk_inv_account` FOREIGN KEY (`account_id`) REFERENCES `accounts` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `player_contacts` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `account_id` INT UNSIGNED NOT NULL,
    `name` VARCHAR(24) NOT NULL,
    `phone_number` VARCHAR(16) NOT NULL,
    PRIMARY KEY (`id`),
    KEY `idx_contacts_account` (`account_id`),
    CONSTRAINT `fk_contacts_account` FOREIGN KEY (`account_id`) REFERENCES `accounts` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `player_invoices` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `account_id` INT UNSIGNED NOT NULL,
    `reason` VARCHAR(32) NOT NULL,
    `amount` INT UNSIGNED NOT NULL DEFAULT 0,
    `paid` TINYINT(1) NOT NULL DEFAULT 0,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `idx_invoices_account` (`account_id`),
    CONSTRAINT `fk_invoices_account` FOREIGN KEY (`account_id`) REFERENCES `accounts` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `phone_messages` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `sender_name` VARCHAR(24) NOT NULL,
    `sender_number` VARCHAR(16) NOT NULL,
    `target_number` VARCHAR(16) NOT NULL DEFAULT '',
    `channel` ENUM('sms','wa','iklan','twt') NOT NULL DEFAULT 'sms',
    `message` VARCHAR(160) NOT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `idx_messages_channel` (`channel`),
    KEY `idx_messages_target` (`target_number`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `dynamic_atms` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `x` FLOAT NOT NULL,
    `y` FLOAT NOT NULL,
    `z` FLOAT NOT NULL,
    `rz` FLOAT NOT NULL DEFAULT 0.0,
    PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `transaction_logs` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `account_id` INT UNSIGNED NOT NULL,
    `player_name` VARCHAR(32) NOT NULL,
    `tx_type` VARCHAR(24) NOT NULL,
    `currency` VARCHAR(16) NOT NULL,
    `delta` INT NOT NULL,
    `after_val` INT NOT NULL,
    `reason` VARCHAR(96) NOT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `idx_tx_acc` (`account_id`),
    KEY `idx_tx_time` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `bans` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `username` VARCHAR(32) NOT NULL,
    `ip` VARCHAR(45) NOT NULL DEFAULT '',
    `admin_name` VARCHAR(32) NOT NULL,
    `reason` VARCHAR(120) NOT NULL,
    `expires_at` INT UNSIGNED NOT NULL DEFAULT 0,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `idx_ban_user` (`username`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `player_vehicles` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `account_id` INT UNSIGNED NOT NULL,
    `model` INT NOT NULL,
    `color1` INT NOT NULL DEFAULT 0,
    `color2` INT NOT NULL DEFAULT 1,
    `fuel` TINYINT UNSIGNED NOT NULL DEFAULT 100,
    `health` FLOAT NOT NULL DEFAULT 1000.0,
    `mileage` FLOAT NOT NULL DEFAULT 0.0,
    `plate` VARCHAR(16) NOT NULL DEFAULT 'XYRON',
    `locked` TINYINT(1) NOT NULL DEFAULT 0,
    `veh_stored` TINYINT(1) NOT NULL DEFAULT 0,
    `garkot_id` INT NOT NULL DEFAULT 0,
    `insured` TINYINT(1) NOT NULL DEFAULT 1,
    `in_insurance` TINYINT(1) NOT NULL DEFAULT 0,
    `insurance_claims` TINYINT UNSIGNED NOT NULL DEFAULT 3,
    `insurance_expire` INT UNSIGNED NOT NULL DEFAULT 0,
    `insurance_ready_ts` INT UNSIGNED NOT NULL DEFAULT 0,
    `impounded` TINYINT(1) NOT NULL DEFAULT 0,
    `pos_x` FLOAT NOT NULL DEFAULT 1492.5,
    `pos_y` FLOAT NOT NULL DEFAULT -1732.0,
    `pos_z` FLOAT NOT NULL DEFAULT 13.4,
    `pos_a` FLOAT NOT NULL DEFAULT 90.0,
    `last_used` INT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (`id`),
    KEY `idx_pv_acc` (`account_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `dynamic_garkot` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `name` VARCHAR(48) NOT NULL,
    `x` FLOAT NOT NULL,
    `y` FLOAT NOT NULL,
    `z` FLOAT NOT NULL,
    `spawn_x` FLOAT NOT NULL,
    `spawn_y` FLOAT NOT NULL,
    `spawn_z` FLOAT NOT NULL,
    `spawn_a` FLOAT NOT NULL DEFAULT 0.0,
    `vw` INT NOT NULL DEFAULT 0,
    `interior` INT NOT NULL DEFAULT 0,
    `capacity` INT NOT NULL DEFAULT 50,
    PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT INTO `dynamic_garkot` (`id`,`name`,`x`,`y`,`z`,`spawn_x`,`spawn_y`,`spawn_z`,`spawn_a`,`vw`,`interior`,`capacity`) VALUES
    (1,'Garkot Pershing Square',1528.8,-1678.0,13.4,1536.0,-1678.0,13.4,270.0,0,0,50),
    (2,'Garkot Bandara LSIA',1696.0,-2251.5,13.5,1703.0,-2245.0,13.5,0.0,0,0,50),
    (3,'Garkot Santa Maria Beach',367.5,-2038.5,7.8,374.0,-2035.0,7.8,90.0,0,0,50)
ON DUPLICATE KEY UPDATE `name`=VALUES(`name`);

CREATE TABLE IF NOT EXISTS `criminal_records` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `account_id` INT UNSIGNED NOT NULL,
    `officer_name` VARCHAR(32) NOT NULL,
    `charge` VARCHAR(96) NOT NULL,
    `fine_amount` INT NOT NULL DEFAULT 0,
    `jail_sec` INT NOT NULL DEFAULT 0,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `idx_cr_acc` (`account_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `group_messages` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `group_id` INT NOT NULL,
    `sender_name` VARCHAR(32) NOT NULL,
    `message` VARCHAR(160) NOT NULL,
    `is_voice` TINYINT(1) NOT NULL DEFAULT 0,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `idx_grp_id` (`group_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `admin_reports` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `reporter` VARCHAR(32) NOT NULL,
    `target_name` VARCHAR(32) NOT NULL DEFAULT '',
    `reason` VARCHAR(128) NOT NULL,
    `status` VARCHAR(16) NOT NULL DEFAULT 'open',
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

SET FOREIGN_KEY_CHECKS = 1;
