// =====================================================================
// Xyron Roleplay — Schema Migrations, Transaction Logs & Auto Backup
// =====================================================================

public InitDatabaseMigrations(MySQL:handle)
{
    if (handle == MYSQL_INVALID_HANDLE || mysql_errno(handle) != 0) return;

    // Versi skema
    mysql_tquery(handle,
        "CREATE TABLE IF NOT EXISTS `schema_migrations` (`version` INT UNSIGNED NOT NULL, `applied_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, `note` VARCHAR(120) NOT NULL, PRIMARY KEY (`version`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;");

    // Log transaksi terpusat (anti-duplikasi uang/bank/item/kuota)
    mysql_tquery(handle,
        "CREATE TABLE IF NOT EXISTS `transaction_logs` (`id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT, `account_id` INT UNSIGNED NOT NULL, `player_name` VARCHAR(32) NOT NULL, `tx_type` VARCHAR(24) NOT NULL, `currency` VARCHAR(16) NOT NULL, `delta` INT NOT NULL, `after_val` INT NOT NULL, `reason` VARCHAR(96) NOT NULL, `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, PRIMARY KEY (`id`), KEY `idx_tx_acc` (`account_id`), KEY `idx_tx_time` (`created_at`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;");

    // Tabel ban permanen / temporer
    mysql_tquery(handle,
        "CREATE TABLE IF NOT EXISTS `bans` (`id` INT UNSIGNED NOT NULL AUTO_INCREMENT, `username` VARCHAR(32) NOT NULL, `ip` VARCHAR(45) NOT NULL DEFAULT '', `admin_name` VARCHAR(32) NOT NULL, `reason` VARCHAR(120) NOT NULL, `expires_at` INT UNSIGNED NOT NULL DEFAULT 0, `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, PRIMARY KEY (`id`), KEY `idx_ban_user` (`username`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;");

    // Kendaraan milik pemain
    mysql_tquery(handle,
        "CREATE TABLE IF NOT EXISTS `player_vehicles` (`id` INT UNSIGNED NOT NULL AUTO_INCREMENT, `account_id` INT UNSIGNED NOT NULL, `model` INT NOT NULL, `color1` INT NOT NULL DEFAULT 0, `color2` INT NOT NULL DEFAULT 1, `fuel` TINYINT UNSIGNED NOT NULL DEFAULT 100, `insured` TINYINT(1) NOT NULL DEFAULT 1, `pos_x` FLOAT NOT NULL DEFAULT 1492.5, `pos_y` FLOAT NOT NULL DEFAULT -1732.0, `pos_z` FLOAT NOT NULL DEFAULT 13.4, `pos_a` FLOAT NOT NULL DEFAULT 90.0, PRIMARY KEY (`id`), KEY `idx_pv_acc` (`account_id`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;");

    // Catatan kriminal / pengadilan / tilang
    mysql_tquery(handle,
        "CREATE TABLE IF NOT EXISTS `criminal_records` (`id` INT UNSIGNED NOT NULL AUTO_INCREMENT, `account_id` INT UNSIGNED NOT NULL, `officer_name` VARCHAR(32) NOT NULL, `charge` VARCHAR(96) NOT NULL, `fine_amount` INT NOT NULL DEFAULT 0, `jail_sec` INT NOT NULL DEFAULT 0, `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, PRIMARY KEY (`id`), KEY `idx_cr_acc` (`account_id`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;");

    // Pesan grup WA faksi / keluarga
    mysql_tquery(handle,
        "CREATE TABLE IF NOT EXISTS `group_messages` (`id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT, `group_id` INT NOT NULL, `sender_name` VARCHAR(32) NOT NULL, `message` VARCHAR(160) NOT NULL, `is_voice` TINYINT(1) NOT NULL DEFAULT 0, `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, PRIMARY KEY (`id`), KEY `idx_grp_id` (`group_id`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;");

    // Laporan pemain ke admin
    mysql_tquery(handle,
        "CREATE TABLE IF NOT EXISTS `admin_reports` (`id` INT UNSIGNED NOT NULL AUTO_INCREMENT, `reporter` VARCHAR(32) NOT NULL, `target_name` VARCHAR(32) NOT NULL DEFAULT '', `reason` VARCHAR(128) NOT NULL, `status` VARCHAR(16) NOT NULL DEFAULT 'open', `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, PRIMARY KEY (`id`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;");

    // Migrasi kolom baru akun (aman dijalankan berulang)
    mysql_tquery(handle, "ALTER TABLE `accounts` ADD COLUMN `ucp_name` VARCHAR(24) NOT NULL DEFAULT '';");
    mysql_tquery(handle, "ALTER TABLE `accounts` ADD COLUMN `ic_name` VARCHAR(32) NOT NULL DEFAULT '';");
    mysql_tquery(handle, "ALTER TABLE `accounts` ADD COLUMN `dob` VARCHAR(16) NOT NULL DEFAULT '01/01/2000';");
    mysql_tquery(handle, "ALTER TABLE `accounts` ADD COLUMN `birthplace` VARCHAR(32) NOT NULL DEFAULT 'Indonesia';");
    mysql_tquery(handle, "ALTER TABLE `accounts` ADD COLUMN `gender` TINYINT UNSIGNED NOT NULL DEFAULT 0;");
    mysql_tquery(handle, "ALTER TABLE `accounts` ADD COLUMN `has_sim` TINYINT(1) NOT NULL DEFAULT 0;");
    mysql_tquery(handle, "ALTER TABLE `accounts` ADD COLUMN `sim_expire_ts` INT UNSIGNED NOT NULL DEFAULT 0;");
    mysql_tquery(handle, "ALTER TABLE `accounts` ADD COLUMN `jail_sec` INT UNSIGNED NOT NULL DEFAULT 0;");
    mysql_tquery(handle, "ALTER TABLE `accounts` ADD COLUMN `has_bank_card` TINYINT(1) NOT NULL DEFAULT 0;");
    mysql_tquery(handle, "ALTER TABLE `accounts` ADD COLUMN `bank_pin` VARCHAR(16) NOT NULL DEFAULT '';");
    mysql_tquery(handle, "ALTER TABLE `accounts` ADD COLUMN `bank_card_tier` TINYINT UNSIGNED NOT NULL DEFAULT 0;");
    mysql_tquery(handle, "ALTER TABLE `accounts` ADD COLUMN `bank_card_num` VARCHAR(24) NOT NULL DEFAULT '';");
    mysql_tquery(handle, "ALTER TABLE `accounts` ADD COLUMN `bank_daily_used` INT UNSIGNED NOT NULL DEFAULT 0;");
    mysql_tquery(handle, "ALTER TABLE `accounts` ADD COLUMN `bank_daily_day` INT UNSIGNED NOT NULL DEFAULT 0;");

    // Dynamic Garkot (Garasi Kota)
    mysql_tquery(handle,
        "CREATE TABLE IF NOT EXISTS `dynamic_garkot` (`id` INT UNSIGNED NOT NULL AUTO_INCREMENT, `name` VARCHAR(48) NOT NULL, `x` FLOAT NOT NULL, `y` FLOAT NOT NULL, `z` FLOAT NOT NULL, `spawn_x` FLOAT NOT NULL, `spawn_y` FLOAT NOT NULL, `spawn_z` FLOAT NOT NULL, `spawn_a` FLOAT NOT NULL DEFAULT 0.0, `vw` INT NOT NULL DEFAULT 0, `interior` INT NOT NULL DEFAULT 0, `capacity` INT NOT NULL DEFAULT 50, PRIMARY KEY (`id`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;");

    // Migrasi kolom baru player_vehicles untuk Sistem Garkot & Asuransi
    mysql_tquery(handle, "ALTER TABLE `player_vehicles` ADD COLUMN `plate` VARCHAR(16) NOT NULL DEFAULT 'XYRON';");
    mysql_tquery(handle, "ALTER TABLE `player_vehicles` ADD COLUMN `health` FLOAT NOT NULL DEFAULT 1000.0;");
    mysql_tquery(handle, "ALTER TABLE `player_vehicles` ADD COLUMN `mileage` FLOAT NOT NULL DEFAULT 0.0;");
    mysql_tquery(handle, "ALTER TABLE `player_vehicles` ADD COLUMN `locked` TINYINT(1) NOT NULL DEFAULT 0;");
    mysql_tquery(handle, "ALTER TABLE `player_vehicles` ADD COLUMN `veh_stored` TINYINT(1) NOT NULL DEFAULT 0;");
    mysql_tquery(handle, "ALTER TABLE `player_vehicles` ADD COLUMN `garkot_id` INT NOT NULL DEFAULT 0;");
    mysql_tquery(handle, "ALTER TABLE `player_vehicles` ADD COLUMN `in_insurance` TINYINT(1) NOT NULL DEFAULT 0;");
    mysql_tquery(handle, "ALTER TABLE `player_vehicles` ADD COLUMN `insurance_claims` TINYINT UNSIGNED NOT NULL DEFAULT 3;");
    mysql_tquery(handle, "ALTER TABLE `player_vehicles` ADD COLUMN `insurance_expire` INT UNSIGNED NOT NULL DEFAULT 0;");
    mysql_tquery(handle, "ALTER TABLE `player_vehicles` ADD COLUMN `insurance_ready_ts` INT UNSIGNED NOT NULL DEFAULT 0;");
    mysql_tquery(handle, "ALTER TABLE `player_vehicles` ADD COLUMN `impounded` TINYINT(1) NOT NULL DEFAULT 0;");
    mysql_tquery(handle, "ALTER TABLE `player_vehicles` ADD COLUMN `last_used` INT UNSIGNED NOT NULL DEFAULT 0;");

    mysql_tquery(handle,
        "INSERT IGNORE INTO `schema_migrations` (`version`, `note`) VALUES (1,'base'),(2,'data_kb'),(3,'factions_atm'),(4,'ucp_auth'),(5,'rp_police_ems_vehicles'),(6,'logs_bans_groups'),(7,'bank_cards'),(8,'garkot_insurance');");

    printf("[MIGRATION] Skema database diverifikasi ke versi v%d.", SCHEMA_VERSION_TARGET);
}

