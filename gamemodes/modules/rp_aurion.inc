// =====================================================================
// Xyron Roleplay — Aurion UI, Phone Extensions, Medical Body, Police/MDC,
// Vehicle Bodykit/Tuning/Hood/Turbo/Backfire, Shops, Camera, Graffiti & Jobs
// =====================================================================

#define AURION_MAX_INVOICES     64
#define AURION_MAX_DARK_MSGS    40
#define AURION_MAX_GRAFFITI     24
#define AURION_MAX_BOLOS        16

// ---- Crypto wallet per player (BTC, ETH, SOL, ONX) ----
new Float:pCryptoBal[MAX_PLAYERS][4];
new const gCryptoSym[4][8] = { "BTC", "ETH", "SOL", "ONX" };
new const gCryptoName[4][16] = { "Bitcoin", "Ethereum", "Solana", "OnionCoin" };
new const gCryptoPrice[4] = { 1450000000, 54000000, 2850000, 125000 };
new const gCryptoHex[4][10] = { "#f59e0b", "#6366f1", "#14b8a6", "#22c55e" };

// ---- Invoice system (server-authoritative) ----
enum eAurionInvoice {
    bool:invUsed,
    invId,
    invFromDb,
    invToDb,
    invFromName[32],
    invToName[32],
    invTitle[48],
    invAmount,
    invStatus[12]
};
new gAurionInvoices[AURION_MAX_INVOICES][eAurionInvoice];
new gNextInvoiceId = 1001;

// ---- DarkChat (Onion) ----
enum eDarkChatMsg {
    bool:dcUsed,
    dcChannel[24],
    dcSender[20],
    dcText[96],
    dcTtl[8]
};
new gDarkMsgs[AURION_MAX_DARK_MSGS][eDarkChatMsg];
new pDarkHandle[MAX_PLAYERS][20];

// ---- Vehicle Tuning / Turbo / Knalpot Bumerang / Rim / Seatbelt ----
new bool:gVehTurbo[MAX_VEHICLES];
new bool:gVehBackfire[MAX_VEHICLES];
new gVehRimId[MAX_VEHICLES];
new gVehEngineTier[MAX_VEHICLES];
new Float:gVehLastSpd[MAX_VEHICLES];
new bool:pPlayerSeatbelt[MAX_PLAYERS];
new gBackfireObj[MAX_VEHICLES];
new gBackfireTimer[MAX_VEHICLES];

// ---- Police ALPR, Drone, CineCam, Graffiti, Jobs ----
new bool:pAlprActive[MAX_PLAYERS];
new pAlprLastScan[MAX_PLAYERS];
new bool:pDroneActive[MAX_PLAYERS];
new Float:pDroneX[MAX_PLAYERS];
new Float:pDroneY[MAX_PLAYERS];
new Float:pDroneZ[MAX_PLAYERS];
new bool:pCineActive[MAX_PLAYERS];
new pJobXp[MAX_PLAYERS][12];
new gBoloPlate[AURION_MAX_BOLOS][16];
new gBoloReason[AURION_MAX_BOLOS][48];
new gGraffitiObjs[AURION_MAX_GRAFFITI];
new gGraffitiCount = 0;

forward OnAurionBackfireEnd(vid);
forward AurionSecondTick();

stock AurionBoolStr(bool:v, out[], outSize = 8)
{
    if (v) format(out, outSize, "true");
    else format(out, outSize, "false");
}

stock AurionEscapeJson(const src[], dst[], dstSize)
{
    new j = 0;
    for (new i = 0; src[i] != EOS && j < dstSize - 2; i++)
    {
        if (src[i] == '"' || src[i] == '\\')
        {
            if (j + 2 >= dstSize) break;
            dst[j++] = '\\';
            dst[j++] = src[i];
        }
        else if (src[i] == '\n' || src[i] == '\r')
        {
            dst[j++] = ' ';
        }
        else
        {
            dst[j++] = src[i];
        }
    }
    dst[j] = EOS;
}

stock ResetAurionPlayerState(playerid)
{
    pCryptoBal[playerid][0] = 0.0020;
    pCryptoBal[playerid][1] = 0.0400;
    pCryptoBal[playerid][2] = 1.0000;
    pCryptoBal[playerid][3] = 20.000;
    format(pDarkHandle[playerid], 20, "anon_%04d", 1000 + random(8999));
    pPlayerSeatbelt[playerid] = false;
    pAlprActive[playerid] = false;
    pAlprLastScan[playerid] = 0;
    pDroneActive[playerid] = false;
    pCineActive[playerid] = false;
    for (new j = 0; j < 12; j++) pJobXp[playerid][j] = 0;
}

stock CleanupAurionPlayer(playerid)
{
    if (pDroneActive[playerid] || pCineActive[playerid])
    {
        pDroneActive[playerid] = false;
        pCineActive[playerid] = false;
        TogglePlayerControllable(playerid, true);
        SetCameraBehindPlayer(playerid);
    }
    pAlprActive[playerid] = false;
    pPlayerSeatbelt[playerid] = false;
}

stock SendAurionOpen(playerid, const uiName[], const extraJson[])
{
    new json[1536];
    if (extraJson[0] != EOS)
        format(json, sizeof(json), "{\"ui\":\"%s\",%s}", uiName, extraJson);
    else
        format(json, sizeof(json), "{\"ui\":\"%s\",\"op\":\"open\"}", uiName);
    SendApkCefPacket(playerid, EV_AURION_OPEN, json);
}

stock SendAurionUpdate(playerid, const uiName[], const extraJson[])
{
    new json[1536];
    format(json, sizeof(json), "{\"ui\":\"%s\",%s}", uiName, extraJson);
    SendApkCefPacket(playerid, EV_AURION_ACTION, json);
}

// =====================================================================
// 1. PHONE: GARAGE (Aurion), CRYPTO, INVOICE, DARKCHAT
// =====================================================================
stock SyncPhoneGarageCef(playerid)
{
    new json[1800], item[256], mName[32], aurionGkText[40], cnt = 0;
    new sLock[8], sSto[8], sIns[8], sImp[8];
    format(json, sizeof(json), "{\"cars\":[");
    for (new s = 0; s < MAX_VEH_PER_PLAYER; s++)
    {
        if (!gPlayerVeh[playerid][s][pvExists]) continue;
        GetVehicleModelLabel(gPlayerVeh[playerid][s][pvModel], mName, sizeof(mName));
        new gSlot = FindGarkotSlotByDbId(gPlayerVeh[playerid][s][pvGarkotId]);
        if (gSlot != -1) format(aurionGkText, sizeof(aurionGkText), "%s", gGarkots[gSlot][gkName]);
        else format(aurionGkText, sizeof(aurionGkText), "Parkir Umum");
        new liveVid = gPlayerVeh[playerid][s][pvVehId];
        new fuel = gPlayerVeh[playerid][s][pvFuel];
        new Float:hp = gPlayerVeh[playerid][s][pvHealth];
        new locked = gPlayerVeh[playerid][s][pvLocked];
        if (liveVid != INVALID_VEHICLE_ID)
        {
            fuel = gVehFuel[liveVid];
            GetVehicleHealth(liveVid, hp);
        }
        AurionBoolStr(locked != 0, sLock, sizeof(sLock));
        AurionBoolStr(gPlayerVeh[playerid][s][pvStored] != 0, sSto, sizeof(sSto));
        AurionBoolStr(gPlayerVeh[playerid][s][pvInInsurance] != 0, sIns, sizeof(sIns));
        AurionBoolStr(gPlayerVeh[playerid][s][pvImpounded] != 0, sImp, sizeof(sImp));

        if (cnt > 0) strcat(json, ",");
        format(item, sizeof(item),
            "{\"slot\":%d,\"model\":%d,\"name\":\"%s\",\"plate\":\"%s\",\"fuel\":%d,\"health\":%.0f,\"locked\":%s,\"stored\":%s,\"inInsurance\":%s,\"impounded\":%s,\"garkot\":\"%s\"}",
            s, gPlayerVeh[playerid][s][pvModel], mName, gPlayerVeh[playerid][s][pvPlate],
            fuel, hp, sLock, sSto, sIns, sImp, aurionGkText);
        if (strlen(json) + strlen(item) < sizeof(json) - 16)
        {
            strcat(json, item);
            cnt++;
        }
    }
    strcat(json, "]}");
    SendApkCefPacket(playerid, EV_GARAGE_SYNC, json);
}

