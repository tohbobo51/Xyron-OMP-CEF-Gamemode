// =====================================================================
// Xyron Roleplay — Owned Vehicles, Dealer, Fuel/SPBU, Insurance & Workshop
// =====================================================================

stock InitVehicleFuelDefaults()
{
    for (new v = 0; v < MAX_VEHICLES; v++)
    {
        gVehFuel[v] = 100;
        gVehOwnerDbId[v] = 0;
        gVehDbId[v] = 0;
        gVehInsured[v] = 1;
    }
}

public OnOwnedVehLoaded(playerid)
{
    if (!IsPlayerConnected(playerid) || cache_num_rows() <= 0) return 1;
    new dbId, model, c1, c2, fuel, insured;
    new Float:px, Float:py, Float:pz, Float:pa;
    cache_get_value_name_int(0, "id", dbId);
    cache_get_value_name_int(0, "model", model);
    cache_get_value_name_int(0, "color1", c1);
    cache_get_value_name_int(0, "color2", c2);
    cache_get_value_name_int(0, "fuel", fuel);
    cache_get_value_name_int(0, "insured", insured);
    cache_get_value_name_float(0, "pos_x", px);
    cache_get_value_name_float(0, "pos_y", py);
    cache_get_value_name_float(0, "pos_z", pz);
    cache_get_value_name_float(0, "pos_a", pa);

    if (pOwnedVehHandle[playerid] != INVALID_VEHICLE_ID)
    {
        DestroyVehicle(pOwnedVehHandle[playerid]);
    }
    new vid = CreateVehicle(model, px, py, pz, pa, c1, c2, -1);
    if (vid != INVALID_VEHICLE_ID)
    {
        pOwnedVehHandle[playerid] = vid;
        pOwnedVehDbId[playerid] = dbId;
        pOwnedVehModel[playerid] = model;
        gVehDbId[vid] = dbId;
        gVehOwnerDbId[vid] = PlayerData[playerid][pDbId];
        gVehFuel[vid] = fuel;
        gVehColor1[vid] = c1;
        gVehColor2[vid] = c2;
        gVehInsured[vid] = insured;
    }
    return 1;
}

