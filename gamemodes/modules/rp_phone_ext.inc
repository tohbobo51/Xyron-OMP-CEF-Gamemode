
stock bool:ModuleJsonGetStr(const jsonStr[], const key[], out[], outSize)
{
    new Node:n;
    out[0] = EOS;
    if (JSON_Parse(jsonStr, n) != 0) return false;
    new rc = JSON_GetString(n, key, out, outSize);
    JSON_Cleanup(n);
    return (rc == 0);
}

stock ModuleJsonGetInt(const jsonStr[], const key[], defVal = 0)
{
    new Node:n, val = defVal;
    if (JSON_Parse(jsonStr, n) != 0) return defVal;
    if (JSON_GetInt(n, key, val) != 0) val = defVal;
    JSON_Cleanup(n);
    return val;
}

// =====================================================================
// Xyron Roleplay — CEF UCP/Auth, Push Notify, Bank SMS, Group Chat & News
// =====================================================================

stock SendPushNotify(playerid, const title[], const body[], const app[] = "system")
{
    if (!IsPlayerConnected(playerid)) return;
    new escT[64], escB[160], json[320];
    EscapeJsonSafe(title, escT, sizeof(escT));
    EscapeJsonSafe(body, escB, sizeof(escB));
    format(json, sizeof(json),
        "{\"title\":\"%s\",\"body\":\"%s\",\"app\":\"%s\",\"wibTs\":%d}",
        escT, escB, app, GetWibTimestamp());
    SendApkCefPacket(playerid, EV_PUSH_NOTIFY, json);
}

public SendBankAutoSms(playerid, const text[])
{
    if (!IsPlayerConnected(playerid)) return;
    SendPushNotify(playerid, "Bank Xyron", text, "bank");
    AddBankHistory(playerid, text, 0);
    SyncPlayerBankCef(playerid);
}

stock PostServerNewsToX(const text[])
{
    if (gTwitCount < MAX_TWT_POSTS)
    {
        for (new i = gTwitCount; i > 0; i--)
        {
            gTwitId[i] = gTwitId[i - 1];
            format(gTwitAuthor[i], MAX_PLAYER_NAME, "%s", gTwitAuthor[i - 1]);
            format(gTwitText[i], 120, "%s", gTwitText[i - 1]);
            gTwitLikes[i] = gTwitLikes[i - 1];
        }
        gTwitCount++;
    }
    gTwitId[0] = gTwitNextId++;
    format(gTwitAuthor[0], MAX_PLAYER_NAME, "XyronNews");
    format(gTwitText[0], 120, "%s", text);
    gTwitLikes[0] = 1;
}

public SendAuthCefOpen(playerid, bool:exists, const ucpName[], const errMsg[])
{
    new escU[64], escE[160], json[360];
    EscapeJsonSafe(ucpName, escU, sizeof(escU));
    EscapeJsonSafe(errMsg, escE, sizeof(escE));
    format(json, sizeof(json),
        "{\"mode\":\"%s\",\"ucp\":\"%s\",\"maintenance\":%s,\"minApk\":%d,\"error\":\"%s\"}",
        exists ? "login" : "register",
        escU,
        gMaintenanceMode ? "true" : "false",
        gMinApkVersion,
        escE);
    pAuthCefSent[playerid] = true;
    SendApkCefPacket(playerid, EV_AUTH_OPEN, json);
}

stock SendAuthCefResult(playerid, bool:ok, const msg[])
{
    new esc[160], json[220];
    EscapeJsonSafe(msg, esc, sizeof(esc));
    format(json, sizeof(json), "{\"ok\":%s,\"msg\":\"%s\"}", ok ? "true" : "false", esc);
    SendApkCefPacket(playerid, EV_AUTH_RESULT, json);
}