stock HandlePhoneGaragePacket(playerid, const json[])
{
    new Node:node, op[20], slot = -1;
    op[0] = EOS;
    if (JSON_Parse(json, node) == 0)
    {
        JSON_GetString(node, "op", op, sizeof(op));
        JSON_GetInt(node, "slot", slot);
        JSON_Cleanup(node);
    }
    if (!strcmp(op, "list", true))
    {
        SyncPhoneGarageCef(playerid);
        return;
    }
    if (slot < 0 || slot >= MAX_VEH_PER_PLAYER || !gPlayerVeh[playerid][slot][pvExists])
    {
        SendClientMessage(playerid, 0xEF4444FF, "[GARASI] Slot kendaraan tidak ditemukan.");
        return;
    }
    if (!strcmp(op, "locate", true))
    {
        new Float:tx = gPlayerVeh[playerid][slot][pvPosX];
        new Float:ty = gPlayerVeh[playerid][slot][pvPosY];
        new Float:tz = gPlayerVeh[playerid][slot][pvPosZ];
        new vid = gPlayerVeh[playerid][slot][pvVehId];
        if (vid != INVALID_VEHICLE_ID) GetVehiclePos(vid, tx, ty, tz);
        else if (gPlayerVeh[playerid][slot][pvStored])
        {
            new gk = FindGarkotSlotByDbId(gPlayerVeh[playerid][slot][pvGarkotId]);
            if (gk != -1) { tx = gGarkots[gk][gkX]; ty = gGarkots[gk][gkY]; tz = gGarkots[gk][gkZ]; }
        }
        SetPlayerCheckpoint(playerid, tx, ty, tz, 4.0);
        new gpsJson[128];
        format(gpsJson, sizeof(gpsJson), "{\"active\":true,\"x\":%.2f,\"y\":%.2f,\"z\":%.2f,\"label\":\"Kendaraan %s\"}",
            tx, ty, tz, gPlayerVeh[playerid][slot][pvPlate]);
        SendApkCefPacket(playerid, EV_GPS_SET, gpsJson);
        SendClientMessage(playerid, 0x38BDF8FF, "[GARASI] Lokasi kendaraan ditandai pada GPS.");
    }
    else if (!strcmp(op, "lock", true))
    {
        new vid = gPlayerVeh[playerid][slot][pvVehId];
        gPlayerVeh[playerid][slot][pvLocked] = gPlayerVeh[playerid][slot][pvLocked] ? 0 : 1;
        if (vid != INVALID_VEHICLE_ID)
        {
            new eng, lgt, alm, drs, bon, bot, obj;
            GetVehicleParamsEx(vid, eng, lgt, alm, drs, bon, bot, obj);
            SetVehicleParamsEx(vid, eng, lgt, alm, gPlayerVeh[playerid][slot][pvLocked] ? VEHICLE_PARAMS_ON : VEHICLE_PARAMS_OFF, bon, bot, obj);
            PlayerPlaySound(playerid, 1147, 0.0, 0.0, 0.0);
        }
        SyncPhoneGarageCef(playerid);
    }
    else if (!strcmp(op, "valet", true))
    {
        if (gPlayerVeh[playerid][slot][pvInInsurance] || gPlayerVeh[playerid][slot][pvImpounded])
        {
            SendClientMessage(playerid, 0xEF4444FF, "[VALET] Kendaraan sedang di Asuransi / disita Polisi.");
            return;
        }
        if (PlayerData[playerid][pBank] < 25000 && PlayerData[playerid][pMoney] < 25000)
        {
            SendClientMessage(playerid, 0xEF4444FF, "[VALET] Biaya antar valet Rp 25.000 tidak mencukupi.");
            return;
        }
        if (PlayerData[playerid][pBank] >= 25000) PlayerData[playerid][pBank] -= 25000;
        else GivePlayerCash(playerid, -25000);
        new Float:px, Float:py, Float:pz, Float:pa;
        GetPlayerPos(playerid, px, py, pz);
        GetPlayerFacingAngle(playerid, pa);
        gPlayerVeh[playerid][slot][pvStored] = 0;
        gPlayerVeh[playerid][slot][pvGarkotId] = 0;
        SpawnPlayerVehSlot(playerid, slot, px + 3.0, py, pz, pa, true);
        SendClientMessage(playerid, 0x22C55EFF, "[VALET] Kendaraan diantar ke lokasimu (Biaya Rp 25.000).");
        SyncPhoneGarageCef(playerid);
    }
    else if (!strcmp(op, "spawn", true) || !strcmp(op, "engine", true))
    {
        new vid = gPlayerVeh[playerid][slot][pvVehId];
        if (vid == INVALID_VEHICLE_ID && !gPlayerVeh[playerid][slot][pvStored] && !gPlayerVeh[playerid][slot][pvInInsurance])
        {
            SpawnPlayerVehSlot(playerid, slot);
        }
        else if (vid != INVALID_VEHICLE_ID)
        {
            new eng, lgt, alm, drs, bon, bot, obj;
            GetVehicleParamsEx(vid, eng, lgt, alm, drs, bon, bot, obj);
            new nextEng = (eng == VEHICLE_PARAMS_ON) ? VEHICLE_PARAMS_OFF : VEHICLE_PARAMS_ON;
            SetVehicleParamsEx(vid, nextEng, nextEng, alm, drs, bon, bot, obj);
        }
        SyncPhoneGarageCef(playerid);
    }
    else if (!strcmp(op, "claim", true))
    {
        if (!gPlayerVeh[playerid][slot][pvInInsurance]) return;
        if (PlayerData[playerid][pBank] < INSURANCE_CLAIM_FEE)
        {
            SendClientMessage(playerid, 0xEF4444FF, "[ASURANSI] Saldo bank kurang untuk klaim.");
            return;
        }
        PlayerData[playerid][pBank] -= INSURANCE_CLAIM_FEE;
        gPlayerVeh[playerid][slot][pvInInsurance] = 0;
        gPlayerVeh[playerid][slot][pvHealth] = 1000.0;
        gPlayerVeh[playerid][slot][pvFuel] = 100;
        new Float:px, Float:py, Float:pz, Float:pa;
        GetPlayerPos(playerid, px, py, pz);
        GetPlayerFacingAngle(playerid, pa);
        SpawnPlayerVehSlot(playerid, slot, px + 3.0, py, pz, pa, true);
        SendClientMessage(playerid, 0x22C55EFF, "[ASURANSI] Klaim disetujui! Kendaraan langsung diantar.");
        SyncPhoneGarageCef(playerid);
    }
}

stock FindCryptoIdx(const sym[])
{
    for (new i = 0; i < 4; i++)
    {
        if (!strcmp(sym, gCryptoSym[i], true)) return i;
    }
    return -1;
}

stock SyncPhoneCryptoCef(playerid)
{
    new json[1024], row[160], wallet[24];
    format(wallet, sizeof(wallet), "0xXYR%05d", PlayerData[playerid][pDbId] > 0 ? PlayerData[playerid][pDbId] : (100 + playerid));
    format(json, sizeof(json), "{\"wallet\":\"%s\",\"balanceBank\":%d,\"coins\":[", wallet, PlayerData[playerid][pBank]);
    for (new i = 0; i < 4; i++)
    {
        new Float:chg = (i == 2) ? -0.9 : (i == 3 ? 5.2 : 2.1);
        if (i > 0) strcat(json, ",");
        format(row, sizeof(row), "{\"sym\":\"%s\",\"name\":\"%s\",\"price\":%d,\"chg\":%.1f,\"owned\":%.4f,\"color\":\"%s\"}",
            gCryptoSym[i], gCryptoName[i], gCryptoPrice[i], chg, pCryptoBal[playerid][i], gCryptoHex[i]);
        strcat(json, row);
    }
    strcat(json, "]}");
    SendApkCefPacket(playerid, EV_CRYPTO_SYNC, json);
}

stock HandlePhoneCryptoPacket(playerid, const json[])
{
    new Node:node, op[16], sym[10], fromSym[10], toSym[10], toStr[24], idr = 0, Float:amt = 0.0;
    op[0] = EOS; sym[0] = EOS; fromSym[0] = EOS; toSym[0] = EOS; toStr[0] = EOS;
    if (JSON_Parse(json, node) == 0)
    {
        JSON_GetString(node, "op", op, sizeof(op));
        JSON_GetString(node, "sym", sym, sizeof(sym));
        JSON_GetString(node, "from", fromSym, sizeof(fromSym));
        JSON_GetString(node, "to", toSym, sizeof(toSym));
        JSON_GetString(node, "to", toStr, sizeof(toStr));
        JSON_GetInt(node, "idr", idr);
        JSON_GetFloat(node, "amt", amt);
        JSON_Cleanup(node);
    }
    if (!strcmp(op, "home", true)) { SyncPhoneCryptoCef(playerid); return; }
    if (!strcmp(op, "buy", true))
    {
        new idx = FindCryptoIdx(sym);
        if (idx == -1 || idr < 10000) return;
        if (PlayerData[playerid][pBank] < idr)
        {
            SendClientMessage(playerid, 0xEF4444FF, "[CRYPTO] Saldo bank tidak mencukupi.");
            return;
        }
        new Float:coins = float(idr) / float(gCryptoPrice[idx]);
        PlayerData[playerid][pBank] -= idr;
        pCryptoBal[playerid][idx] += coins;
        LogTransaction(playerid, "crypto_buy", "bank", -idr, PlayerData[playerid][pBank], sym);
        SendClientMessage(playerid, 0x22C55EFF, "[CRYPTO] Pembelian aset kripto berhasil.");
    }
    else if (!strcmp(op, "withdraw", true))
    {
        new idx = FindCryptoIdx(sym);
        if (idx == -1 || amt <= 0.0 || pCryptoBal[playerid][idx] < amt)
        {
            SendClientMessage(playerid, 0xEF4444FF, "[CRYPTO] Saldo koin tidak mencukupi.");
            return;
        }
        new cashout = floatround(amt * float(gCryptoPrice[idx]));
        pCryptoBal[playerid][idx] -= amt;
        PlayerData[playerid][pBank] += cashout;
        LogTransaction(playerid, "crypto_sell", "bank", cashout, PlayerData[playerid][pBank], sym);
        SendClientMessage(playerid, 0x22C55EFF, "[CRYPTO] Pencairan ke Bank Asia Afrika berhasil!");
    }
    else if (!strcmp(op, "swap", true))
    {
        new fIdx = FindCryptoIdx(fromSym), tIdx = FindCryptoIdx(toSym);
        if (fIdx == -1 || tIdx == -1 || fIdx == tIdx || amt <= 0.0 || pCryptoBal[playerid][fIdx] < amt)
        {
            SendClientMessage(playerid, 0xEF4444FF, "[CRYPTO] Saldo koin asal tidak cukup.");
            return;
        }
        new Float:idrVal = amt * float(gCryptoPrice[fIdx]);
        pCryptoBal[playerid][fIdx] -= amt;
        pCryptoBal[playerid][tIdx] += (idrVal / float(gCryptoPrice[tIdx]));
        SendClientMessage(playerid, 0x22C55EFF, "[CRYPTO] Swap koin selesai.");
    }
    else if (!strcmp(op, "send", true))
    {
        new idx = FindCryptoIdx(sym);
        new tid = strval(toStr);
        if (idx == -1 || amt <= 0.0 || pCryptoBal[playerid][idx] < amt || !IsPlayerConnected(tid) || tid == playerid)
        {
            SendClientMessage(playerid, 0xEF4444FF, "[CRYPTO] Gagal kirim: cek ID tujuan & saldo koin.");
            return;
        }
        pCryptoBal[playerid][idx] -= amt;
        pCryptoBal[tid][idx] += amt;
        SendClientMessage(playerid, 0x22C55EFF, "[CRYPTO] Koin terkirim ke dompet tujuan.");
        SendClientMessage(tid, 0x38BDF8FF, "[CRYPTO] Kamu baru saja menerima transfer kripto!");
        SyncPhoneCryptoCef(tid);
    }
    SyncPhoneCryptoCef(playerid);
    SyncPlayerHud(playerid);
}

