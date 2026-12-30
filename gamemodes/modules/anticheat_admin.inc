// =====================================================================
// Xyron Roleplay — Anti-Cheat, CEF Rate Limit, Bans & Staff Moderation
// =====================================================================

stock bool:CheckCefRateLimit(playerid)
{
    new nowSec = gettime();
    if (pCefRateSec[playerid] != nowSec)
    {
        pCefRateSec[playerid] = nowSec;
        pCefRateCount[playerid] = 0;
    }
    pCefRateCount[playerid]++;
    if (pCefRateCount[playerid] > CEF_RATE_MAX_PER_SEC)
    {
        if (pCefRateCount[playerid] == CEF_RATE_MAX_PER_SEC + 1)
        {
            SendClientMessage(playerid, 0xEF4444FF, "[ANTI-SPAM] Terlalu banyak permintaan UI, tunggu sebentar.");
        }
        return false;
    }
    return true;
}

stock bool:RequireStaff(playerid, minLevel)
{
    if (PlayerData[playerid][pAdminLevel] < minLevel)
    {
        new msg[96];
        format(msg, sizeof(msg), "[STAFF] Perintah ini membutuhkan level staf minimal %d.", minLevel);
        SendClientMessage(playerid, 0xEF4444FF, msg);
        return false;
    }
    return true;
}

stock NotifyStaff(const msg[])
{
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (IsPlayerConnected(i) && PlayerData[i][pAdminLevel] >= STAFF_HELPER)
        {
            SendClientMessage(i, 0xF59E0BFF, msg);
        }
    }
}

public OnBanCheck(playerid)
{
    if (!IsPlayerConnected(playerid)) return 1;
    if (cache_num_rows() <= 0) return 1;

    new reason[120], admin[32], expires;
    cache_get_value_name(0, "reason", reason, sizeof(reason));
    cache_get_value_name(0, "admin_name", admin, sizeof(admin));
    cache_get_value_name_int(0, "expires_at", expires);

    new nowTs = gettime();
    if (expires > 0 && nowTs >= expires) return 1; // masa ban sudah lewat

    new msg[180];
    format(msg, sizeof(msg), "{EF4444}[BANNED]{FFFFFF} Akunmu diblokir oleh %s.\nAlasan: %s", admin, reason);
    ShowPlayerDialog(playerid, 9999, DIALOG_STYLE_MSGBOX, "Akses Ditolak — Ban Aktif", msg, "Keluar", "");
    SetTimerEx("KickPlayerDelayed", 600, false, "i", playerid);
    return 1;
}

forward KickPlayerDelayed(playerid);
public KickPlayerDelayed(playerid)
{
    if (IsPlayerConnected(playerid)) Kick(playerid);
    return 1;
}

public OnServerAntiCheatTick()
{
    new nowTick = GetTickCount();
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (!IsPlayerConnected(i) || !PlayerData[i][pLoggedIn]) continue;
        if (PlayerData[i][pAdminLevel] >= STAFF_MOD || pSpecTarget[i] != INVALID_PLAYER_ID) continue;

        new PLAYER_STATE:st = GetPlayerState(i);
        if (st != PLAYER_STATE_ONFOOT && st != PLAYER_STATE_DRIVER) continue;

        // 1. Money sync check (server authoritative)
        new clientCash = GetPlayerMoney(i);
        if (clientCash > PlayerData[i][pMoney] + 500)
        {
            ResetPlayerMoney(i);
            GivePlayerMoney(i, PlayerData[i][pMoney]);
            pAcWarnCount[i]++;
            new m[112];
            format(m, sizeof(m), "[AC] ID %d anomali uang client (%d vs %d).", i, clientCash, PlayerData[i][pMoney]);
            NotifyStaff(m);
        }

        // 2. Prohibited weapon check (RPG / Minigun / Flamethrower)
        new wep = GetPlayerWeapon(i);
        if (wep == 35 || wep == 36 || wep == 37 || wep == 38)
        {
            ResetPlayerWeapons(i);
            pAcWarnCount[i]++;
            new m[96];
            format(m, sizeof(m), "[AC] ID %d terdeteksi senjata terlarang (wep=%d), dihapus.", i, wep);
            NotifyStaff(m);
        }

        // 3. Speed & teleport check
        new Float:x, Float:y, Float:z;
        GetPlayerPos(i, x, y, z);
        if (pLastAcTick[i] > 0)
        {
            new dt = nowTick - pLastAcTick[i];
            if (dt >= 1500 && dt <= 6000)
            {
                new Float:dist = VectorSize(x - pLastAcX[i], y - pLastAcY[i], z - pLastAcZ[i]);
                new Float:maxDist = (st == PLAYER_STATE_DRIVER) ? 180.0 : 48.0;
                if (dist > maxDist && z < 800.0)
                {
                    pAcWarnCount[i]++;
                    new m[120];
                    format(m, sizeof(m), "[AC] ID %d anomali gerak/teleport (%.1fm / %dms).", i, dist, dt);
                    NotifyStaff(m);
                }
            }
        }
        pLastAcX[i] = x;
        pLastAcY[i] = y;
        pLastAcZ[i] = z;
        pLastAcTick[i] = nowTick;
    }
    return 1;
}

