// =====================================================================
// Xyron Roleplay — EMS Downed/Revive, Police/Jail, SIM, Robbery & Black Market
// =====================================================================


// ---- Body-Part Wound & Damage System (SA-MP bodypart 3..9) ----
// 0=Torso(3), 1=Groin(4), 2=LeftArm(5), 3=RightArm(6), 4=LeftLeg(7), 5=RightLeg(8), 6=Head(9)
#define MAX_BODY_PARTS      7
#define WOUND_NONE          0
#define WOUND_BRUISE        1   // Memar / Pukulan Tumpul
#define WOUND_SLASH         2   // Luka Sayatan / Tusukan
#define WOUND_BULLET        3   // Luka Tembak
#define WOUND_BURN          4   // Luka Bakar / Ledakan
#define WOUND_FRACTURE      5   // Patah Tulang

new pWoundHits[MAX_PLAYERS][MAX_BODY_PARTS];
new Float:pWoundDmg[MAX_PLAYERS][MAX_BODY_PARTS];
new pWoundType[MAX_PLAYERS][MAX_BODY_PARTS];
new bool:pWoundBleed[MAX_PLAYERS][MAX_BODY_PARTS];
new bool:pWoundBroken[MAX_PLAYERS][MAX_BODY_PARTS];

stock GetBodyPartIdx(bodypart)
{
    if (bodypart >= 3 && bodypart <= 9) return bodypart - 3;
    return 0; // default Torso
}

stock GetBodyPartName(idx, out[], outSize)
{
    switch (idx)
    {
        case 0: format(out, outSize, "Dada / Perut");
        case 1: format(out, outSize, "Pinggul / Selangkangan");
        case 2: format(out, outSize, "Lengan Kiri");
        case 3: format(out, outSize, "Lengan Kanan");
        case 4: format(out, outSize, "Kaki Kiri");
        case 5: format(out, outSize, "Kaki Kanan");
        case 6: format(out, outSize, "Kepala");
        default: format(out, outSize, "Tubuh");
    }
}

stock GetWoundTypeName(wtype, out[], outSize)
{
    switch (wtype)
    {
        case WOUND_BRUISE:   format(out, outSize, "Memar / Tumpul");
        case WOUND_SLASH:    format(out, outSize, "Sayatan / Tusukan");
        case WOUND_BULLET:   format(out, outSize, "Luka Tembak");
        case WOUND_BURN:     format(out, outSize, "Luka Bakar / Ledakan");
        case WOUND_FRACTURE: format(out, outSize, "Patah Tulang");
        default:             format(out, outSize, "Sehat");
    }
}

stock ResetPlayerWounds(playerid)
{
    if (playerid < 0 || playerid >= MAX_PLAYERS) return;
    for (new b = 0; b < MAX_BODY_PARTS; b++)
    {
        pWoundHits[playerid][b] = 0;
        pWoundDmg[playerid][b] = 0.0;
        pWoundType[playerid][b] = WOUND_NONE;
        pWoundBleed[playerid][b] = false;
        pWoundBroken[playerid][b] = false;
    }
}

stock bool:IsPlayerBleeding(playerid)
{
    for (new b = 0; b < MAX_BODY_PARTS; b++)
        if (pWoundBleed[playerid][b]) return true;
    return false;
}

stock bool:HasBrokenLeg(playerid)
{
    return (pWoundBroken[playerid][4] || pWoundBroken[playerid][5]);
}