stock SyncPhoneInvoiceCef(playerid)
{
    new json[1600], item[192], myName[32], fCnt = 0, sCnt = 0;
    GetPlayerName(playerid, myName, sizeof(myName));
    format(json, sizeof(json), "{\"inbox\":[");
    for (new i = 0; i < AURION_MAX_INVOICES; i++)
    {
        if (!gAurionInvoices[i][invUsed]) continue;
        if (!strcmp(gAurionInvoices[i][invToName], myName, true))
        {
            format(item, sizeof(item), "{\"id\":%d,\"fromName\":\"%s\",\"title\":\"%s\",\"amount\":%d,\"status\":\"%s\"}",
                gAurionInvoices[i][invId], gAurionInvoices[i][invFromName],
                gAurionInvoices[i][invTitle], gAurionInvoices[i][invAmount], gAurionInvoices[i][invStatus]);
            if (strlen(json) + strlen(item) < 900)
            {
                if (fCnt > 0) strcat(json, ",");
                strcat(json, item);
                fCnt++;
            }
        }
    }
    strcat(json, "],\"sent\":[");
    for (new i = 0; i < AURION_MAX_INVOICES; i++)
    {
        if (!gAurionInvoices[i][invUsed]) continue;
        if (!strcmp(gAurionInvoices[i][invFromName], myName, true))
        {
            format(item, sizeof(item), "{\"id\":%d,\"toName\":\"%s\",\"title\":\"%s\",\"amount\":%d,\"status\":\"%s\"}",
                gAurionInvoices[i][invId], gAurionInvoices[i][invToName],
                gAurionInvoices[i][invTitle], gAurionInvoices[i][invAmount], gAurionInvoices[i][invStatus]);
            if (strlen(json) + strlen(item) < sizeof(json) - 16)
            {
                if (sCnt > 0) strcat(json, ",");
                strcat(json, item);
                sCnt++;
            }
        }
    }
    strcat(json, "]}");
    SendApkCefPacket(playerid, EV_INVOICE_SYNC, json);
}

stock HandlePhoneInvoicePacket(playerid, const json[])
{
    new Node:node, op[16], targetStr[32], title[48], amount = 0, invNum = 0;
    op[0] = EOS; targetStr[0] = EOS; title[0] = EOS;
    if (JSON_Parse(json, node) == 0)
    {
        JSON_GetString(node, "op", op, sizeof(op));
        JSON_GetString(node, "target", targetStr, sizeof(targetStr));
        JSON_GetString(node, "title", title, sizeof(title));
        JSON_GetInt(node, "amount", amount);
        JSON_GetInt(node, "id", invNum);
        JSON_Cleanup(node);
    }
    if (!strcmp(op, "list", true)) { SyncPhoneInvoiceCef(playerid); return; }
    if (!strcmp(op, "create", true))
    {
        new tid = strval(targetStr);
        if (!IsPlayerConnected(tid))
        {
            for (new i = 0; i < MAX_PLAYERS; i++)
            {
                if (IsPlayerConnected(i) && !strcmp(PlayerData[i][pPhoneNumber], targetStr, true)) { tid = i; break; }
            }
        }
        if (!IsPlayerConnected(tid) || amount <= 0)
        {
            SendClientMessage(playerid, 0xEF4444FF, "[INVOICE] Target tidak ditemukan / nominal tidak valid.");
            return;
        }
        new slot = -1;
        for (new i = 0; i < AURION_MAX_INVOICES; i++) if (!gAurionInvoices[i][invUsed]) { slot = i; break; }
        if (slot == -1) slot = 0;
        gAurionInvoices[slot][invUsed] = true;
        gAurionInvoices[slot][invId] = gNextInvoiceId++;
        gAurionInvoices[slot][invFromDb] = PlayerData[playerid][pDbId];
        gAurionInvoices[slot][invToDb] = PlayerData[tid][pDbId];
        GetPlayerName(playerid, gAurionInvoices[slot][invFromName], 32);
        GetPlayerName(tid, gAurionInvoices[slot][invToName], 32);
        AurionEscapeJson(title, gAurionInvoices[slot][invTitle], 48);
        gAurionInvoices[slot][invAmount] = amount;
        format(gAurionInvoices[slot][invStatus], 12, "unpaid");
        SendClientMessage(playerid, 0x22C55EFF, "[INVOICE] Tagihan dikirim.");
        SendClientMessage(tid, 0x38BDF8FF, "[INVOICE] Kamu menerima tagihan baru di HP!");
        SyncPhoneInvoiceCef(playerid);
        SyncPhoneInvoiceCef(tid);
        return;
    }
    for (new i = 0; i < AURION_MAX_INVOICES; i++)
    {
        if (!gAurionInvoices[i][invUsed] || gAurionInvoices[i][invId] != invNum) continue;
        if (!strcmp(op, "pay", true) && !strcmp(gAurionInvoices[i][invStatus], "unpaid", true))
        {
            new amt = gAurionInvoices[i][invAmount];
            if (PlayerData[playerid][pBank] < amt && PlayerData[playerid][pMoney] < amt)
            {
                SendClientMessage(playerid, 0xEF4444FF, "[INVOICE] Saldo Bank/Tunai tidak mencukupi.");
                return;
            }
            if (PlayerData[playerid][pBank] >= amt) PlayerData[playerid][pBank] -= amt;
            else GivePlayerCash(playerid, -amt);
            format(gAurionInvoices[i][invStatus], 12, "paid");
            new owner = FindOwnerOnlineByDbId(gAurionInvoices[i][invFromDb]);
            if (owner != INVALID_PLAYER_ID)
            {
                PlayerData[owner][pBank] += amt;
                SendClientMessage(owner, 0x22C55EFF, "[INVOICE] Tagihanmu telah dibayar!");
                SyncPhoneInvoiceCef(owner);
            }
            SendClientMessage(playerid, 0x22C55EFF, "[INVOICE] Tagihan berhasil dibayar.");
        }
        else if (!strcmp(op, "decline", true)) format(gAurionInvoices[i][invStatus], 12, "declined");
        else if (!strcmp(op, "cancel", true)) format(gAurionInvoices[i][invStatus], 12, "cancelled");
        break;
    }
    SyncPhoneInvoiceCef(playerid);
    SyncPlayerHud(playerid);
}

stock SyncPhoneDarkChatCef(playerid)
{
    new json[1500], row[192], cnt = 0;
    format(json, sizeof(json), "{\"handle\":\"%s\",\"msgs\":[", pDarkHandle[playerid]);
    for (new i = 0; i < AURION_MAX_DARK_MSGS; i++)
    {
        if (!gDarkMsgs[i][dcUsed]) continue;
        format(row, sizeof(row), "{\"ch\":\"%s\",\"sender\":\"%s\",\"text\":\"%s\",\"ttl\":\"%s\"}",
            gDarkMsgs[i][dcChannel], gDarkMsgs[i][dcSender], gDarkMsgs[i][dcText], gDarkMsgs[i][dcTtl]);
        if (strlen(json) + strlen(row) < sizeof(json) - 16)
        {
            if (cnt > 0) strcat(json, ",");
            strcat(json, row);
            cnt++;
        }
    }
    strcat(json, "]}");
    SendApkCefPacket(playerid, EV_DARKCHAT_SYNC, json);
}