stock bool:HandleVehicleRpCommands(playerid, const cmd[], const params[])
{
    if (!strcmp(cmd, "/dealership", true))
    {
        SendClientMessage(playerid, 0x38BDF8FF, "=== Dealer Kendaraan Xyron ===");
        new msg[128];
        for (new i = 0; i < sizeof(gDealerCars); i++)
        {
            format(msg, sizeof(msg), "%d. %s (Model %d) — Rp %d", i + 1, gDealerCars[i][dcName], gDealerCars[i][dcModel], gDealerCars[i][dcPrice]);
            SendClientMessage(playerid, 0xFFFFFFFF, msg);
        }
        SendClientMessage(playerid, 0xFACC15FF, "Gunakan: /buyveh [nomor 1-8]");
        return true;
    }
    if (!strcmp(cmd, "/buyveh", true))
    {
        new idx = strval(params) - 1;
        if (idx < 0 || idx >= sizeof(gDealerCars))
            return SendClientMessage(playerid, 0xEF4444FF, "[DEALER] Pilih nomor kendaraan 1-8 (lihat /dealership)."), true;
        new price = gDealerCars[idx][dcPrice];
        if (PlayerData[playerid][pBank] < price)
            return SendClientMessage(playerid, 0xEF4444FF, "[DEALER] Saldo bank tidak mencukupi!"), true;

        PlayerData[playerid][pBank] -= price;
        LogTransaction(playerid, "buy_vehicle", "bank", -price, PlayerData[playerid][pBank], gDealerCars[idx][dcName]);
        SendBankAutoSms(playerid, "Pembelian kendaraan di Dealer Xyron berhasil.");

        new Float:px, Float:py, Float:pz, Float:pa;
        GetPlayerPos(playerid, px, py, pz);
        GetPlayerFacingAngle(playerid, pa);

        if (gDB != MYSQL_INVALID_HANDLE && mysql_errno(gDB) == 0 && PlayerData[playerid][pDbId] > 0)
        {
            new q[256];
            mysql_format(gDB, q, sizeof(q),
                "INSERT INTO `player_vehicles` (`account_id`,`model`,`color1`,`color2`,`fuel`,`insured`,`pos_x`,`pos_y`,`pos_z`,`pos_a`) VALUES (%d,%d,1,1,100,1,%f,%f,%f,%f)",
                PlayerData[playerid][pDbId], gDealerCars[idx][dcModel], px + 2.5, py, pz, pa);
            mysql_tquery(gDB, q);
        }
        new vid = CreateVehicle(gDealerCars[idx][dcModel], px + 2.5, py, pz, pa, 1, 1, -1);
        if (vid != INVALID_VEHICLE_ID)
        {
            pOwnedVehHandle[playerid] = vid;
            pOwnedVehModel[playerid] = gDealerCars[idx][dcModel];
            gVehOwnerDbId[vid] = PlayerData[playerid][pDbId];
            gVehFuel[vid] = 100;
            gVehInsured[vid] = 1;
        }
        SendClientMessage(playerid, 0x22C55EFF, "[DEALER] Selamat! Kendaraan baru tersimpan & aktif dengan asuransi.");
        return true;
    }
    if (!strcmp(cmd, "/myveh", true))
    {
        new vid = pOwnedVehHandle[playerid];
        if (vid == INVALID_VEHICLE_ID)
            return SendClientMessage(playerid, 0xF59E0BFF, "[KENDARAAN] Kamu belum memiliki kendaraan pribadi (/dealership)."), true;
        new msg[128];
        format(msg, sizeof(msg), "[KENDARAAN] Model %d | Bensin: %d%% | Asuransi: %s",
            pOwnedVehModel[playerid], gVehFuel[vid], gVehInsured[vid] ? "Aktif" : "Habis");
        SendClientMessage(playerid, 0x38BDF8FF, msg);
        return true;
    }
    if (!strcmp(cmd, "/claimveh", true))
    {
        new vid = pOwnedVehHandle[playerid];
        if (vid == INVALID_VEHICLE_ID) return SendClientMessage(playerid, 0xEF4444FF, "[ASURANSI] Tidak ada kendaraan untuk diklaim."), true;
        new fee = 50000;
        if (PlayerData[playerid][pBank] < fee) return SendClientMessage(playerid, 0xEF4444FF, "[ASURANSI] Biaya klaim Rp 50.000 di bank kurang."), true;
        PlayerData[playerid][pBank] -= fee;
        LogTransaction(playerid, "insurance_claim", "bank", -fee, PlayerData[playerid][pBank], "Klaim asuransi kendaraan");
        new Float:px, Float:py, Float:pz, Float:pa;
        GetPlayerPos(playerid, px, py, pz);
        GetPlayerFacingAngle(playerid, pa);
        SetVehiclePos(vid, px + 3.0, py, pz);
        SetVehicleZAngle(vid, pa);
        RepairVehicle(vid);
        gVehFuel[vid] = 100;
        SendClientMessage(playerid, 0x22C55EFF, "[ASURANSI] Klaim berhasil! Kendaraan dikirim ke posisimu.");
        return true;
    }
    if (!strcmp(cmd, "/refuel", true))
    {
        if (!IsPlayerInAnyVehicle(playerid)) return SendClientMessage(playerid, 0xEF4444FF, "[SPBU] Harus di dalam kendaraan."), true;
        new Float:px, Float:py, Float:pz, near = 0;
        GetPlayerPos(playerid, px, py, pz);
        for (new i = 0; i < sizeof(gSpbuSpots); i++)
        {
            if (VectorSize(px - gSpbuSpots[i][spX], py - gSpbuSpots[i][spY], pz - gSpbuSpots[i][spZ]) <= 18.0)
            {
                near = 1;
                break;
            }
        }
        if (!near) return SendClientMessage(playerid, 0xEF4444FF, "[SPBU] Mendekatlah ke SPBU terdekat!"), true;
        new vid = GetPlayerVehicleID(playerid);
        new need = 100 - gVehFuel[vid];
        if (need <= 0) return SendClientMessage(playerid, 0x22C55EFF, "[SPBU] Tangki bensin sudah penuh."), true;
        new cost = need * 350;
        if (PlayerData[playerid][pMoney] < cost) return SendClientMessage(playerid, 0xEF4444FF, "[SPBU] Uang tunai tidak cukup untuk isi penuh."), true;
        PlayerData[playerid][pMoney] -= cost;
        ResetPlayerMoney(playerid);
        GivePlayerMoney(playerid, PlayerData[playerid][pMoney]);
        gVehFuel[vid] = 100;
        LogTransaction(playerid, "refuel", "cash", -cost, PlayerData[playerid][pMoney], "Isi bensin SPBU");
        SendClientMessage(playerid, 0x22C55EFF, "[SPBU] Bensin diisi penuh 100%!");
        return true;
    }
    if (!strcmp(cmd, "/bengkel", true))
    {
        new name[MAX_PLAYER_NAME], Float:x, Float:y, Float:z, msg[160];
        GetPlayerName(playerid, name, sizeof(name));
        GetPlayerPos(playerid, x, y, z);
        format(msg, sizeof(msg), "[BENGKEL 120] %s (ID %d) memanggil derek/mekanik! (%.0f, %.0f)", name, playerid, x, y);
        NotifyFactionPush(FACTION_PEDAGANG, "Panggilan Bengkel 120", msg);
        SendClientMessage(playerid, 0x22C55EFF, "[BENGKEL] Panggilan derek/mekanik 120 terkirim!");
        return true;
    }
    if (!strcmp(cmd, "/paint", true))
    {
        if (!IsPlayerInAnyVehicle(playerid)) return SendClientMessage(playerid, 0xEF4444FF, "[BENGKEL] Masuk ke kendaraan terlebih dahulu."), true;
        new c1, c2Str[16];
        sscanf_two_int_str(params, c1, c2Str, sizeof(c2Str));
        new c2 = strlen(c2Str) ? strval(c2Str) : c1;
        new vid = GetPlayerVehicleID(playerid);
        ChangeVehicleColours(vid, c1, c2);
        gVehColor1[vid] = c1;
        gVehColor2[vid] = c2;
        SendClientMessage(playerid, 0x22C55EFF, "[BENGKEL] Warna cat kendaraan berhasil diganti!");
        return true;
    }
    if (!strcmp(cmd, "/fixtire", true))
    {
        if (!IsPlayerInAnyVehicle(playerid)) return SendClientMessage(playerid, 0xEF4444FF, "[BENGKEL] Masuk ke kendaraan terlebih dahulu."), true;
        new vid = GetPlayerVehicleID(playerid);
        new VEHICLE_PANEL_STATUS:panels, VEHICLE_DOOR_STATUS:doors, VEHICLE_LIGHT_STATUS:lights, VEHICLE_TYRE_STATUS:tires;
        GetVehicleDamageStatus(vid, panels, doors, lights, tires);
        UpdateVehicleDamageStatus(vid, panels, doors, lights, VEHICLE_TYRE_STATUS:0);
        SendClientMessage(playerid, 0x22C55EFF, "[BENGKEL] Semua ban kempes berhasil ditambal!");
        return true;
    }
    return false;
}