stock RecordPlayerWound(playerid, issuerid, Float:amount, weaponid, bodypart)
{
    #pragma unused issuerid
    if (!IsPlayerConnected(playerid) || amount <= 0.5) return;
    new idx = GetBodyPartIdx(bodypart);
    new wtype = WOUND_BRUISE;
    new bool:bleed = false;
    new bool:fracture = false;

    if ((weaponid >= 22 && weaponid <= 34) || weaponid == 38)
    {
        wtype = WOUND_BULLET;
        bleed = true;
        if ((idx == 4 || idx == 5) && (amount >= 15.0 || random(100) < 40))
            fracture = true;
    }
    else if (weaponid == 4 || weaponid == 8 || weaponid == 9)
    {
        wtype = WOUND_SLASH;
        bleed = true;
    }
    else if (weaponid == 18 || weaponid == 35 || weaponid == 36 || weaponid == 37 || weaponid == 39 || weaponid == 51)
    {
        wtype = WOUND_BURN;
    }
    else if (weaponid == 54) // Fall damage -> leg fracture
    {
        idx = (random(2) == 0) ? 4 : 5;
        wtype = WOUND_FRACTURE;
        fracture = true;
    }
    else if (weaponid == 49 || weaponid == 50) // Vehicle ram
    {
        wtype = WOUND_BRUISE;
        if (amount >= 18.0 || random(100) < 35) fracture = true;
    }

    pWoundHits[playerid][idx]++;
    pWoundDmg[playerid][idx] += amount;
    if (wtype > pWoundType[playerid][idx]) pWoundType[playerid][idx] = wtype;
    if (bleed) pWoundBleed[playerid][idx] = true;
    if (fracture)
    {
        pWoundBroken[playerid][idx] = true;
        if (idx == 4 || idx == 5)
        {
            ApplyAnimation(playerid, "PED", "FALL_front", 4.0, false, true, true, false, 600);
            SendClientMessage(playerid, 0xF59E0BFF, "[LUKA] Kakimu terasa patah/retak! Segera periksa ke dokter (/ems) atau lihat /lukaku.");
        }
    }

    new Float:hp;
    GetPlayerHealth(playerid, hp);
    if (hp - amount <= 15.0 && !pDowned[playerid])
    {
        PutPlayerInDownedState(playerid);
    }
}