stock HandlePhoneDarkChatPacket(playerid, const json[])
{
    new Node:node, op[16], ch[24], text[96], ttl[8], dropId = 0;
    op[0] = EOS; ch[0] = EOS; text[0] = EOS; format(ttl, sizeof(ttl), "15m");
    if (JSON_Parse(json, node) == 0)
    {
        JSON_GetString(node, "op", op, sizeof(op));
        JSON_GetString(node, "ch", ch, sizeof(ch));
        JSON_GetString(node, "text", text, sizeof(text));
        JSON_GetString(node, "ttl", ttl, sizeof(ttl));
        JSON_GetInt(node, "id", dropId);
        JSON_Cleanup(node);
    }
    if (!strcmp(op, "burn", true))
    {
        format(pDarkHandle[playerid], 20, "anon_%04d", 1000 + random(8999));
        SyncPhoneDarkChatCef(playerid);
        return;
    }
    if (!strcmp(op, "drop", true))
    {
        new Float:dx = (dropId == 2) ? 1320.5 : 2480.0;
        new Float:dy = (dropId == 2) ? 245.0 : -2450.0;
        new Float:dz = 13.5;
        SetPlayerCheckpoint(playerid, dx, dy, dz, 4.0);
        new gpsJson[128];
        format(gpsJson, sizeof(gpsJson), "{\"active\":true,\"x\":%.1f,\"y\":%.1f,\"z\":%.1f,\"label\":\"Dead Drop Rahasia\"}", dx, dy, dz);
        SendApkCefPacket(playerid, EV_GPS_SET, gpsJson);
        SendClientMessage(playerid, 0x22C55EFF, "[ONION] Titik Dead Drop ditandai pada GPS.");
        return;
    }
    if (!strcmp(op, "send", true) && text[0] != EOS)
    {
        new slot = -1;
        for (new i = 0; i < AURION_MAX_DARK_MSGS; i++) if (!gDarkMsgs[i][dcUsed]) { slot = i; break; }
        if (slot == -1)
        {
            for (new i = 0; i < AURION_MAX_DARK_MSGS - 1; i++) gDarkMsgs[i] = gDarkMsgs[i + 1];
            slot = AURION_MAX_DARK_MSGS - 1;
        }
        gDarkMsgs[slot][dcUsed] = true;
        if (ch[0] != EOS) format(gDarkMsgs[slot][dcChannel], 24, "%s", ch);
        else format(gDarkMsgs[slot][dcChannel], 24, "#pasar-gelap");
        format(gDarkMsgs[slot][dcSender], 20, "%s", pDarkHandle[playerid]);
        AurionEscapeJson(text, gDarkMsgs[slot][dcText], 96);
        format(gDarkMsgs[slot][dcTtl], 8, "%s", ttl);
        for (new p = 0; p < MAX_PLAYERS; p++)
        {
            if (IsPlayerConnected(p) && PlayerData[p][pLoggedIn]) SyncPhoneDarkChatCef(p);
        }
        return;
    }
    SyncPhoneDarkChatCef(playerid);
}

// =====================================================================
// 2. AURION MEDICAL BODY DIAGRAM (rp-medical/body_ui.html)
// =====================================================================
stock SendAurionMedicalBody(viewerid, targetid)
{
    if (!IsPlayerConnected(viewerid) || !IsPlayerConnected(targetid)) return;
    new Float:hp, Float:arm, tName[32], escName[32];
    GetPlayerHealth(targetid, hp);
    GetPlayerArmour(targetid, arm);
    GetPlayerName(targetid, tName, sizeof(tName));
    AurionEscapeJson(tName, escName, sizeof(escName));

    new bool:anyBleed = IsPlayerBleeding(targetid);
    new bool:anySevere = pDowned[targetid] || HasBrokenLeg(targetid);
    new statusStr[16], bleedStr[16], sSelf[8], sSev[8];
    if (pDowned[targetid]) format(statusStr, sizeof(statusStr), "critical");
    else if (anyBleed) format(statusStr, sizeof(statusStr), "bleeding");
    else if (anySevere) format(statusStr, sizeof(statusStr), "injured");
    else format(statusStr, sizeof(statusStr), "healthy");

    if (anyBleed) format(bleedStr, sizeof(bleedStr), "active");
    else format(bleedStr, sizeof(bleedStr), "none");

    AurionBoolStr(viewerid == targetid, sSelf, sizeof(sSelf));
    AurionBoolStr(anySevere, sSev, sizeof(sSev));

    new const aurionKeys[7][12] = { "head", "torso", "right_arm", "left_arm", "right_leg", "left_leg", "groin" };
    new const aurionLabels[7][28] = {
        "Kepala (Head)", "Dada & Perut (Torso)", "Lengan Kanan", "Lengan Kiri",
        "Kaki Kanan", "Kaki Kiri", "Pinggul (Groin)"
    };
    new const bpMap[7] = { 6, 0, 3, 2, 5, 4, 1 };

    new partsJson[1400], row[192], wtName[28], cond[72], sev[16], bld[16];
    partsJson[0] = EOS;
    for (new i = 0; i < 7; i++)
    {
        new b = bpMap[i];
        new hits = pWoundHits[targetid][b];
        if (hits <= 0 && !pWoundBleed[targetid][b] && !pWoundBroken[targetid][b])
        {
            format(sev, sizeof(sev), "normal");
            format(bld, sizeof(bld), "none");
            format(cond, sizeof(cond), "Normal");
        }
        else
        {
            GetWoundTypeName(pWoundType[targetid][b], wtName, sizeof(wtName));
            if (pWoundBroken[targetid][b] || pWoundDmg[targetid][b] >= 35.0 || hits >= 3)
                format(sev, sizeof(sev), "severe");
            else if (pWoundBleed[targetid][b] || pWoundDmg[targetid][b] >= 15.0)
                format(sev, sizeof(sev), "moderate");
            else
                format(sev, sizeof(sev), "minor");

            if (pWoundBleed[targetid][b]) format(bld, sizeof(bld), "unbandaged");
            else format(bld, sizeof(bld), "none");

            format(cond, sizeof(cond), "%s (%dx)", wtName, hits);
            if (pWoundBleed[targetid][b]) strcat(cond, " · Berdarah");
            if (pWoundBroken[targetid][b]) strcat(cond, " · Patah Tulang");
        }
        if (i > 0) strcat(partsJson, ",");
        format(row, sizeof(row), "{\"key\":\"%s\",\"label\":\"%s\",\"condition\":\"%s\",\"severity\":\"%s\",\"bleeding\":\"%s\"}",
            aurionKeys[i], aurionLabels[i], cond, sev, bld);
        strcat(partsJson, row);
    }

    new body[1800];
    format(body, sizeof(body),
        "\"op\":\"open\",\"is_self\":%s,\"target_name\":\"%s\",\"hp\":%.0f,\"armor\":%.0f,\"status\":\"%s\",\"bleed_state\":\"%s\",\"has_severe\":%s,\"parts\":[%s]",
        sSelf, escName, hp, arm, statusStr, bleedStr, sSev, partsJson);
    SendAurionOpen(viewerid, "body", body);
}

