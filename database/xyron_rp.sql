-- =====================================================================
-- Xyron Roleplay — Open.MP + CEF MySQL Schema
-- Kompatibel dengan MySQL 5.7+ / MariaDB 10.3+ (phpMyAdmin Lemehost)
-- Import file ini langsung ke database MySQL kamu di phpMyAdmin.
-- =====================================================================

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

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

SET FOREIGN_KEY_CHECKS = 1;


CREATE TABLE IF NOT EXISTS `dynamic_atms` (
  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `x` FLOAT NOT NULL,
  `y` FLOAT NOT NULL,
  `z` FLOAT NOT NULL,
  `rz` FLOAT NOT NULL DEFAULT 0.0,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