stock bool:HandleAdminModCommands(playerid, const cmd[], const params[])
{
    if (!strcmp(cmd, "/weather", true))
    {
        if (!RequireStaff(playerid, STAFF_ADMIN)) return true;
        new wid = strval(params);
        gCurrentWeatherId = wid;
        SetWeather(wid);
        SendClientMessageToAll(0x38BDF8FF, "[CUACA] Admin mengubah cuaca kota.");
        SyncWorldCefAll();
        return true;
    }
    if (!strcmp(cmd, "/time", true))
    {
        if (!RequireStaff(playerid, STAFF_ADMIN)) return true;
        SetWorldTime(strval(params));
        SyncWorldCefAll();
        return true;
    }
    if (!strcmp(cmd, "/kick", true))
    {
        if (!RequireStaff(playerid, STAFF_MOD)) return true;
        new tid, reason[80];
        if (sscanf_two_int_str(params, tid, reason, sizeof(reason)) == 0)
        {
            SendClientMessage(playerid, 0xEF4444FF, "[STAFF] Gunakan: /kick [id] [alasan]");
            return true;
        }
        if (!IsPlayerConnected(tid)) return SendClientMessage(playerid, 0xEF4444FF, "[STAFF] Pemain tidak online."), true;
        new aname[MAX_PLAYER_NAME], tname[MAX_PLAYER_NAME], msg[160];
        GetPlayerName(playerid, aname, sizeof(aname));
        GetPlayerName(tid, tname, sizeof(tname));
        format(msg, sizeof(msg), "[MOD] %s mengeluarkan %s. Alasan: %s", aname, tname, strlen(reason) ? reason : "Pelanggaran aturan");
        SendClientMessageToAll(0xEF4444FF, msg);
        SetTimerEx("KickPlayerDelayed", 400, false, "i", tid);
        return true;
    }
    if (!strcmp(cmd, "/ban", true))
    {
        if (!RequireStaff(playerid, STAFF_ADMIN)) return true;
        new tid, reason[80];
        if (sscanf_two_int_str(params, tid, reason, sizeof(reason)) == 0)
        {
            SendClientMessage(playerid, 0xEF4444FF, "[STAFF] Gunakan: /ban [id] [alasan]");
            return true;
        }
        if (!IsPlayerConnected(tid)) return SendClientMessage(playerid, 0xEF4444FF, "[STAFF] Pemain tidak online."), true;
        new aname[MAX_PLAYER_NAME], tname[MAX_PLAYER_NAME], tip[45], q[256], msg[160];
        GetPlayerName(playerid, aname, sizeof(aname));
        GetPlayerName(tid, tname, sizeof(tname));
        GetPlayerIp(tid, tip, sizeof(tip));
        if (!strlen(reason)) format(reason, sizeof(reason), "Pelanggaran berat");
        if (gDB != MYSQL_INVALID_HANDLE && mysql_errno(gDB) == 0)
        {
            mysql_format(gDB, q, sizeof(q),
                "INSERT INTO `bans` (`username`,`ip`,`admin_name`,`reason`,`expires_at`) VALUES ('%e','%e','%e','%e',0)",
                tname, tip, aname, reason);
            mysql_tquery(gDB, q);
        }
        format(msg, sizeof(msg), "[BAN] %s memblokir %s permanen. Alasan: %s", aname, tname, reason);
        SendClientMessageToAll(0xEF4444FF, msg);
        SetTimerEx("KickPlayerDelayed", 500, false, "i", tid);
        return true;
    }
    if (!strcmp(cmd, "/unban", true))
    {
        if (!RequireStaff(playerid, STAFF_ADMIN)) return true;
        if (!strlen(params)) return SendClientMessage(playerid, 0xEF4444FF, "[STAFF] Gunakan: /unban [username]"), true;
        new q[160];
        mysql_format(gDB, q, sizeof(q), "DELETE FROM `bans` WHERE `username`='%e'", params);
        mysql_tquery(gDB, q);
        SendClientMessage(playerid, 0x22C55EFF, "[STAFF] Permintaan unban telah diproses di database.");
        return true;
    }
    if (!strcmp(cmd, "/freeze", true))
    {
        if (!RequireStaff(playerid, STAFF_MOD)) return true;
        new tid = strval(params);
        if (!IsPlayerConnected(tid)) return SendClientMessage(playerid, 0xEF4444FF, "[STAFF] ID tidak valid."), true;
        pFrozen[tid] = true;
        TogglePlayerControllable(tid, false);
        SendClientMessage(tid, 0xF59E0BFF, "[STAFF] Kamu dibekukan sementara oleh moderator.");
        SendClientMessage(playerid, 0x22C55EFF, "[STAFF] Pemain berhasil di-freeze.");
        return true;
    }
    if (!strcmp(cmd, "/unfreeze", true) || !strcmp(cmd, "/stuck", true))
    {
        if (strlen(params) > 0 && PlayerData[playerid][pAdminLevel] >= STAFF_MOD)
        {
            new tid = strval(params);
            if (IsPlayerConnected(tid))
            {
                pFrozen[tid] = false;
                TogglePlayerControllable(tid, true);
                SendClientMessage(tid, 0x22C55EFF, "[STAFF] Freeze dilepas oleh moderator.");
                SendClientMessage(playerid, 0x22C55EFF, "[STAFF] Pemain berhasil di-unfreeze.");
                return true;
            }
        }
        return false; // biarkan handler /stuck bawaan berjalan jika tanpa target
    }
    if (!strcmp(cmd, "/spec", true))
    {
        if (!RequireStaff(playerid, STAFF_MOD)) return true;
        new tid = strval(params);
        if (!IsPlayerConnected(tid) || tid == playerid) return SendClientMessage(playerid, 0xEF4444FF, "[STAFF] Gunakan: /spec [id]"), true;
        pSpecTarget[playerid] = tid;
        TogglePlayerSpectating(playerid, true);
        if (IsPlayerInAnyVehicle(tid)) PlayerSpectateVehicle(playerid, GetPlayerVehicleID(tid));
        else PlayerSpectatePlayer(playerid, tid);
        SendClientMessage(playerid, 0x38BDF8FF, "[SPEC] Mode pantau aktif. Gunakan /specoff untuk keluar.");
        return true;
    }
    if (!strcmp(cmd, "/specoff", true))
    {
        if (!RequireStaff(playerid, STAFF_MOD)) return true;
        pSpecTarget[playerid] = INVALID_PLAYER_ID;
        TogglePlayerSpectating(playerid, false);
        SendClientMessage(playerid, 0x22C55EFF, "[SPEC] Mode pantau dimatikan.");
        return true;
    }
    if (!strcmp(cmd, "/report", true))
    {
        if (!strlen(params)) return SendClientMessage(playerid, 0xEF4444FF, "[REPORT] Gunakan: /report [pesan/keluhan]"), true;
        new rname[MAX_PLAYER_NAME], msg[160], q[256];
        GetPlayerName(playerid, rname, sizeof(rname));
        if (gReportCount < MAX_REPORTS)
        {
            format(gReportFrom[gReportCount], MAX_PLAYER_NAME, "%s", rname);
            gReportTarget[gReportCount] = playerid;
            format(gReportText[gReportCount], 96, "%s", params);
            gReportCount++;
        }
        if (gDB != MYSQL_INVALID_HANDLE && mysql_errno(gDB) == 0)
        {
            mysql_format(gDB, q, sizeof(q),
                "INSERT INTO `admin_reports` (`reporter`,`reason`) VALUES ('%e','%e')",
                rname, params);
            mysql_tquery(gDB, q);
        }
        format(msg, sizeof(msg), "[REPORT] %s (ID %d): %s", rname, playerid, params);
        NotifyStaff(msg);
        SendClientMessage(playerid, 0x22C55EFF, "[REPORT] Laporanmu telah dikirim ke tim staf online.");
        return true;
    }
    if (!strcmp(cmd, "/reports", true))
    {
        if (!RequireStaff(playerid, STAFF_HELPER)) return true;
        if (gReportCount == 0) return SendClientMessage(playerid, 0x94A3B8FF, "[REPORT] Belum ada laporan masuk."), true;
        SendClientMessage(playerid, 0x38BDF8FF, "=== Daftar Laporan Terbaru ===");
        new msg[160];
        for (new i = 0; i < gReportCount; i++)
        {
            format(msg, sizeof(msg), "#%d %s: %s", i + 1, gReportFrom[i], gReportText[i]);
            SendClientMessage(playerid, 0xFFFFFFFF, msg);
        }
        return true;
    }
    if (!strcmp(cmd, "/maintenance", true))
    {
        if (!RequireStaff(playerid, STAFF_OWNER)) return true;
        gMaintenanceMode = !gMaintenanceMode;
        SendClientMessageToAll(0xFACC15FF, gMaintenanceMode ? "[SERVER] Mode pemeliharaan AKTIF. Login pemain baru ditutup." : "[SERVER] Mode pemeliharaan NONAKTIF. Server dibuka.");
        return true;
    }
    if (!strcmp(cmd, "/setminapk", true))
    {
        if (!RequireStaff(playerid, STAFF_OWNER)) return true;
        gMinApkVersion = strval(params);
        if (gMinApkVersion < 1) gMinApkVersion = 1;
        new msg[96];
        format(msg, sizeof(msg), "[SERVER] Versi minimum APK diatur ke build %d.", gMinApkVersion);
        SendClientMessage(playerid, 0x22C55EFF, msg);
        return true;
    }
    return false;
}

stock sscanf_two_int_str(const src[], &outInt, outStr[], outSize)
{
    new len = strlen(src);
    if (len == 0) return 0;
    new sp = strfind(src, " ");
    if (sp == -1)
    {
        outInt = strval(src);
        outStr[0] = EOS;
        return 1;
    }
    new numBuf[16];
    strmid(numBuf, src, 0, sp, sizeof(numBuf));
    outInt = strval(numBuf);
    while (sp < len && src[sp] == ' ') sp++;
    strmid(outStr, src, sp, len, outSize);
    return 1;
}