// =====================================================================
// 3. AURION FACTIONS, VEHICLES, SHOPS, CAMERA, GRAFFITI & 10+ JOBS
// =====================================================================
stock OpenAurionVehiclePanel(playerid, const panel[])
{
    new vid = GetPlayerVehicleID(playerid);
    if (vid == 0 || vid == INVALID_VEHICLE_ID) vid = pOwnedVehHandle[playerid];
    if (!strcmp(panel, "veh", true))
    {
        new eng = 0, lgt = 0, alm = 0, drs = 0, bon = 0, bot = 0, obj = 0, fuel = 100;
        new mName[32], plate[VEHICLE_PLATE_LEN], sRole[12], sEng[8], sLgt[8], sDrs[8], sBelt[8];
        format(mName, sizeof(mName), "Kendaraan");
        format(plate, sizeof(plate), "XYRON");
        if (vid != 0 && vid != INVALID_VEHICLE_ID)
        {
            GetVehicleParamsEx(vid, eng, lgt, alm, drs, bon, bot, obj);
            GetVehicleModelLabel(GetVehicleModel(vid), mName, sizeof(mName));
            fuel = gVehFuel[vid];
            if (gVehPlate[vid][0] != EOS) format(plate, sizeof(plate), "%s", gVehPlate[vid]);
        }
        if (GetPlayerState(playerid) == PLAYER_STATE_DRIVER) format(sRole, sizeof(sRole), "driver");
        else format(sRole, sizeof(sRole), "passenger");
        AurionBoolStr(eng == VEHICLE_PARAMS_ON, sEng, sizeof(sEng));
        AurionBoolStr(lgt == VEHICLE_PARAMS_ON, sLgt, sizeof(sLgt));
        AurionBoolStr(drs == VEHICLE_PARAMS_ON, sDrs, sizeof(sDrs));
        AurionBoolStr(pPlayerSeatbelt[playerid], sBelt, sizeof(sBelt));

        new body[420];
        format(body, sizeof(body),
            "\"op\":\"open\",\"target_id\":%d,\"target_name\":\"%s · %s\",\"role\":\"%s\",\"owner\":true,\"can_lock\":true,\"can_start\":true,\"engine\":%s,\"lights\":%s,\"locked\":%s,\"seatbelt\":%s,\"has_seatbelt\":true,\"fuel\":%d,\"insured\":true,\"ins_days\":30,\"state\":\"ok\"",
            vid, mName, plate, sRole, sEng, sLgt, sDrs, sBelt, fuel);
        SendAurionOpen(playerid, "veh", body);
    }
    else if (!strcmp(panel, "hood", true))
    {
        new Float:vh = 1000.0, mName[32], plate[VEHICLE_PLATE_LEN], sTurbo[8], sBf[8];
        format(mName, sizeof(mName), "Kendaraan");
        format(plate, sizeof(plate), "XYRON");
        new bool:hasTurbo = false, bool:hasBf = false, engTier = 0;
        if (vid != 0 && vid != INVALID_VEHICLE_ID)
        {
            GetVehicleHealth(vid, vh);
            GetVehicleModelLabel(GetVehicleModel(vid), mName, sizeof(mName));
            if (gVehPlate[vid][0] != EOS) format(plate, sizeof(plate), "%s", gVehPlate[vid]);
            hasTurbo = gVehTurbo[vid];
            hasBf = gVehBackfire[vid];
            engTier = gVehEngineTier[vid];
            new eng, lgt, alm, drs, bon, bot, obj;
            GetVehicleParamsEx(vid, eng, lgt, alm, drs, bon, bot, obj);
            SetVehicleParamsEx(vid, eng, lgt, alm, drs, VEHICLE_PARAMS_ON, bot, obj);
        }
        AurionBoolStr(hasTurbo, sTurbo, sizeof(sTurbo));
        AurionBoolStr(hasBf, sBf, sizeof(sBf));
        new body[420];
        format(body, sizeof(body),
            "\"op\":\"open\",\"vid\":%d,\"car\":{\"name\":\"%s\",\"plate\":\"%s\"},\"engine\":{\"hp\":%.0f,\"tier\":%d},\"turbo\":{\"installed\":%s},\"backfire\":%s",
            vid, mName, plate, vh, engTier, sTurbo, sBf);
        SendAurionOpen(playerid, "hood", body);
    }
    else if (!strcmp(panel, "tune", true))
    {
        new mName[32];
        GetPlayerName(playerid, mName, sizeof(mName));
        new bf = (vid > 0 && vid < MAX_VEHICLES && gVehBackfire[vid]) ? 1 : 0;
        new col1 = (vid > 0 && vid < MAX_VEHICLES) ? gVehColor1[vid] : 1;
        new col2 = (vid > 0 && vid < MAX_VEHICLES) ? gVehColor2[vid] : 1;
        new body[320];
        format(body, sizeof(body),
            "\"op\":\"open\",\"vid\":%d,\"owner\":\"%s\",\"fee\":50000,\"self\":true,\"bf\":%d,\"bf_o\":%d,\"c1\":%d,\"c2\":%d",
            vid, mName, bf, bf, col1, col2);
        SendAurionOpen(playerid, "tune", body);
    }
    else if (!strcmp(panel, "paint", true))
    {
        new col1 = (vid > 0 && vid < MAX_VEHICLES) ? gVehColor1[vid] : 1;
        new col2 = (vid > 0 && vid < MAX_VEHICLES) ? gVehColor2[vid] : 1;
        new body[180];
        format(body, sizeof(body), "\"op\":\"open\",\"c1\":%d,\"c2\":%d,\"cans\":5", col1, col2);
        SendAurionOpen(playerid, "paint", body);
    }
    else if (!strcmp(panel, "mechanic", true))
    {
        new Float:vh = 1000.0;
        if (vid != 0 && vid != INVALID_VEHICLE_ID) GetVehicleHealth(vid, vh);
        new body[220];
        format(body, sizeof(body), "\"op\":\"open\",\"cash\":%d,\"car\":{\"vid\":%d,\"hp\":%.0f}",
            PlayerData[playerid][pMoney], vid, vh);
        SendAurionOpen(playerid, "mechanic", body);
    }
    else if (!strcmp(panel, "garage", true))
    {
        new body[1600], item[192], mName[32], cnt = 0;
        format(body, sizeof(body), "\"op\":\"open\",\"kind\":\"retrieve\",\"lot_used\":0,\"lot_max\":5,\"cars\":[");
        for (new s = 0; s < MAX_VEH_PER_PLAYER; s++)
        {
            if (!gPlayerVeh[playerid][s][pvExists]) continue;
            GetVehicleModelLabel(gPlayerVeh[playerid][s][pvModel], mName, sizeof(mName));
            format(item, sizeof(item), "{\"id\":%d,\"name\":\"%s\",\"plate\":\"%s\",\"fuel\":%d}",
                s, mName, gPlayerVeh[playerid][s][pvPlate], gPlayerVeh[playerid][s][pvFuel]);
            if (strlen(body) + strlen(item) < sizeof(body) - 16)
            {
                if (cnt > 0) strcat(body, ",");
                strcat(body, item);
                cnt++;
            }
        }
        strcat(body, "]");
        SendAurionOpen(playerid, "garage", body);
    }
}

stock TriggerBackfireEffect(vid)
{
    if (vid <= 0 || vid >= MAX_VEHICLES) return;
    new Float:vx, Float:vy, Float:vz, Float:va;
    GetVehiclePos(vid, vx, vy, vz);
    GetVehicleZAngle(vid, va);
    new Float:bx = vx + floatsin(va, degrees) * 2.2;
    new Float:by = vy - floatcos(va, degrees) * 2.2;
    if (gBackfireObj[vid] != 0 && gBackfireObj[vid] != INVALID_OBJECT_ID)
    {
        DestroyObject(gBackfireObj[vid]);
        gBackfireObj[vid] = 0;
    }
    gBackfireObj[vid] = CreateObject(18691, bx, by, vz - 0.35, 0.0, 90.0, va);
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (IsPlayerConnected(i) && IsPlayerInRangeOfPoint(i, 22.0, bx, by, vz))
        {
            PlayerPlaySound(i, 1133, bx, by, vz);
        }
    }
    if (gBackfireTimer[vid] != 0) KillTimer(gBackfireTimer[vid]);
    gBackfireTimer[vid] = SetTimerEx("OnAurionBackfireEnd", 420, false, "i", vid);
}

public OnAurionBackfireEnd(vid)
{
    gBackfireTimer[vid] = 0;
    if (gBackfireObj[vid] != 0 && gBackfireObj[vid] != INVALID_OBJECT_ID)
    {
        DestroyObject(gBackfireObj[vid]);
        gBackfireObj[vid] = 0;
    }
    return 1;
}

public AurionSecondTick()
{
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (!IsPlayerConnected(i) || !PlayerData[i][pLoggedIn]) continue;
        if (GetPlayerState(i) == PLAYER_STATE_DRIVER)
        {
            new vid = GetPlayerVehicleID(i);
            if (vid > 0 && vid < MAX_VEHICLES)
            {
                new Float:vx, Float:vy, Float:vz;
                GetVehicleVelocity(vid, vx, vy, vz);
                new Float:spd = VectorSize(vx, vy, 0.0) * 180.0;
                if (gVehTurbo[vid] && spd > 35.0 && spd < 220.0 && spd > gVehLastSpd[vid] + 4.0)
                {
                    SetVehicleVelocity(vid, vx * 1.07, vy * 1.07, vz);
                }
                if (gVehBackfire[vid] && gVehLastSpd[vid] > 70.0 && spd < gVehLastSpd[vid] - 12.0)
                {
                    TriggerBackfireEffect(vid);
                }
                gVehLastSpd[vid] = spd;

                if (pAlprActive[i] && (PlayerData[i][pFaction] == FACTION_POLICE || PlayerData[i][pAdminLevel] >= STAFF_MOD))
                {
                    new nowT = gettime();
                    if (nowT - pAlprLastScan[i] >= 3)
                    {
                        pAlprLastScan[i] = nowT;
                        new Float:px, Float:py, Float:pz, Float:ox, Float:oy, Float:oz;
                        GetVehiclePos(vid, px, py, pz);
                        for (new v = 1; v < MAX_VEHICLES; v++)
                        {
                            if (v == vid || GetVehicleModel(v) == 0) continue;
                            GetVehiclePos(v, ox, oy, oz);
                            if (VectorSize(px - ox, py - oy, pz - oz) <= 18.0)
                            {
                                new mName[32], pl[16], alprJson[256], sBolo[8];
                                GetVehicleModelLabel(GetVehicleModel(v), mName, sizeof(mName));
                                if (gVehPlate[v][0] != EOS) format(pl, sizeof(pl), "%s", gVehPlate[v]);
                                else format(pl, sizeof(pl), "LS-%03d", v);
                                new bool:isBolo = false;
                                for (new b = 0; b < AURION_MAX_BOLOS; b++)
                                {
                                    if (gBoloPlate[b][0] != EOS && !strcmp(gBoloPlate[b], pl, true)) { isBolo = true; break; }
                                }
                                AurionBoolStr(isBolo, sBolo, sizeof(sBolo));
                                format(alprJson, sizeof(alprJson),
                                    "\"op\":\"show\",\"last\":{\"plate\":\"%s\",\"model\":\"%s\",\"speed\":%.0f,\"bolo\":%s}",
                                    pl, mName, spd, sBolo);
                                SendAurionUpdate(i, "alpr", alprJson);
                                break;
                            }
                        }
                    }
                }
            }
        }
    }
    return 1;
}