stock HandleGroupChatPacket(playerid, const jsonStr[])
{
    new action[16], msgText[120], isVoice, sec;
    if (!ModuleJsonGetStr(jsonStr, "action", action, sizeof(action))) format(action, sizeof(action), "send");

    new grpId = (PlayerData[playerid][pFaction] > 0) ? PlayerData[playerid][pFaction] : 99; // 99 = Grup Warga/Keluarga

    if (!strcmp(action, "list", true))
    {
        new out[1200], row[200], escS[48], escM[140], added = 0;
        format(out, sizeof(out), "{\"groupId\":%d,\"messages\":[", grpId);
        for (new i = 0; i < gGrpMsgCount && added < 10; i++)
        {
            if (gGrpMsgGroup[i] != grpId) continue;
            if (added > 0) strcat(out, ",");
            EscapeJsonSafe(gGrpMsgSender[i], escS, sizeof(escS));
            EscapeJsonSafe(gGrpMsgText[i], escM, sizeof(escM));
            format(row, sizeof(row), "{\"sender\":\"%s\",\"text\":\"%s\",\"voice\":%s}",
                escS, escM, gGrpMsgVoice[i] ? "true" : "false");
            strcat(out, row);
            added++;
        }
        strcat(out, "]}");
        SendApkCefPacket(playerid, EV_GROUP_CHAT, out);
        return;
    }

    isVoice = ModuleJsonGetInt(jsonStr, "voice", 0);
    sec = ModuleJsonGetInt(jsonStr, "sec", 5);
    if (sec < 1) sec = 1;
    if (sec > 60) sec = 60;
    ModuleJsonGetStr(jsonStr, "text", msgText, sizeof(msgText));
    if (!isVoice && !strlen(msgText)) return;

    new cost = isVoice ? (sec * gDataCost[COST_VOICENOTE_SEC]) : gDataCost[COST_CHAT_TEXT];
    if (!UseData(playerid, cost, "whatsapp")) return;

    new sname[MAX_PLAYER_NAME];
    GetPlayerName(playerid, sname, sizeof(sname));
    if (isVoice) format(msgText, sizeof(msgText), "[Pesan Suara %d dtk]", sec);

    new maxIdx = (gGrpMsgCount < MAX_GROUP_MSGS) ? gGrpMsgCount : (MAX_GROUP_MSGS - 1);
    for (new i = maxIdx; i > 0; i--)
    {
        gGrpMsgGroup[i] = gGrpMsgGroup[i - 1];
        format(gGrpMsgSender[i], MAX_PLAYER_NAME, "%s", gGrpMsgSender[i - 1]);
        format(gGrpMsgText[i], 128, "%s", gGrpMsgText[i - 1]);
        gGrpMsgVoice[i] = gGrpMsgVoice[i - 1];
    }
    gGrpMsgGroup[0] = grpId;
    format(gGrpMsgSender[0], MAX_PLAYER_NAME, "%s", sname);
    format(gGrpMsgText[0], 128, "%s", msgText);
    gGrpMsgVoice[0] = (isVoice != 0);
    if (gGrpMsgCount < MAX_GROUP_MSGS) gGrpMsgCount++;

    if (gDB != MYSQL_INVALID_HANDLE && mysql_errno(gDB) == 0)
    {
        new q[320];
        mysql_format(gDB, q, sizeof(q),
            "INSERT INTO `group_messages` (`group_id`,`sender_name`,`message`,`is_voice`) VALUES (%d,'%e','%e',%d)",
            grpId, sname, msgText, isVoice ? 1 : 0);
        mysql_tquery(gDB, q);
    }

    // Broadcast ke anggota grup online
    new out[260], escS[48], escM[140];
    EscapeJsonSafe(sname, escS, sizeof(escS));
    EscapeJsonSafe(msgText, escM, sizeof(escM));
    format(out, sizeof(out), "{\"groupId\":%d,\"new\":{\"sender\":\"%s\",\"text\":\"%s\",\"voice\":%s}}",
        grpId, escS, escM, isVoice ? "true" : "false");
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (!IsPlayerConnected(i) || !PlayerData[i][pLoggedIn]) continue;
        new ig = (PlayerData[i][pFaction] > 0) ? PlayerData[i][pFaction] : 99;
        if (ig == grpId)
        {
            SendApkCefPacket(i, EV_GROUP_CHAT, out);
            if (i != playerid) SendPushNotify(i, "Grup WhatsApp", msgText, "whatsapp");
        }
    }
}