stock LogTransaction(playerid, const txType[], const currency[], delta, afterVal, const reason[])
{
    if (playerid < 0 || playerid >= MAX_PLAYERS) return;
    if (gDB == MYSQL_INVALID_HANDLE || mysql_errno(gDB) != 0) return;

    new name[MAX_PLAYER_NAME], q[320];
    GetPlayerName(playerid, name, sizeof(name));
    mysql_format(gDB, q, sizeof(q),
        "INSERT INTO `transaction_logs` (`account_id`,`player_name`,`tx_type`,`currency`,`delta`,`after_val`,`reason`) VALUES (%d,'%e','%e','%e',%d,%d,'%e')",
        PlayerData[playerid][pDbId], name, txType, currency, delta, afterVal, reason);
    mysql_tquery(gDB, q);
}

public SaveExtendedAccountFields(playerid)
{
    if (!PlayerData[playerid][pLoggedIn] || PlayerData[playerid][pDbId] <= 0) return;
    if (gDB == MYSQL_INVALID_HANDLE || mysql_errno(gDB) != 0) return;
    new q[640];
    mysql_format(gDB, q, sizeof(q),
        "UPDATE `accounts` SET `ucp_name`='%e',`ic_name`='%e',`dob`='%e',`birthplace`='%e',`gender`=%d,`has_sim`=%d,`sim_expire_ts`=%d,`jail_sec`=%d,`has_bank_card`=%d,`bank_pin`='%e',`bank_card_tier`=%d,`bank_card_num`='%e',`bank_daily_used`=%d,`bank_daily_day`=%d WHERE `id`=%d",
        pUcpName[playerid], pIcName[playerid], pDob[playerid], pBirthplace[playerid],
        pGender[playerid], pHasSim[playerid] ? 1 : 0, pSimExpireTs[playerid],
        pJailSec[playerid], pHasBankCard[playerid] ? 1 : 0, pBankPin[playerid],
        pBankCardTier[playerid], pBankCardNum[playerid], pBankDailyUsed[playerid],
        pBankDailyDay[playerid], PlayerData[playerid][pDbId]);
    mysql_tquery(gDB, q);
}

public OnAutoBackupTick()
{
    // Backup snapshot ringan akun online ke scriptfiles/backup_latest.csv
    new File:fh = fopen("backup_latest.csv", io_write);
    if (!fh) return 1;
    fwrite(fh, "account_id,ucp,ic_name,money,bank,data_kb,faction,jail_sec\n");
    new line[192];
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (IsPlayerConnected(i) && PlayerData[i][pLoggedIn])
        {
            format(line, sizeof(line), "%d,%s,%s,%d,%d,%d,%d,%d\n",
                PlayerData[i][pDbId], pUcpName[i], pIcName[i],
                PlayerData[i][pMoney], PlayerData[i][pBank],
                PlayerData[i][pDataKB], PlayerData[i][pFaction], pJailSec[i]);
            fwrite(fh, line);
        }
    }
    fclose(fh);
    printf("[BACKUP] Snapshot berkala disimpan ke scriptfiles/backup_latest.csv.");
    return 1;
}