stock HandleAurionActionPacket(playerid, const json[])
{
    new Node:node, ui[24], rpc[48];
    ui[0] = EOS; rpc[0] = EOS;
    if (JSON_Parse(json, node) != 0) return;
    JSON_GetString(node, "ui", ui, sizeof(ui));
    JSON_GetString(node, "rpc", rpc, sizeof(rpc));

    new Node:dataNode, bool:hasData = (JSON_GetObject(node, "data", dataNode) == 0);
    new op[24], act[24], idStr[32], query[40], numId = 0, c1 = 0, c2 = 0, sampWheel = 0;
    op[0] = EOS; act[0] = EOS; idStr[0] = EOS; query[0] = EOS;
    if (hasData)
    {
        JSON_GetString(dataNode, "op", op, sizeof(op));
        JSON_GetString(dataNode, "act", act, sizeof(act));
        if (act[0] == EOS) JSON_GetString(dataNode, "action", act, sizeof(act));
        JSON_GetString(dataNode, "id", idStr, sizeof(idStr));
        JSON_GetString(dataNode, "q", query, sizeof(query));
        JSON_GetInt(dataNode, "id", numId);
        JSON_GetInt(dataNode, "c1", c1);
        JSON_GetInt(dataNode, "c2", c2);
        JSON_GetInt(dataNode, "samp_wheel", sampWheel);
    }

    if (!strcmp(rpc, "close", true))
    {
        if (pDroneActive[playerid] || pCineActive[playerid])
        {
            pDroneActive[playerid] = false;
            pCineActive[playerid] = false;
            TogglePlayerControllable(playerid, true);
            SetCameraBehindPlayer(playerid);
            SendClientMessage(playerid, 0x38BDF8FF, "[KAMERA] Mode kamera/drone selesai.");
        }
        JSON_Cleanup(node);
        return;
    }

    if (!strcmp(rpc, "rp.cars.interact_act", true))
    {
        if (!strcmp(act, "engine", true)) ToggleVehicleParam(playerid, 0);
        else if (!strcmp(act, "lights", true)) ToggleVehicleParam(playerid, 1);
        else if (!strcmp(act, "lock", true)) ToggleVehicleParam(playerid, 2);
        else if (!strcmp(act, "seatbelt", true))
        {
            pPlayerSeatbelt[playerid] = !pPlayerSeatbelt[playerid];
            if (pPlayerSeatbelt[playerid]) SendClientMessage(playerid, 0x22C55EFF, "[SABUK] Sabuk pengaman terpasang.");
            else SendClientMessage(playerid, 0x22C55EFF, "[SABUK] Sabuk pengaman dilepas.");
        }
        OpenAurionVehiclePanel(playerid, "veh");
    }
    else if (!strcmp(rpc, "rp.cars.paint", true) && !strcmp(act, "apply", true))
    {
        new vid = GetPlayerVehicleID(playerid);
        if (vid == 0) vid = pOwnedVehHandle[playerid];
        if (vid > 0 && vid < MAX_VEHICLES)
        {
            new col1 = (c1 & 0xFF) % 128;
            new col2 = (c2 & 0xFF) % 128;
            ChangeVehicleColours(vid, col1, col2);
            gVehColor1[vid] = col1;
            gVehColor2[vid] = col2;
            SendClientMessage(playerid, 0x22C55EFF, "[CAT] Warna kendaraan berhasil diperbarui!");
        }
    }
    else if (!strcmp(rpc, "rp.mechanic.hood", true))
    {
        new vid = GetPlayerVehicleID(playerid);
        if (vid == 0) vid = pOwnedVehHandle[playerid];
        if (vid > 0 && vid < MAX_VEHICLES)
        {
            if (!strcmp(op, "turbo", true) || !strcmp(act, "turbo", true))
            {
                gVehTurbo[vid] = !gVehTurbo[vid];
                if (gVehTurbo[vid]) SendClientMessage(playerid, 0x22C55EFF, "[MESIN] Turbo Kit aktif! Akselerasi meningkat.");
                else SendClientMessage(playerid, 0x22C55EFF, "[MESIN] Turbo Kit dinonaktifkan.");
            }
            else if (!strcmp(op, "backfire", true) || !strcmp(act, "backfire", true))
            {
                gVehBackfire[vid] = !gVehBackfire[vid];
                if (gVehBackfire[vid])
                {
                    TriggerBackfireEffect(vid);
                    SendClientMessage(playerid, 0xF59E0BFF, "[KNALPOT] Knalpot Bumerang aktif!");
                }
                else SendClientMessage(playerid, 0xF59E0BFF, "[KNALPOT] Knalpot standar.");
            }
            else if (!strcmp(op, "rev", true))
            {
                TriggerBackfireEffect(vid);
            }
            OpenAurionVehiclePanel(playerid, "hood");
        }
    }
    else if (!strcmp(rpc, "rp.mechanic.tune", true))
    {
        new vid = GetPlayerVehicleID(playerid);
        if (vid == 0) vid = pOwnedVehHandle[playerid];
        if (vid > 0 && vid < MAX_VEHICLES)
        {
            if (!strcmp(op, "backfire", true))
            {
                new onVal = 0;
                if (hasData) JSON_GetInt(dataNode, "on", onVal);
                gVehBackfire[vid] = (onVal != 0);
                if (gVehBackfire[vid])
                {
                    TriggerBackfireEffect(vid);
                    SendAurionUpdate(playerid, "tune", "\"op\":\"state\",\"bf\":1,\"toast\":\"Knalpot Bumerang aktif!\"");
                }
                else
                {
                    SendAurionUpdate(playerid, "tune", "\"op\":\"state\",\"bf\":0,\"toast\":\"Knalpot Bumerang dimatikan.\"");
                }
            }
            else if (!strcmp(op, "rev", true))
            {
                TriggerBackfireEffect(vid);
            }
            else if (!strcmp(op, "eng", true))
            {
                new tier = 1;
                if (hasData) JSON_GetInt(dataNode, "tier", tier);
                gVehEngineTier[vid] = tier;
                if (tier >= 3) gVehTurbo[vid] = true;
                SendAurionUpdate(playerid, "tune", "\"op\":\"state\",\"toast\":\"Upgrade mesin diterapkan!\"");
            }
            else if (!strcmp(op, "pick", true))
            {
                new slotName[24];
                slotName[0] = EOS;
                if (hasData) JSON_GetString(dataNode, "slot", slotName, sizeof(slotName));
                if (!strcmp(slotName, "wheels", true) && sampWheel >= 1025)
                {
                    AddVehicleComponent(vid, sampWheel);
                    gVehRimId[vid] = numId;
                    SendAurionUpdate(playerid, "tune", "\"op\":\"state\",\"toast\":\"Velg terpasang pada kendaraan!\"");
                }
                else
                {
                    SendAurionUpdate(playerid, "tune", "\"op\":\"state\",\"toast\":\"Bodykit catalog disimpan!\"");
                }
            }
        }
    }
    else if (!strcmp(rpc, "rp.mechanic.action", true))
    {
        new vid = GetPlayerVehicleID(playerid);
        if (vid == 0) vid = pOwnedVehHandle[playerid];
        if (vid > 0 && vid < MAX_VEHICLES)
        {
            if (PlayerData[playerid][pMoney] < 10000 && PlayerData[playerid][pBank] < 10000)
            {
                SendClientMessage(playerid, 0xEF4444FF, "[BENGKEL] Dana tidak mencukupi (min Rp 10.000).");
            }
            else
            {
                if (PlayerData[playerid][pMoney] >= 10000) GivePlayerCash(playerid, -10000);
                else PlayerData[playerid][pBank] -= 10000;
                RepairVehicle(vid);
                SetVehicleHealth(vid, 1000.0);
                gVehFuel[vid] = 100;
                SendClientMessage(playerid, 0x22C55EFF, "[BENGKEL] Servis selesai! Mesin, bodi, ban & BBM 100%.");
                SendAurionUpdate(playerid, "mechanic", "\"op\":\"open\",\"toast\":\"Servis berhasil!\"");
            }
        }
    }
    else if (!strcmp(rpc, "rp.factions.armory.take", true))
    {
        new wpn = 24, ammo = 60;
        if (!strcmp(idStr, "tazer", true)) { wpn = 23; ammo = 34; }
        else if (!strcmp(idStr, "nitestick", true)) { wpn = 3; ammo = 1; }
        else if (!strcmp(idStr, "mp5", true)) { wpn = 29; ammo = 150; }
        else if (!strcmp(idStr, "shotgun", true)) { wpn = 25; ammo = 40; }
        else if (!strcmp(idStr, "m4", true)) { wpn = 31; ammo = 200; }
        else if (!strcmp(idStr, "sniper", true)) { wpn = 34; ammo = 25; }
        GivePlayerWeapon(playerid, WEAPON:wpn, ammo);
        SendAurionUpdate(playerid, "armory", "\"op\":\"open\",\"has_any_gear\":true,\"toast\":\"Senjata dinas diambil.\"");
    }
    else if (!strcmp(rpc, "rp.factions.armory.ammo", true))
    {
        SetPlayerArmour(playerid, 100.0);
        SendAurionUpdate(playerid, "armory", "\"op\":\"open\",\"toast\":\"Rompi Kevlar & amunisi diisi ulang.\"");
    }
    else if (!strcmp(rpc, "rp.factions.armory.return", true))
    {
        ResetPlayerWeapons(playerid);
        SetPlayerArmour(playerid, 0.0);
        SendAurionUpdate(playerid, "armory", "\"op\":\"open\",\"has_any_gear\":false,\"toast\":\"Senjata dikembalikan ke gudang.\"");
    }
    else if (!strcmp(rpc, "rp.factions.locker.toggle", true))
    {
        PlayerData[playerid][pFactionDuty] = !PlayerData[playerid][pFactionDuty];
        if (PlayerData[playerid][pFactionDuty])
        {
            SendClientMessage(playerid, 0x38BDF8FF, "[DINAS] Status: ON DUTY.");
            SendAurionUpdate(playerid, "locker", "\"op\":\"open\",\"on_duty\":true,\"toast\":\"Sekarang ON DUTY\"");
        }
        else
        {
            SendClientMessage(playerid, 0x38BDF8FF, "[DINAS] Status: OFF DUTY.");
            SendAurionUpdate(playerid, "locker", "\"op\":\"open\",\"on_duty\":false,\"toast\":\"Sekarang OFF DUTY\"");
        }
    }
    else if (!strcmp(rpc, "rp.factions.locker.skin", true) && numId > 0)
    {
        SetPlayerSkin(playerid, numId);
        PlayerData[playerid][pSkin] = numId;
        SendAurionUpdate(playerid, "locker", "\"op\":\"open\",\"toast\":\"Seragam dinas dikenakan.\"");
    }
    else if (!strcmp(rpc, "rp.factions.locker.civilian", true))
    {
        SetPlayerSkin(playerid, 29);
        SendAurionUpdate(playerid, "locker", "\"op\":\"open\",\"toast\":\"Pakaian sipil dikenakan.\"");
    }
    else if (!strcmp(rpc, "rp.factions.alpr.act", true))
    {
        pAlprActive[playerid] = !pAlprActive[playerid];
        if (pAlprActive[playerid]) SendClientMessage(playerid, 0x38BDF8FF, "[ALPR] Radar scan plat otomatis AKTIF.");
        else SendClientMessage(playerid, 0x38BDF8FF, "[ALPR] Radar scan plat NONAKTIF.");
    }
    else if (!strcmp(rpc, "rp.factions.mdc.act", true))
    {
        if (!strcmp(op, "bolo_add", true) && query[0] != EOS)
        {
            for (new b = 0; b < AURION_MAX_BOLOS; b++)
            {
                if (gBoloPlate[b][0] == EOS)
                {
                    format(gBoloPlate[b], 16, "%s", query);
                    format(gBoloReason[b], 48, "BOLO SAPD");
                    break;
                }
            }
        }
        if (query[0] != EOS)
        {
            new foundMsg[256], escQ[40];
            AurionEscapeJson(query, escQ, sizeof(escQ));
            format(foundMsg, sizeof(foundMsg), "\"op\":\"open\",\"toast\":\"MDC diproses untuk: %s\"", escQ);
            SendAurionUpdate(playerid, "mdc", foundMsg);
        }
    }
    else if (!strcmp(rpc, "rp.hospital.action", true))
    {
        if (PlayerData[playerid][pMoney] >= 5000)
        {
            GivePlayerCash(playerid, -5000);
            AddPlayerItem(playerid, ITEM_PERBAN, 2);
            SetPlayerHealth(playerid, 100.0);
            ResetPlayerWounds(playerid);
            SendClientMessage(playerid, 0x22C55EFF, "[APOTEK] Perban & obat dibeli (Rp 5.000). Luka pulih!");
            SendAurionUpdate(playerid, "pharmacy", "\"op\":\"result\",\"toast\":\"Pembelian obat berhasil!\"");
        }
        else SendClientMessage(playerid, 0xEF4444FF, "[APOTEK] Uang tunai kurang (Rp 5.000).");
    }
    else if (!strcmp(rpc, "rp.biz.action", true))
    {
        if (!strcmp(ui, "dealer", true))
        {
            new mdl = 0;
            if (hasData) JSON_GetInt(dataNode, "model", mdl);
            if (mdl >= 400)
            {
                new slot = FindFreePlayerVehSlot(playerid);
                if (slot == -1) SendClientMessage(playerid, 0xEF4444FF, "[DEALER] Garasi penuh (maks 5 kendaraan).");
                else if (PlayerData[playerid][pBank] < 500000) SendClientMessage(playerid, 0xEF4444FF, "[DEALER] Saldo bank min Rp 500.000.");
                else
                {
                    PlayerData[playerid][pBank] -= 500000;
                    new Float:px, Float:py, Float:pz, Float:pa, plate[VEHICLE_PLATE_LEN];
                    GetPlayerPos(playerid, px, py, pz);
                    GetPlayerFacingAngle(playerid, pa);
                    GenerateRandomPlate(plate, sizeof(plate));
                    new vid = CreateVehicle(mdl, px + 2.8, py, pz, pa, 1, 1, -1);
                    if (vid != INVALID_VEHICLE_ID)
                    {
                        SetVehicleNumberPlate(vid, plate);
                        gVehOwnerDbId[vid] = PlayerData[playerid][pDbId];
                        gVehFuel[vid] = 100;
                        format(gVehPlate[vid], VEHICLE_PLATE_LEN, "%s", plate);
                        pOwnedVehHandle[playerid] = vid;
                    }
                    gPlayerVeh[playerid][slot][pvExists] = true;
                    gPlayerVeh[playerid][slot][pvModel] = mdl;
                    gPlayerVeh[playerid][slot][pvFuel] = 100;
                    gPlayerVeh[playerid][slot][pvHealth] = 1000.0;
                    gPlayerVeh[playerid][slot][pvColor1] = 1;
                    gPlayerVeh[playerid][slot][pvColor2] = 1;
                    format(gPlayerVeh[playerid][slot][pvPlate], VEHICLE_PLATE_LEN, "%s", plate);
                    gPlayerVeh[playerid][slot][pvVehId] = vid;
                    SendClientMessage(playerid, 0x22C55EFF, "[DEALER] Pembelian kendaraan Aurion berhasil! Terparkir di sebelahmu.");
                }
            }
        }
        else if (!strcmp(ui, "clothes", true))
        {
            new skinId = numId;
            if (skinId <= 0 && hasData) JSON_GetInt(dataNode, "skin", skinId);
            if (skinId > 0 && skinId < 312)
            {
                SetPlayerSkin(playerid, skinId);
                PlayerData[playerid][pSkin] = skinId;
                SendClientMessage(playerid, 0x22C55EFF, "[BUTIK] Pakaian baru dikenakan!");
            }
        }
        else if (!strcmp(ui, "furniture", true))
        {
            AddPlayerItem(playerid, ITEM_KASUR, 1);
            SendClientMessage(playerid, 0x22C55EFF, "[FURNITUR] Perabot ditambahkan ke inventaris properti!");
        }
    }
    else if (!strcmp(ui, "graffiti", true))
    {
        new Float:px, Float:py, Float:pz, Float:pa;
        GetPlayerPos(playerid, px, py, pz);
        GetPlayerFacingAngle(playerid, pa);
        new Float:gx = px - floatsin(pa, degrees) * 1.4;
        new Float:gy = py + floatcos(pa, degrees) * 1.4;
        new oid = CreateObject(19477, gx, gy, pz + 0.4, 0.0, 0.0, pa);
        if (oid != INVALID_OBJECT_ID)
        {
            new pName[32], tagTxt[48];
            GetPlayerName(playerid, pName, sizeof(pName));
            format(tagTxt, sizeof(tagTxt), "XYRON\n%s", pName);
            SetObjectMaterialText(oid, tagTxt, 0, OBJECT_MATERIAL_SIZE_256x128, "Arial", 32, true, 0xFF22C55E, 0x00000000, OBJECT_MATERIAL_TEXT_ALIGN_CENTER);
            if (gGraffitiCount < AURION_MAX_GRAFFITI) gGraffitiObjs[gGraffitiCount++] = oid;
            SendClientMessage(playerid, 0x22C55EFF, "[GRAFFITI] Karya graffiti berhasil disemprot di lokasi ini!");
        }
    }
    else if (!strcmp(rpc, "rp.fisherman.", true, 13) || !strcmp(rpc, "rp.miner.", true, 9) || !strcmp(rpc, "rp.lumber.", true, 10)
        || !strcmp(rpc, "rp.farm.", true, 8) || !strcmp(rpc, "rp.ranch.", true, 9) || !strcmp(rpc, "rp.courier.", true, 11)
        || !strcmp(rpc, "rp.harbour.", true, 11) || !strcmp(rpc, "rp.bus.", true, 7) || !strcmp(rpc, "rp.trucker.", true, 11)
        || !strcmp(rpc, "rp.sweeper.", true, 11) || !strcmp(rpc, "rp.shipper.", true, 11))
    {
        pJobXp[playerid][0] += 10;
        new pay = 15000 + random(20000) + (pJobXp[playerid][0] * 10);
        GivePlayerCash(playerid, pay);
        new msg[128];
        format(msg, sizeof(msg), "[PEKERJAAN] Tugas selesai! Upah Rp %d masuk ke dompetmu (+10 XP).", pay);
        SendClientMessage(playerid, 0x22C55EFF, msg);
        SyncPlayerHud(playerid);
    }

    JSON_Cleanup(node);
}