stock HandleAuthSubmitPacket(playerid, const jsonStr[])
{
    new mode[16], ucp[24], pass[64], icName[32], dob[16], birth[32];
    new gender, skin, apkVer;
    ModuleJsonGetStr(jsonStr, "mode", mode, sizeof(mode));
    ModuleJsonGetStr(jsonStr, "ucp", ucp, sizeof(ucp));
    ModuleJsonGetStr(jsonStr, "password", pass, sizeof(pass));
    ModuleJsonGetStr(jsonStr, "icName", icName, sizeof(icName));
    ModuleJsonGetStr(jsonStr, "dob", dob, sizeof(dob));
    ModuleJsonGetStr(jsonStr, "birthplace", birth, sizeof(birth));
    gender = ModuleJsonGetInt(jsonStr, "gender", 0);
    skin = ModuleJsonGetInt(jsonStr, "skin", (gender == 1) ? 12 : 29);
    apkVer = ModuleJsonGetInt(jsonStr, "apkVer", 1);
    pApkVer[playerid] = apkVer;

    if (gMaintenanceMode && PlayerData[playerid][pAdminLevel] < STAFF_ADMIN)
    {
        SendAuthCefResult(playerid, false, "Server sedang dalam pemeliharaan. Coba beberapa saat lagi.");
        return;
    }
    if (apkVer < gMinApkVersion)
    {
        new emsg[128];
        format(emsg, sizeof(emsg), "Versi aplikasi terlalu lama (min. build %d). Silakan perbarui APK!", gMinApkVersion);
        SendAuthCefResult(playerid, false, emsg);
        return;
    }
    if (strlen(pass) < 4)
    {
        SendAuthCefResult(playerid, false, "Password minimal 4 karakter.");
        return;
    }

    if (!strlen(ucp)) GetPlayerName(playerid, ucp, sizeof(ucp));
    format(pUcpName[playerid], 24, "%s", ucp);

    if (!strcmp(mode, "login", true))
    {
        new computed[65];
        SHA256_PassHash(pass, PlayerData[playerid][pSalt], computed, sizeof(computed));
        if (!strcmp(computed, PlayerData[playerid][pPassHash], false))
        {
            SendAuthCefResult(playerid, true, "Login berhasil! Memuat karakter...");
            new q[160];
            mysql_format(gDB, q, sizeof(q), "SELECT * FROM `accounts` WHERE `id`=%d LIMIT 1", PlayerData[playerid][pDbId]);
            mysql_tquery(gDB, q, "OnAccountLoaded", "i", playerid);
        }
        else
        {
            SendAuthCefResult(playerid, false, "Password salah! Coba periksa kembali.");
        }
        return;
    }

    // Register UCP + karakter IC
    if (strlen(icName) < 5)
    {
        SendAuthCefResult(playerid, false, "Nama IC minimal 5 karakter (contoh: Budi_Santoso).");
        return;
    }
    if (strlen(dob) != 10 || dob[2] != '/' || dob[5] != '/')
    {
        SendAuthCefResult(playerid, false, "Format Tanggal Lahir wajib DD/MM/YYYY (contoh: 15/05/2000).");
        return;
    }
    if (skin < 0 || skin > 311) skin = (gender == 1) ? 12 : 29;
    format(pIcName[playerid], 32, "%s", icName);
    format(pDob[playerid], 16, "%s", dob);
    format(pBirthplace[playerid], 32, "%s", strlen(birth) ? birth : "Indonesia");
    pGender[playerid] = (gender == 1) ? 1 : 0;
    PlayerData[playerid][pSkin] = skin;

    new name[MAX_PLAYER_NAME], salt[17], hash[65], phone[16], q[512];
    GetPlayerName(playerid, name, sizeof(name));
    GenerateSalt(salt, sizeof(salt));
    SHA256_PassHash(pass, salt, hash, sizeof(hash));
    format(phone, sizeof(phone), "0812%06d", random(999999));
    format(PlayerData[playerid][pSalt], 17, "%s", salt);
    format(PlayerData[playerid][pPassHash], 65, "%s", hash);
    format(PlayerData[playerid][pPhoneNumber], 16, "%s", phone);

    mysql_format(gDB, q, sizeof(q),
        "INSERT INTO `accounts` (`username`,`password`,`salt`,`skin`,`phone_number`,`ucp_name`,`ic_name`,`dob`,`birthplace`,`gender`,`data_kb`) VALUES ('%e','%e','%e',%d,'%e','%e','%e','%e','%e',%d,%d)",
        name, hash, salt, skin, phone, pUcpName[playerid], pIcName[playerid], pDob[playerid], pBirthplace[playerid], pGender[playerid], DEFAULT_DATA_KB);
    mysql_tquery(gDB, q, "OnAccountCreated", "i", playerid);
    SendAuthCefResult(playerid, true, "Karakter berhasil dibuat! Selamat datang di Xyron RP.");
}