stock ShowWoundReportDialog(viewerid, targetid)
{
    if (!IsPlayerConnected(targetid)) return;
    new tName[MAX_PLAYER_NAME], title[96], body[1024], line[160], bpName[28], wtName[28];
    GetPlayerName(targetid, tName, sizeof(tName));
    format(title, sizeof(title), "Pemeriksaan Luka — %s (ID %d)", tName, targetid);

    new Float:hp;
    GetPlayerHealth(targetid, hp);
    if (pDowned[targetid])
        format(body, sizeof(body), "{EF4444}Status: KRITIS / PINGSAN (%d dtk){FFFFFF} | HP: %.0f

", pDownedSec[targetid], hp);
    else
        format(body, sizeof(body), "{22C55E}Status: SADAR{FFFFFF} | HP: %.0f

", hp);

    new anyWound = 0;
    for (new b = 0; b < MAX_BODY_PARTS; b++)
    {
        if (pWoundHits[targetid][b] <= 0 && !pWoundBleed[targetid][b] && !pWoundBroken[targetid][b]) continue;
        anyWound = 1;
        GetBodyPartName(b, bpName, sizeof(bpName));
        GetWoundTypeName(pWoundType[targetid][b], wtName, sizeof(wtName));
        new extra[48];
        extra[0] = EOS;
        if (pWoundBleed[targetid][b] && pWoundBroken[targetid][b]) format(extra, sizeof(extra), " {EF4444}[BERDARAH + PATAH]");
        else if (pWoundBleed[targetid][b]) format(extra, sizeof(extra), " {EF4444}[BERDARAH]");
        else if (pWoundBroken[targetid][b]) format(extra, sizeof(extra), " {F59E0B}[PATAH TULANG]");
        format(line, sizeof(line), "{38BDF8}%s{FFFFFF}: %s (%dx, %.0f dmg)%s
",
            bpName, wtName, pWoundHits[targetid][b], pWoundDmg[targetid][b], extra);
        strcat(body, line);
    }
    if (!anyWound)
    {
        strcat(body, "{22C55E}Tidak ditemukan luka luar, pendarahan, atau patah tulang.{FFFFFF}
");
    }
    else
    {
        strcat(body, "
{AAAAAA}Saran Medis: Gunakan /obati [id] untuk perawatan luka & patah tulang, atau /revive [id] jika pingsan.");
    }
    ShowPlayerDialog(viewerid, DLG_WOUND_REPORT, DIALOG_STYLE_MSGBOX, title, body, "Tutup", "");
}

stock CountOnlineFaction(factionId)
{
    new cnt = 0;
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (IsPlayerConnected(i) && PlayerData[i][pLoggedIn] && PlayerData[i][pFaction] == factionId)
            cnt++;
    }
    return cnt;
}

stock NotifyFactionPush(factionId, const title[], const body[])
{
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (IsPlayerConnected(i) && PlayerData[i][pLoggedIn] && PlayerData[i][pFaction] == factionId)
        {
            SendClientMessage(i, 0x38BDF8FF, body);
            SendPushNotify(i, title, body, "dispatch");
        }
    }
}

stock AddCriminalRecord(targetid, const officerName[], const charge[], fineAmt, jailSec)
{
    if (gDB == MYSQL_INVALID_HANDLE || mysql_errno(gDB) != 0) return;
    if (PlayerData[targetid][pDbId] <= 0) return;
    new q[320];
    mysql_format(gDB, q, sizeof(q),
        "INSERT INTO `criminal_records` (`account_id`,`officer_name`,`charge`,`fine_amount`,`jail_sec`) VALUES (%d,'%e','%e',%d,%d)",
        PlayerData[targetid][pDbId], officerName, charge, fineAmt, jailSec);
    mysql_tquery(gDB, q);
}

public OnCriminalRecordsLoaded(playerid)
{
    if (!IsPlayerConnected(playerid)) return 1;
    new rows = cache_num_rows();
    if (rows <= 0)
    {
        SendClientMessage(playerid, 0x22C55EFF, "[CATATAN] Tidak ada catatan kriminal tersimpan.");
        return 1;
    }
    SendClientMessage(playerid, 0x38BDF8FF, "=== Catatan Kriminal Database ===");
    new officer[32], charge[96], fine, jsec, msg[160];
    for (new r = 0; r < rows && r < 6; r++)
    {
        cache_get_value_name(r, "officer_name", officer, sizeof(officer));
        cache_get_value_name(r, "charge", charge, sizeof(charge));
        cache_get_value_name_int(r, "fine_amount", fine);
        cache_get_value_name_int(r, "jail_sec", jsec);
        format(msg, sizeof(msg), "- %s | Denda Rp %d | Penjara %ds (oleh %s)", charge, fine, jsec, officer);
        SendClientMessage(playerid, 0xFFFFFFFF, msg);
    }
    return 1;
}

stock PutPlayerInDownedState(playerid)
{
    pDowned[playerid] = true;
    pDownedSec[playerid] = DOWNED_RESPAWN_SEC;
    TogglePlayerControllable(playerid, false);
    ApplyAnimation(playerid, "CRACK", "crckidle2", 4.1, true, false, false, true, 0);
    SetPlayerHealth(playerid, 20.0);
    SendClientMessage(playerid, 0xEF4444FF, "[EMS] Kamu tergeletak pingsan! Gunakan /ems untuk memanggil dokter atau tunggu 90 detik.");
    new name[MAX_PLAYER_NAME], msg[128];
    GetPlayerName(playerid, name, sizeof(name));
    format(msg, sizeof(msg), "[DISPATCH EMS] Warga %s (ID %d) kritis & butuh pertolongan segera!", name, playerid);
    NotifyFactionPush(FACTION_EMS, "Darurat EMS", msg);
}

stock RespawnAtHospital(playerid)
{
    pDowned[playerid] = false;
    pDownedSec[playerid] = 0;
    TogglePlayerControllable(playerid, true);
    ClearAnimations(playerid);
    SetPlayerInterior(playerid, 0);
    SetPlayerVirtualWorld(playerid, 0);
    SetPlayerPos(playerid, 1919.5, 602.4, 10.8);
    SetPlayerFacingAngle(playerid, 90.0);
    SetPlayerHealth(playerid, 85.0);
    ResetPlayerWounds(playerid);

    // Tagihan RS
    if (PlayerData[playerid][pBank] >= HOSPITAL_BILL_AMOUNT)
    {
        PlayerData[playerid][pBank] -= HOSPITAL_BILL_AMOUNT;
        LogTransaction(playerid, "ems_bill", "bank", -HOSPITAL_BILL_AMOUNT, PlayerData[playerid][pBank], "Biaya perawatan RS All Saints");
        SendBankAutoSms(playerid, "Tagihan RS All Saints sebesar Rp 15.000 telah dipotong dari rekening.");
    }
    else
    {
        LogTransaction(playerid, "ems_subsidy", "bank", 0, PlayerData[playerid][pBank], "Subsidi BPJS RS");
    }
    SendClientMessage(playerid, 0x22C55EFF, "[EMS] Kamu telah dirawat di RS All Saints (Biaya: Rp 15.000).");
}

stock bool:HandleEmsPoliceCrimeCommands(playerid, const cmd[], const params[])
{
    // --- EMS ---
    if (!strcmp(cmd, "/ems", true))
    {
        new name[MAX_PLAYER_NAME], Float:x, Float:y, Float:z, msg[160];
        GetPlayerName(playerid, name, sizeof(name));
        GetPlayerPos(playerid, x, y, z);
        format(msg, sizeof(msg), "[DARURAT EMS] %s (ID %d) meminta ambulans! Lokasi: (%.0f, %.0f)", name, playerid, x, y);
        NotifyFactionPush(FACTION_EMS, "Panggilan EMS 119", msg);
        SendClientMessage(playerid, 0x22C55EFF, "[EMS] Panggilan darurat 119 terkirim ke dokter online.");
        return true;
    }
    if (!strcmp(cmd, "/revive", true))
    {
        if (PlayerData[playerid][pFaction] != FACTION_EMS && PlayerData[playerid][pAdminLevel] < STAFF_MOD)
            return SendClientMessage(playerid, 0xEF4444FF, "[EMS] Khusus Dokter/EMS atau Staff."), true;
        new tid = strval(params);
        if (!IsPlayerConnected(tid)) return SendClientMessage(playerid, 0xEF4444FF, "[EMS] Gunakan: /revive [id]"), true;
        pDowned[tid] = false;
        pDownedSec[tid] = 0;
        ResetPlayerWounds(tid);
        TogglePlayerControllable(tid, true);
        ClearAnimations(tid);
        SetPlayerHealth(tid, 100.0);
        SendClientMessage(tid, 0x22C55EFF, "[EMS] Kamu berhasil diselamatkan oleh tim medis / staff!");
        SendClientMessage(playerid, 0x22C55EFF, "[EMS] Pasien berhasil di-revive & seluruh luka dipulihkan.");
        return true;
    }
    if (!strcmp(cmd, "/cekluka", true) || !strcmp(cmd, "/periksa", true))
    {
        if (PlayerData[playerid][pFaction] != FACTION_EMS && PlayerData[playerid][pAdminLevel] < STAFF_HELPER)
            return SendClientMessage(playerid, 0xEF4444FF, "[EMS] Khusus Dokter/EMS atau Staff."), true;
        new tid = strlen(params) ? strval(params) : playerid;
        if (!IsPlayerConnected(tid)) return SendClientMessage(playerid, 0xEF4444FF, "[EMS] Gunakan: /cekluka [id]"), true;
        ShowWoundReportDialog(playerid, tid);
        return true;
    }
    if (!strcmp(cmd, "/lukaku", true))
    {
        ShowWoundReportDialog(playerid, playerid);
        return true;
    }
    if (!strcmp(cmd, "/obati", true))
    {
        if (PlayerData[playerid][pFaction] != FACTION_EMS && PlayerData[playerid][pAdminLevel] < STAFF_MOD)
            return SendClientMessage(playerid, 0xEF4444FF, "[EMS] Khusus Dokter/EMS atau Staff."), true;
        new tid = strlen(params) ? strval(params) : playerid;
        if (!IsPlayerConnected(tid)) return SendClientMessage(playerid, 0xEF4444FF, "[EMS] Gunakan: /obati [id]"), true;
        ResetPlayerWounds(tid);
        pDowned[tid] = false;
        pDownedSec[tid] = 0;
        TogglePlayerControllable(tid, true);
        ClearAnimations(tid);
        SetPlayerHealth(tid, 100.0);
        SendClientMessage(tid, 0x22C55EFF, "[EMS] Luka, pendarahan, dan patah tulangmu telah diobati!");
        SendClientMessage(playerid, 0x22C55EFF, "[EMS] Perawatan pasien selesai.");
        return true;
    }

    // --- POLISI & PENJARA ---
    if (!strcmp(cmd, "/polisi", true))
    {
        new name[MAX_PLAYER_NAME], Float:x, Float:y, Float:z, msg[160];
        GetPlayerName(playerid, name, sizeof(name));
        GetPlayerPos(playerid, x, y, z);
        format(msg, sizeof(msg), "[110 POLISI] Laporan dari %s (ID %d): %s (%.0f, %.0f)", name, playerid, strlen(params) ? params : "Butuh bantuan polisi", x, y);
        NotifyFactionPush(FACTION_POLICE, "Panggilan Polisi 110", msg);
        SendClientMessage(playerid, 0x22C55EFF, "[POLISI] Laporan 110 terkirim ke aparat kepolisian online.");
        return true;
    }
    if (!strcmp(cmd, "/cuff", true))
    {
        if (PlayerData[playerid][pFaction] != FACTION_POLICE) return SendClientMessage(playerid, 0xEF4444FF, "[POLISI] Khusus Polisi/SAPD."), true;
        new tid = strval(params);
        if (!IsPlayerConnected(tid) || tid == playerid) return SendClientMessage(playerid, 0xEF4444FF, "[POLISI] Gunakan: /cuff [id]"), true;
        pCuffed[tid] = true;
        TogglePlayerControllable(tid, false);
        SetPlayerSpecialAction(tid, SPECIAL_ACTION_CUFFED);
        SendClientMessage(tid, 0xEF4444FF, "[POLISI] Kamu diborgol oleh petugas.");
        SendClientMessage(playerid, 0x22C55EFF, "[POLISI] Tersangka berhasil diborgol.");
        return true;
    }
    if (!strcmp(cmd, "/uncuff", true))
    {
        if (PlayerData[playerid][pFaction] != FACTION_POLICE && PlayerData[playerid][pAdminLevel] < STAFF_MOD)
            return SendClientMessage(playerid, 0xEF4444FF, "[POLISI] Khusus Polisi/Staff."), true;
        new tid = strval(params);
        if (!IsPlayerConnected(tid)) return SendClientMessage(playerid, 0xEF4444FF, "[POLISI] Gunakan: /uncuff [id]"), true;
        pCuffed[tid] = false;
        TogglePlayerControllable(tid, true);
        SetPlayerSpecialAction(tid, SPECIAL_ACTION_NONE);
        SendClientMessage(tid, 0x22C55EFF, "[POLISI] Borgol dilepas.");
        return true;
    }
    if (!strcmp(cmd, "/ticket", true))
    {
        if (PlayerData[playerid][pFaction] != FACTION_POLICE) return SendClientMessage(playerid, 0xEF4444FF, "[POLISI] Khusus Polisi/SAPD."), true;
        new tid, rest[80], amt, reason[64];
        if (!sscanf_two_int_str(params, tid, rest, sizeof(rest)) || !IsPlayerConnected(tid))
            return SendClientMessage(playerid, 0xEF4444FF, "[POLISI] Gunakan: /ticket [id] [nominal] [alasan]"), true;
        sscanf_two_int_str(rest, amt, reason, sizeof(reason));
        if (amt <= 0) amt = 25000;
        if (!strlen(reason)) format(reason, sizeof(reason), "Pelanggaran lalu lintas");
        new oname[MAX_PLAYER_NAME];
        GetPlayerName(playerid, oname, sizeof(oname));
        PlayerData[tid][pBank] -= amt;
        LogTransaction(tid, "ticket", "bank", -amt, PlayerData[tid][pBank], reason);
        AddCriminalRecord(tid, oname, reason, amt, 0);
        SendBankAutoSms(tid, "Anda menerima tilang kepolisian & tercatat di arsip kriminal.");
        SendClientMessage(playerid, 0x22C55EFF, "[POLISI] Tilang berhasil dicatat ke database.");
        return true;
    }
    if (!strcmp(cmd, "/jail", true))
    {
        if (PlayerData[playerid][pFaction] != FACTION_POLICE && PlayerData[playerid][pAdminLevel] < STAFF_MOD)
            return SendClientMessage(playerid, 0xEF4444FF, "[POLISI] Khusus Polisi/Staff."), true;
        new tid, rest[80], mins, reason[64];
        if (!sscanf_two_int_str(params, tid, rest, sizeof(rest)) || !IsPlayerConnected(tid))
            return SendClientMessage(playerid, 0xEF4444FF, "[POLISI] Gunakan: /jail [id] [menit] [alasan]"), true;
        sscanf_two_int_str(rest, mins, reason, sizeof(reason));
        if (mins <= 0) mins = 5;
        if (mins > 120) mins = 120;
        if (!strlen(reason)) format(reason, sizeof(reason), "Tindak kriminal");
        pJailSec[tid] = mins * 60;
        pCuffed[tid] = false;
        SetPlayerInterior(tid, 6);
        SetPlayerPos(tid, 264.6, 77.6, 1001.0);
        TogglePlayerControllable(tid, true);
        new oname[MAX_PLAYER_NAME], msg[128];
        GetPlayerName(playerid, oname, sizeof(oname));
        AddCriminalRecord(tid, oname, reason, 0, pJailSec[tid]);
        format(msg, sizeof(msg), "[PENJARA] Kamu ditahan %d menit. Alasan: %s", mins, reason);
        SendClientMessage(tid, 0xEF4444FF, msg);
        SendClientMessage(playerid, 0x22C55EFF, "[PENJARA] Tersangka berhasil dimasukkan ke sel.");
        SaveExtendedAccountFields(tid);
        return true;
    }
    if (!strcmp(cmd, "/unjail", true))
    {
        if (PlayerData[playerid][pFaction] != FACTION_POLICE && PlayerData[playerid][pAdminLevel] < STAFF_MOD)
            return SendClientMessage(playerid, 0xEF4444FF, "[POLISI] Khusus Polisi/Staff."), true;
        new tid = strval(params);
        if (!IsPlayerConnected(tid)) return SendClientMessage(playerid, 0xEF4444FF, "[POLISI] Gunakan: /unjail [id]"), true;
        pJailSec[tid] = 0;
        SetPlayerInterior(tid, 0);
        SetPlayerPos(tid, 1554.0, -1675.0, 16.2);
        SendClientMessage(tid, 0x22C55EFF, "[PENJARA] Kamu telah dibebaskan.");
        SaveExtendedAccountFields(tid);
        return true;
    }
    if (!strcmp(cmd, "/confiscate", true))
    {
        if (PlayerData[playerid][pFaction] != FACTION_POLICE) return SendClientMessage(playerid, 0xEF4444FF, "[POLISI] Khusus Polisi/SAPD."), true;
        new tid = strval(params);
        if (!IsPlayerConnected(tid)) return SendClientMessage(playerid, 0xEF4444FF, "[POLISI] Gunakan: /confiscate [id]"), true;
        ResetPlayerWeapons(tid);
        pHasIllegalItem[tid] = false;
        SendClientMessage(tid, 0xEF4444FF, "[POLISI] Senjata & barang ilegalmu telah disita petugas!");
        SendClientMessage(playerid, 0x22C55EFF, "[POLISI] Penyitaan berhasil dilakukan.");
        return true;
    }
    if (!strcmp(cmd, "/record", true))
    {
        if (PlayerData[playerid][pFaction] != FACTION_POLICE && PlayerData[playerid][pAdminLevel] < STAFF_HELPER)
            return SendClientMessage(playerid, 0xEF4444FF, "[POLISI] Khusus Polisi/Staff."), true;
        new tid = strlen(params) ? strval(params) : playerid;
        if (!IsPlayerConnected(tid) || PlayerData[tid][pDbId] <= 0)
            return SendClientMessage(playerid, 0xEF4444FF, "[POLISI] ID tidak valid."), true;
        new q[160];
        mysql_format(gDB, q, sizeof(q),
            "SELECT `officer_name`,`charge`,`fine_amount`,`jail_sec` FROM `criminal_records` WHERE `account_id`=%d ORDER BY `id` DESC LIMIT 6",
            PlayerData[tid][pDbId]);
        mysql_tquery(gDB, q, "OnCriminalRecordsLoaded", "i", playerid);
        return true;
    }

    // --- SIM & DOKUMEN RP ---
    if (!strcmp(cmd, "/sim", true))
    {
        new active = (pHasSim[playerid] && pSimExpireTs[playerid] > gettime());
        new msg[128];
        if (active)
        {
            new daysLeft = (pSimExpireTs[playerid] - gettime()) / 86400;
            format(msg, sizeof(msg), "[SIM] SIM A/C Aktif! Sisa masa berlaku: %d hari.", daysLeft);
        }
        else format(msg, sizeof(msg), "[SIM] Kamu belum punya SIM aktif atau sudah kadaluarsa. Minta penerbitan di Polisi.");
        SendClientMessage(playerid, active ? 0x22C55EFF : 0xF59E0BFF, msg);
        return true;
    }
    if (!strcmp(cmd, "/givesim", true))
    {
        if (PlayerData[playerid][pFaction] != FACTION_POLICE && PlayerData[playerid][pAdminLevel] < STAFF_ADMIN)
            return SendClientMessage(playerid, 0xEF4444FF, "[SIM] Khusus Polisi/Admin."), true;
        new tid = strval(params);
        if (!IsPlayerConnected(tid)) return SendClientMessage(playerid, 0xEF4444FF, "[SIM] Gunakan: /givesim [id]"), true;
        pHasSim[tid] = true;
        pSimExpireTs[tid] = gettime() + (30 * 86400); // berlaku 30 hari
        SaveExtendedAccountFields(tid);
        SendClientMessage(tid, 0x22C55EFF, "[SIM] SIM A/C diterbitkan oleh Kepolisian (berlaku 30 hari).");
        SendClientMessage(playerid, 0x22C55EFF, "[SIM] SIM berhasil diterbitkan.");
        return true;
    }
    if (!strcmp(cmd, "/revokesim", true))
    {
        if (PlayerData[playerid][pFaction] != FACTION_POLICE) return SendClientMessage(playerid, 0xEF4444FF, "[SIM] Khusus Polisi."), true;
        new tid = strval(params);
        if (!IsPlayerConnected(tid)) return SendClientMessage(playerid, 0xEF4444FF, "[SIM] Gunakan: /revokesim [id]"), true;
        pHasSim[tid] = false;
        pSimExpireTs[tid] = 0;
        SaveExtendedAccountFields(tid);
        SendClientMessage(tid, 0xEF4444FF, "[SIM] SIM kamu telah DICABUT oleh Kepolisian!");
        SendClientMessage(playerid, 0x22C55EFF, "[SIM] SIM tersangka berhasil dicabut.");
        return true;
    }

    // --- PERAMPOKAN TERSTRUKTUR ---
    if (!strcmp(cmd, "/rob", true))
    {
        if (pRobSpotIdx[playerid] != -1) return SendClientMessage(playerid, 0xEF4444FF, "[ROB] Kamu sedang menjalankan perampokan!"), true;
        new copCount = CountOnlineFaction(FACTION_POLICE);
        if (copCount < MIN_POLICE_FOR_ROB && PlayerData[playerid][pAdminLevel] < STAFF_OWNER)
            return SendClientMessage(playerid, 0xEF4444FF, "[ROB] Minimal harus ada 1 Polisi online untuk merampok."), true;

        new Float:px, Float:py, Float:pz, spot = -1;
        GetPlayerPos(playerid, px, py, pz);
        for (new i = 0; i < MAX_ROB_SPOTS; i++)
        {
            if (VectorSize(px - gRobSpots[i][rsX], py - gRobSpots[i][rsY], pz - gRobSpots[i][rsZ]) <= 8.0)
            {
                spot = i;
                break;
            }
        }
        if (spot == -1) return SendClientMessage(playerid, 0xEF4444FF, "[ROB] Kamu harus dekat kasir Toko 24/7 atau Brankas Bank Pusat!"), true;
        if (gettime() < gRobCooldownEnd[spot]) return SendClientMessage(playerid, 0xEF4444FF, "[ROB] Lokasi ini baru saja dirampok. Tunggu cooldown."), true;

        pRobSpotIdx[playerid] = spot;
        pRobSecLeft[playerid] = ROB_DURATION_SEC;
        new msg[160];
        format(msg, sizeof(msg), "[ALARM PERAMPOKAN] %s sedang dirampok! Segera kirim unit kepolisian!", gRobSpots[spot][rsName]);
        NotifyFactionPush(FACTION_POLICE, "ALARM 110", msg);
        format(msg, sizeof(msg), "[ROB] Perampokan %s dimulai! Bertahan %d detik di area.", gRobSpots[spot][rsName], ROB_DURATION_SEC);
        SendClientMessage(playerid, 0xFACC15FF, msg);
        return true;
    }

    // --- PASAR GELAP ---
    if (!strcmp(cmd, "/blackmarket", true))
    {
        if (!IsPlayerInRedZone(playerid))
            return SendClientMessage(playerid, 0xEF4444FF, "[PASAR GELAP] Hanya dapat diakses di Red Zone (Pasar Gelap East Beach / Ocean Docks)!"), true;
        new cost = 150000;
        if (PlayerData[playerid][pMoney] < cost)
            return SendClientMessage(playerid, 0xEF4444FF, "[PASAR GELAP] Uang tunai tidak cukup (Rp 150.000 untuk Paket Selundupan)."), true;
        PlayerData[playerid][pMoney] -= cost;
        ResetPlayerMoney(playerid);
        GivePlayerMoney(playerid, PlayerData[playerid][pMoney]);
        pHasIllegalItem[playerid] = true;
        GivePlayerWeapon(playerid, WEAPON:24, 35); // Desert Eagle
        LogTransaction(playerid, "blackmarket", "cash", -cost, PlayerData[playerid][pMoney], "Paket ilegal pasar gelap");
        SendClientMessage(playerid, 0xA855F7FF, "[PASAR GELAP] Paket ilegal diterima! Hati-hati razia & penyitaan polisi (/confiscate).");
        return true;
    }
    return false;
}

public OnPlayerRpSecondTick()
{
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (!IsPlayerConnected(i) || !PlayerData[i][pLoggedIn]) continue;

        // 1. Downed / EMS countdown + GameText
        if (pDowned[i] && pDownedSec[i] > 0)
        {
            pDownedSec[i]--;
            new dgt[96];
            format(dgt, sizeof(dgt), "~r~PINGSAN / KRITIS~n~~w~Tunggu %d dtk atau /ems", pDownedSec[i]);
            GameTextForPlayer(i, dgt, 1200, 3);
            if (pDownedSec[i] == 0) RespawnAtHospital(i);
        }
        // 1b. Bleeding tick every 6 seconds when not downed
        else if (!pDowned[i] && IsPlayerBleeding(i) && (gettime() % 6 == 0))
        {
            new Float:bhp;
            GetPlayerHealth(i, bhp);
            if (bhp > 18.0) SetPlayerHealth(i, bhp - 2.0);
            else PutPlayerInDownedState(i);
        }

        // 2. Jail countdown
        if (pMutedSec[i] > 0) pMutedSec[i]--;
        if (pJailSec[i] > 0)
        {
            pJailSec[i]--;
            if (pJailSec[i] == 0)
            {
                SetPlayerInterior(i, 0);
                SetPlayerPos(i, 1554.0, -1675.0, 16.2);
                SendClientMessage(i, 0x22C55EFF, "[PENJARA] Masa tahananmu selesai. Jaga perilaku!");
                SaveExtendedAccountFields(i);
            }
        }

        // 3. Robbery countdown
        if (pRobSpotIdx[i] != -1)
        {
            new spot = pRobSpotIdx[i];
            new Float:px, Float:py, Float:pz;
            GetPlayerPos(i, px, py, pz);
            if (VectorSize(px - gRobSpots[spot][rsX], py - gRobSpots[spot][rsY], pz - gRobSpots[spot][rsZ]) > 14.0)
            {
                pRobSpotIdx[i] = -1;
                pRobSecLeft[i] = 0;
                SendClientMessage(i, 0xEF4444FF, "[ROB] Kamu meninggalkan lokasi — perampokan gagal!");
            }
            else
            {
                pRobSecLeft[i]--;
                if (pRobSecLeft[i] <= 0)
                {
                    new rew = gRobSpots[spot][rsMinReward] + random(gRobSpots[spot][rsMaxReward] - gRobSpots[spot][rsMinReward]);
                    PlayerData[i][pMoney] += rew;
                    ResetPlayerMoney(i);
                    GivePlayerMoney(i, PlayerData[i][pMoney]);
                    LogTransaction(i, "robbery", "cash", rew, PlayerData[i][pMoney], gRobSpots[spot][rsName]);
                    gRobCooldownEnd[spot] = gettime() + gRobSpots[spot][rsCooldownSec];
                    pRobSpotIdx[i] = -1;
                    new msg[128];
                    format(msg, sizeof(msg), "[ROB] Sukses merampok %s! Hasil: Rp %d.", gRobSpots[spot][rsName], rew);
                    SendClientMessage(i, 0x22C55EFF, msg);
                }
            }
        }

        // 3b. Live Gojek ShareLoc auto-update every 3 seconds when picking up passenger
        if (pTaxiTargetPassenger[i] != -1 && (gettime() % 3 == 0))
        {
            new pax = pTaxiTargetPassenger[i];
            if (IsPlayerConnected(pax) && pTaxiOrdering[pax] && pTaxiDriver[pax] == i)
            {
                new Float:tx, Float:ty, Float:tz, pName[MAX_PLAYER_NAME], slbl[48];
                GetPlayerPos(pax, tx, ty, tz);
                pTaxiOrderX[pax] = tx; pTaxiOrderY[pax] = ty; pTaxiOrderZ[pax] = tz;
                GetPlayerName(pax, pName, sizeof(pName));
                format(slbl, sizeof(slbl), "Jemput %s", pName);
                SetPlayerCheckpoint(i, tx, ty, tz, 6.0);
                SyncPlayerGpsCef(i, true, tx, ty, tz, slbl);
                SyncTaxiStateCef(i);
            }
        }

        // 4. Vehicle fuel consumption (only while driving)
        if (GetPlayerState(i) == PLAYER_STATE_DRIVER)
        {
            new vid = GetPlayerVehicleID(i);
            if (vid > 0 && vid < MAX_VEHICLES && gVehFuel[vid] > 0)
            {
                new Float:vx, Float:vy, Float:vz;
                GetVehicleVelocity(vid, vx, vy, vz);
                if (VectorSize(vx, vy, vz) > 0.08 && (gettime() % 10 == 0))
                {
                    gVehFuel[vid]--;
                    if (gVehFuel[vid] == 0)
                    {
                        new eng, lgt, alm, drs, bon, bot, obj;
                        GetVehicleParamsEx(vid, eng, lgt, alm, drs, bon, bot, obj);
                        SetVehicleParamsEx(vid, VEHICLE_PARAMS_OFF, lgt, alm, drs, bon, bot, obj);
                        SendClientMessage(i, 0xEF4444FF, "[BENSIN] Bensin habis! Isi di SPBU (/refuel) atau panggil Derek/Bengkel (/bengkel).");
                    }
                }
            }
        }
    }
    return 1;
}