// =====================================================================
// 4. SLASH COMMANDS FOR ALL AURION PANELS
// =====================================================================
stock bool:HandleAurionCommands(playerid, const cmd[], const params[])
{
    if (!strcmp(cmd, "/cekluka", true) || !strcmp(cmd, "/periksa", true))
    {
        if (PlayerData[playerid][pFaction] != FACTION_EMS && PlayerData[playerid][pAdminLevel] < STAFF_HELPER)
            return SendClientMessage(playerid, 0xEF4444FF, "[EMS] Khusus Dokter/EMS atau Staff."), true;
        new tid = strlen(params) ? strval(params) : playerid;
        if (!IsPlayerConnected(tid)) return SendClientMessage(playerid, 0xEF4444FF, "[EMS] Gunakan: /cekluka [id]"), true;
        SendAurionMedicalBody(playerid, tid);
        return true;
    }
    if (!strcmp(cmd, "/lukaku", true) || !strcmp(cmd, "/body", true))
    {
        SendAurionMedicalBody(playerid, playerid);
        return true;
    }
    if (!strcmp(cmd, "/mdc", true))
    {
        if (PlayerData[playerid][pFaction] != FACTION_POLICE && PlayerData[playerid][pAdminLevel] < STAFF_MOD)
            return SendClientMessage(playerid, 0xEF4444FF, "[POLISI] Khusus anggota Kepolisian/Staff."), true;
        SendAurionOpen(playerid, "mdc", "\"op\":\"open\",\"can_plate\":true,\"dept\":\"SAPD Xyron\",\"calls\":[],\"bolos\":[]");
        return true;
    }
    if (!strcmp(cmd, "/alpr", true))
    {
        if (PlayerData[playerid][pFaction] != FACTION_POLICE && PlayerData[playerid][pAdminLevel] < STAFF_MOD)
            return SendClientMessage(playerid, 0xEF4444FF, "[POLISI] Khusus Kepolisian/Staff."), true;
        pAlprActive[playerid] = !pAlprActive[playerid];
        if (pAlprActive[playerid]) SendAurionOpen(playerid, "alpr", "\"op\":\"show\",\"locked\":false");
        else SendAurionOpen(playerid, "alpr", "\"op\":\"close\"");
        return true;
    }
    if (!strcmp(cmd, "/forensik", true))
    {
        new tid = strlen(params) ? strval(params) : playerid;
        if (!IsPlayerConnected(tid)) tid = playerid;
        new tName[32], bJson[192];
        GetPlayerName(tid, tName, sizeof(tName));
        format(bJson, sizeof(bJson), "\"op\":\"open\",\"subject\":\"%s\",\"dept\":\"Lab Forensik SAPD\",\"weapons\":[]", tName);
        SendAurionOpen(playerid, "forensics", bJson);
        return true;
    }
    if (!strcmp(cmd, "/bukti", true))
    {
        SendAurionOpen(playerid, "evidence", "\"op\":\"open\",\"dept\":\"Gudang Bukti SAPD\",\"max\":50,\"bags\":[],\"pocket\":[]");
        return true;
    }
    if (!strcmp(cmd, "/armory", true))
    {
        if (PlayerData[playerid][pFaction] != FACTION_POLICE && PlayerData[playerid][pAdminLevel] < STAFF_MOD)
            return SendClientMessage(playerid, 0xEF4444FF, "[POLISI] Khusus Kepolisian/Staff."), true;
        SendAurionOpen(playerid, "armory", "\"op\":\"open\",\"rank\":5,\"rank_name\":\"Inspektur\",\"treasury_cents\":50000000");
        return true;
    }
    if (!strcmp(cmd, "/loker", true))
    {
        new bJson[160], sDuty[8];
        AurionBoolStr(PlayerData[playerid][pFactionDuty], sDuty, sizeof(sDuty));
        format(bJson, sizeof(bJson), "\"op\":\"open\",\"on_duty\":%s,\"rank_name\":\"Personel Dinas\"", sDuty);
        SendAurionOpen(playerid, "locker", bJson);
        return true;
    }
    if (!strcmp(cmd, "/faksi", true)) { SendAurionOpen(playerid, "faction", "\"op\":\"open\""); return true; }
    if (!strcmp(cmd, "/fleet", true)) { SendAurionOpen(playerid, "fleet", "\"op\":\"open\""); return true; }
    if (!strcmp(cmd, "/apotek", true)) { SendAurionOpen(playerid, "pharmacy", "\"op\":\"open\""); return true; }

    if (!strcmp(cmd, "/vmenu", true) || !strcmp(cmd, "/vehui", true)) { OpenAurionVehiclePanel(playerid, "veh"); return true; }
    if (!strcmp(cmd, "/garasiui", true)) { OpenAurionVehiclePanel(playerid, "garage"); return true; }
    if (!strcmp(cmd, "/cat", true) || !strcmp(cmd, "/repaint", true)) { OpenAurionVehiclePanel(playerid, "paint"); return true; }
    if (!strcmp(cmd, "/tune", true) || !strcmp(cmd, "/modif", true)) { OpenAurionVehiclePanel(playerid, "tune"); return true; }
    if (!strcmp(cmd, "/mekanikui", true)) { OpenAurionVehiclePanel(playerid, "mechanic"); return true; }
    if (!strcmp(cmd, "/kap", true) || !strcmp(cmd, "/hood", true)) { OpenAurionVehiclePanel(playerid, "hood"); return true; }

    if (!strcmp(cmd, "/dealer", true))
    {
        new bJson[128];
        format(bJson, sizeof(bJson), "\"op\":\"dealer_open\",\"cash\":%d", PlayerData[playerid][pBank]);
        SendAurionOpen(playerid, "dealer", bJson);
        return true;
    }
    if (!strcmp(cmd, "/bajushop", true) || !strcmp(cmd, "/pakaian", true))
    {
        new bJson[128];
        format(bJson, sizeof(bJson), "\"op\":\"clothes_open\",\"cash\":%d", PlayerData[playerid][pMoney]);
        SendAurionOpen(playerid, "clothes", bJson);
        return true;
    }
    if (!strcmp(cmd, "/tokofurnitur", true) || !strcmp(cmd, "/furnitur", true))
    {
        SendAurionOpen(playerid, "furniture", "\"op\":\"furniture_open\"");
        return true;
    }
    if (!strcmp(cmd, "/rumah", true)) { SendAurionOpen(playerid, "home", "\"op\":\"open\",\"title\":\"Properti Pribadi\""); return true; }
    if (!strcmp(cmd, "/dekor", true)) { SendAurionOpen(playerid, "furnish", "\"op\":\"open\",\"owner\":true,\"title\":\"Penataan Interior\""); return true; }
    if (!strcmp(cmd, "/gudang", true)) { SendAurionOpen(playerid, "warehouse", "\"op\":\"open\",\"alias\":\"Gudang Logistik\""); return true; }
    if (!strcmp(cmd, "/drone", true))
    {
        if (!pDroneActive[playerid])
        {
            pDroneActive[playerid] = true;
            GetPlayerPos(playerid, pDroneX[playerid], pDroneY[playerid], pDroneZ[playerid]);
            TogglePlayerControllable(playerid, false);
            SetPlayerCameraPos(playerid, pDroneX[playerid], pDroneY[playerid] - 12.0, pDroneZ[playerid] + 18.0);
            SetPlayerCameraLookAt(playerid, pDroneX[playerid], pDroneY[playerid], pDroneZ[playerid]);
            SendAurionOpen(playerid, "drone", "\"op\":\"open\"");
        }
        else
        {
            pDroneActive[playerid] = false;
            TogglePlayerControllable(playerid, true);
            SetCameraBehindPlayer(playerid);
            SendAurionOpen(playerid, "drone", "\"op\":\"close\"");
        }
        return true;
    }
    if (!strcmp(cmd, "/cinecam", true))
    {
        pCineActive[playerid] = !pCineActive[playerid];
        if (pCineActive[playerid]) SendAurionOpen(playerid, "cinecam", "\"op\":\"open\",\"fov\":50");
        else SendAurionOpen(playerid, "cinecam", "\"op\":\"close\"");
        return true;
    }
    if (!strcmp(cmd, "/graffiti", true))
    {
        SendAurionOpen(playerid, "graffiti", "\"op\":\"open\"");
        return true;
    }

    if (!strcmp(cmd, "/nelayan", true)) { SendAurionOpen(playerid, "fisherman", "\"op\":\"open\""); return true; }
    if (!strcmp(cmd, "/tambang", true)) { SendAurionOpen(playerid, "miner", "\"op\":\"open\""); return true; }
    if (!strcmp(cmd, "/kayu", true)) { SendAurionOpen(playerid, "lumber", "\"op\":\"open\""); return true; }
    if (!strcmp(cmd, "/sawmill", true)) { SendAurionOpen(playerid, "mill", "\"op\":\"open\""); return true; }
    if (!strcmp(cmd, "/tani", true)) { SendAurionOpen(playerid, "farmer", "\"op\":\"open\""); return true; }
    if (!strcmp(cmd, "/ternak", true)) { SendAurionOpen(playerid, "rancher", "\"op\":\"open\""); return true; }
    if (!strcmp(cmd, "/kurir", true)) { SendAurionOpen(playerid, "courier", "\"op\":\"open\""); return true; }
    if (!strcmp(cmd, "/pelabuhan", true)) { SendAurionOpen(playerid, "harbour", "\"op\":\"open\""); return true; }
    if (!strcmp(cmd, "/bus", true)) { SendAurionOpen(playerid, "bus", "\"op\":\"tick\""); return true; }
    if (!strcmp(cmd, "/truk", true)) { SendAurionOpen(playerid, "trucker", "\"op\":\"open\""); return true; }
    if (!strcmp(cmd, "/sweeper", true)) { SendAurionOpen(playerid, "sweeper", "\"op\":\"open\""); return true; }
    if (!strcmp(cmd, "/shipper", true)) { SendAurionOpen(playerid, "shipper", "\"op\":\"open\""); return true; }
    if (!strcmp(cmd, "/jobs", true) || !strcmp(cmd, "/aurion", true))
    {
        SendClientMessage(playerid, 0x38BDF8FF, "=== Menu Fitur Aurion Xyron ===");
        SendClientMessage(playerid, 0xFFFFFFFF, "Medis & Fraksi: /cekluka [id], /lukaku, /mdc, /alpr, /forensik, /bukti, /armory, /loker, /apotek");
        SendClientMessage(playerid, 0xFFFFFFFF, "Kendaraan & Mekanik: /vmenu, /garasiui, /cat, /tune, /mekanikui, /kap, /dealer");
        SendClientMessage(playerid, 0xFFFFFFFF, "Properti & Gaya: /bajushop, /tokofurnitur, /rumah, /dekor, /gudang, /drone, /cinecam, /graffiti");
        SendClientMessage(playerid, 0xFFFFFFFF, "Pekerjaan (10+): /nelayan, /tambang, /kayu, /sawmill, /tani, /ternak, /kurir, /pelabuhan, /bus, /truk, /sweeper, /shipper");
        return true;
    }

    return false;
}
