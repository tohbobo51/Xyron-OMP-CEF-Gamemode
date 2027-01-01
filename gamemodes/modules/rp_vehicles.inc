// =====================================================================
// Xyron Roleplay — Owned Vehicles, Dealer, Fuel/SPBU, Workshop,
// Dynamic Garkot (Garasi Kota) & Sistem Asuransi (ported from CopyGM/newgm)
// =====================================================================

// ---- Dynamic Garkot State ----
enum eDynamicGarkot {
    bool:gkActive,
    gkDbId,
    gkName[48],
    Float:gkX,
    Float:gkY,
    Float:gkZ,
    Float:gkSpawnX,
    Float:gkSpawnY,
    Float:gkSpawnZ,
    Float:gkSpawnA,
    gkVw,
    gkInt,
    gkCapacity,
    gkPickupId,
    gkSpawnObjId,
    Text3D:gkLabel
};

new gGarkots[MAX_GARKOT][eDynamicGarkot];
new gInsurancePickups[sizeof(gInsuranceSpots)];
new Text3D:gInsuranceLabels[sizeof(gInsuranceSpots)];

// ---- Extended per-vehicle runtime state ----
new gVehPlate[MAX_VEHICLES][VEHICLE_PLATE_LEN];
new Float:gVehHealth[MAX_VEHICLES];
new Float:gVehMileage[MAX_VEHICLES];
new gVehLocked[MAX_VEHICLES];
new gVehStored[MAX_VEHICLES];
new gVehGarkotId[MAX_VEHICLES];
new gVehInInsurance[MAX_VEHICLES];
new gVehInsuClaims[MAX_VEHICLES];
new gVehImpounded[MAX_VEHICLES];

// ---- Per-player multi-vehicle cache (up to MAX_VEH_PER_PLAYER) ----
enum ePlayerVehSlot {
    bool:pvExists,
    pvDbId,
    pvModel,
    pvColor1,
    pvColor2,
    pvFuel,
    Float:pvHealth,
    Float:pvMileage,
    pvPlate[VEHICLE_PLATE_LEN],
    pvLocked,
    pvStored,
    pvGarkotId,
    pvInsured,
    pvInInsurance,
    pvInsuClaims,
    pvInsuReadyTs,
    pvImpounded,
    Float:pvPosX,
    Float:pvPosY,
    Float:pvPosZ,
    Float:pvPosA,
    pvVehId
};

new gPlayerVeh[MAX_PLAYERS][MAX_VEH_PER_PLAYER][ePlayerVehSlot];
new pSelectedVehSlot[MAX_PLAYERS];
new pActiveGarkotSlot[MAX_PLAYERS];
new pActiveInsuranceIdx[MAX_PLAYERS];
new pGarkotTakeMap[MAX_PLAYERS][MAX_VEH_PER_PLAYER];
new pGarkotTakeCount[MAX_PLAYERS];
new pInsuDlgMap[MAX_PLAYERS][MAX_VEH_PER_PLAYER];
new pInsuDlgCount[MAX_PLAYERS];

// =====================================================================
// Helpers
// =====================================================================
stock GetVehicleModelLabel(model, out[], outSize)
{
    switch (model)
    {
        case 400: format(out, outSize, "Landstalker");
        case 402: format(out, outSize, "Buffalo");
        case 411: format(out, outSize, "Infernus");
        case 415: format(out, outSize, "Cheetah");
        case 420: format(out, outSize, "Premier Taxi");
        case 429: format(out, outSize, "Banshee");
        case 451: format(out, outSize, "Turismo");
        case 461: format(out, outSize, "PCJ-600");
        case 468: format(out, outSize, "Sanchez");
        case 482: format(out, outSize, "Burrito");
        case 487: format(out, outSize, "Maverick");
        case 522: format(out, outSize, "NRG-500");
        case 541: format(out, outSize, "Bullet");
        case 560: format(out, outSize, "Sultan RS");
        case 562: format(out, outSize, "Elegy");
        case 587: format(out, outSize, "Euros");
        case 603: format(out, outSize, "Phoenix");
        default: format(out, outSize, "Model %d", model);
    }
}

stock GenerateRandomPlate(out[], outSize)
{
    format(out, outSize, "B %d %c%c", 1000 + random(8999), 'A' + random(26), 'A' + random(26));
}

stock InitVehicleFuelDefaults()
{
    for (new v = 0; v < MAX_VEHICLES; v++)
    {
        gVehFuel[v] = 100;
        gVehOwnerDbId[v] = 0;
        gVehDbId[v] = 0;
        gVehInsured[v] = 1;
        gVehHealth[v] = 1000.0;
        gVehMileage[v] = 0.0;
        gVehLocked[v] = 0;
        gVehStored[v] = 0;
        gVehGarkotId[v] = 0;
        gVehInInsurance[v] = 0;
        gVehInsuClaims[v] = 3;
        gVehImpounded[v] = 0;
        format(gVehPlate[v], VEHICLE_PLATE_LEN, "XYRON");
    }
}

stock ResetPlayerVehCache(playerid)
{
    for (new s = 0; s < MAX_VEH_PER_PLAYER; s++)
    {
        gPlayerVeh[playerid][s][pvExists] = false;
        gPlayerVeh[playerid][s][pvDbId] = 0;
        gPlayerVeh[playerid][s][pvVehId] = INVALID_VEHICLE_ID;
        gPlayerVeh[playerid][s][pvStored] = 0;
        gPlayerVeh[playerid][s][pvInInsurance] = 0;
        gPlayerVeh[playerid][s][pvGarkotId] = 0;
        gPlayerVeh[playerid][s][pvImpounded] = 0;
    }
    pSelectedVehSlot[playerid] = -1;
    pActiveGarkotSlot[playerid] = -1;
    pActiveInsuranceIdx[playerid] = -1;
    pGarkotTakeCount[playerid] = 0;
    pInsuDlgCount[playerid] = 0;
}

stock FindPlayerVehSlotByVid(playerid, vid)
{
    if (vid == INVALID_VEHICLE_ID || vid <= 0) return -1;
    for (new s = 0; s < MAX_VEH_PER_PLAYER; s++)
    {
        if (gPlayerVeh[playerid][s][pvExists] && gPlayerVeh[playerid][s][pvVehId] == vid)
            return s;
    }
    return -1;
}

stock FindOwnerOnlineByDbId(ownerDbId)
{
    if (ownerDbId <= 0) return INVALID_PLAYER_ID;
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (IsPlayerConnected(i) && PlayerData[i][pLoggedIn] && PlayerData[i][pDbId] == ownerDbId)
            return i;
    }
    return INVALID_PLAYER_ID;
}

stock FindFreePlayerVehSlot(playerid)
{
    for (new s = 0; s < MAX_VEH_PER_PLAYER; s++)
    {
        if (!gPlayerVeh[playerid][s][pvExists]) return s;
    }
    return -1;
}

stock FindGarkotSlotByDbId(dbId)
{
    if (dbId <= 0) return -1;
    for (new i = 0; i < MAX_GARKOT; i++)
    {
        if (gGarkots[i][gkActive] && gGarkots[i][gkDbId] == dbId)
            return i;
    }
    return -1;
}

stock FindNearestGarkot(playerid, Float:maxDist = 6.0)
{
    new Float:px, Float:py, Float:pz, best = -1;
    new Float:bestDist = maxDist;
    GetPlayerPos(playerid, px, py, pz);
    for (new i = 0; i < MAX_GARKOT; i++)
    {
        if (!gGarkots[i][gkActive]) continue;
        new Float:d = VectorSize(px - gGarkots[i][gkX], py - gGarkots[i][gkY], pz - gGarkots[i][gkZ]);
        if (d <= bestDist)
        {
            bestDist = d;
            best = i;
        }
    }
    return best;
}

stock FindNearestInsuranceSpot(playerid, Float:maxDist = 4.5)
{
    new Float:px, Float:py, Float:pz;
    GetPlayerPos(playerid, px, py, pz);
    for (new i = 0; i < sizeof(gInsuranceSpots); i++)
    {
        if (VectorSize(px - gInsuranceSpots[i][inX], py - gInsuranceSpots[i][inY], pz - gInsuranceSpots[i][inZ]) <= maxDist)
            return i;
    }
    return -1;
}

stock UpdateGarkotLabel(slot)
{
    if (slot < 0 || slot >= MAX_GARKOT || !gGarkots[slot][gkActive]) return;
    if (gGarkots[slot][gkLabel] != Text3D:INVALID_3DTEXT_ID)
    {
        Delete3DTextLabel(gGarkots[slot][gkLabel]);
        gGarkots[slot][gkLabel] = Text3D:INVALID_3DTEXT_ID;
    }
    new lbl[160];
    format(lbl, sizeof(lbl),
        "{38BDF8}[GARKOT #%d - %s]\n{FFFFFF}Kapasitas: %d Slot\n{FACC15}Klakson (H) / Y: Simpan  |  Y (Jalan): Ambil",
        gGarkots[slot][gkDbId] > 0 ? gGarkots[slot][gkDbId] : (slot + 1),
        gGarkots[slot][gkName],
        gGarkots[slot][gkCapacity]);
    gGarkots[slot][gkLabel] = Create3DTextLabel(
        lbl, 0xFFFFFFFF,
        gGarkots[slot][gkX], gGarkots[slot][gkY], gGarkots[slot][gkZ] + 0.85,
        18.0, gGarkots[slot][gkVw], false);
}

stock CreateGarkotEntry(dbId, const name[], Float:x, Float:y, Float:z, Float:sx, Float:sy, Float:sz, Float:sa, vw, interior, capacity)
{
    new slot = -1;
    for (new i = 0; i < MAX_GARKOT; i++)
    {
        if (!gGarkots[i][gkActive]) { slot = i; break; }
    }
    if (slot == -1) return -1;
    gGarkots[slot][gkActive] = true;
    gGarkots[slot][gkDbId] = dbId;
    format(gGarkots[slot][gkName], 48, "%s", name);
    gGarkots[slot][gkX] = x;
    gGarkots[slot][gkY] = y;
    gGarkots[slot][gkZ] = z;
    gGarkots[slot][gkSpawnX] = sx;
    gGarkots[slot][gkSpawnY] = sy;
    gGarkots[slot][gkSpawnZ] = sz;
    gGarkots[slot][gkSpawnA] = sa;
    gGarkots[slot][gkVw] = vw;
    gGarkots[slot][gkInt] = interior;
    gGarkots[slot][gkCapacity] = (capacity > 0) ? capacity : 50;
    gGarkots[slot][gkPickupId] = CreateColorCircle(x, y, z, MARKER_COLOR_GREEN);
    gGarkots[slot][gkSpawnObjId] = CreateColorCircle(sx, sy, sz, MARKER_COLOR_RED);
    gGarkots[slot][gkLabel] = Text3D:INVALID_3DTEXT_ID;
    UpdateGarkotLabel(slot);
    return slot;
}

stock SeedDefaultGarkots()
{
    CreateGarkotEntry(1, "Garkot Pershing Square",  1528.8, -1678.0, 13.4, 1536.0, -1678.0, 13.4, 270.0, 0, 0, 50);
    CreateGarkotEntry(2, "Garkot Bandara LSIA",     1696.0, -2251.5, 13.5, 1703.0, -2245.0, 13.5,   0.0, 0, 0, 50);
    CreateGarkotEntry(3, "Garkot Santa Maria",       367.5, -2038.5,  7.8,  374.0, -2035.0,  7.8,  90.0, 0, 0, 50);
}

public InitGarkotSystem()
{
    for (new i = 0; i < MAX_GARKOT; i++)
    {
        gGarkots[i][gkActive] = false;
        gGarkots[i][gkDbId] = 0;
        gGarkots[i][gkPickupId] = INVALID_OBJECT_ID;
        gGarkots[i][gkSpawnObjId] = INVALID_OBJECT_ID;
        gGarkots[i][gkLabel] = Text3D:INVALID_3DTEXT_ID;
    }
    return 1;
}

public InitInsuranceSpots()
{
    for (new i = 0; i < sizeof(gInsuranceSpots); i++)
    {
        gInsurancePickups[i] = CreateColorCircle(gInsuranceSpots[i][inX], gInsuranceSpots[i][inY], gInsuranceSpots[i][inZ], MARKER_COLOR_GREEN);
        new lbl[140];
        format(lbl, sizeof(lbl),
            "{22C55E}[KANTOR ASURANSI]\n{FFFFFF}%s\n{FACC15}Tekan Y untuk Klaim / Beli Slot Asuransi",
            gInsuranceSpots[i][inName]);
        gInsuranceLabels[i] = Create3DTextLabel(
            lbl, 0xFFFFFFFF,
            gInsuranceSpots[i][inX], gInsuranceSpots[i][inY], gInsuranceSpots[i][inZ] + 0.85,
            18.0, 0, false);
    }
    return 1;
}

public LoadDynamicGarkot()
{
    if (gDB != MYSQL_INVALID_HANDLE && mysql_errno(gDB) == 0)
    {
        mysql_tquery(gDB,
            "SELECT `id`,`name`,`x`,`y`,`z`,`spawn_x`,`spawn_y`,`spawn_z`,`spawn_a`,`vw`,`interior`,`capacity` FROM `dynamic_garkot` ORDER BY `id` ASC LIMIT 30",
            "OnGarkotLoaded");
    }
    else
    {
        SeedDefaultGarkots();
    }
    return 1;
}

public OnGarkotLoaded()
{
    new rows = cache_num_rows();
    if (rows <= 0)
    {
        SeedDefaultGarkots();
        if (gDB != MYSQL_INVALID_HANDLE && mysql_errno(gDB) == 0)
        {
            mysql_tquery(gDB,
                "INSERT INTO `dynamic_garkot` (`id`,`name`,`x`,`y`,`z`,`spawn_x`,`spawn_y`,`spawn_z`,`spawn_a`,`vw`,`interior`,`capacity`) VALUES (1,'Garkot Pershing Square',1528.8,-1678.0,13.4,1536.0,-1678.0,13.4,270.0,0,0,50),(2,'Garkot Bandara LSIA',1696.0,-2251.5,13.5,1703.0,-2245.0,13.5,0.0,0,0,50),(3,'Garkot Santa Maria',367.5,-2038.5,7.8,374.0,-2035.0,7.8,90.0,0,0,50) ON DUPLICATE KEY UPDATE `name`=VALUES(`name`);");
        }
        printf("[GARKOT] Seed 3 dynamic garkot default.");
        return 1;
    }
    for (new i = 0; i < rows && i < MAX_GARKOT; i++)
    {
        new dbId, name[48], Float:x, Float:y, Float:z, Float:sx, Float:sy, Float:sz, Float:sa, vw, interior, cap;
        cache_get_value_name_int(i, "id", dbId);
        cache_get_value_name(i, "name", name, sizeof(name));
        cache_get_value_name_float(i, "x", x);
        cache_get_value_name_float(i, "y", y);
        cache_get_value_name_float(i, "z", z);
        cache_get_value_name_float(i, "spawn_x", sx);
        cache_get_value_name_float(i, "spawn_y", sy);
        cache_get_value_name_float(i, "spawn_z", sz);
        cache_get_value_name_float(i, "spawn_a", sa);
        cache_get_value_name_int(i, "vw", vw);
        cache_get_value_name_int(i, "interior", interior);
        cache_get_value_name_int(i, "capacity", cap);
        CreateGarkotEntry(dbId, name, x, y, z, sx, sy, sz, sa, vw, interior, cap);
    }
    printf("[GARKOT] Loaded %d dynamic garkot dari MySQL.", rows);
    return 1;
}

public OnGarkotInserted(slot)
{
    if (slot < 0 || slot >= MAX_GARKOT || !gGarkots[slot][gkActive]) return 1;
    gGarkots[slot][gkDbId] = cache_insert_id();
    UpdateGarkotLabel(slot);
    return 1;
}

// =====================================================================
// Vehicle Spawn / Save / Sync
// =====================================================================
stock SpawnPlayerVehSlot(playerid, slot, Float:overrideX = 0.0, Float:overrideY = 0.0, Float:overrideZ = 0.0, Float:overrideA = 0.0, bool:useOverride = false)
{
    if (slot < 0 || slot >= MAX_VEH_PER_PLAYER || !gPlayerVeh[playerid][slot][pvExists]) return INVALID_VEHICLE_ID;
    if (gPlayerVeh[playerid][slot][pvVehId] != INVALID_VEHICLE_ID)
        return gPlayerVeh[playerid][slot][pvVehId];

    new Float:sx = useOverride ? overrideX : gPlayerVeh[playerid][slot][pvPosX];
    new Float:sy = useOverride ? overrideY : gPlayerVeh[playerid][slot][pvPosY];
    new Float:sz = useOverride ? overrideZ : gPlayerVeh[playerid][slot][pvPosZ];
    new Float:sa = useOverride ? overrideA : gPlayerVeh[playerid][slot][pvPosA];
    if (VectorSize(sx, sy, sz) < 5.0)
    {
        sx = 1492.5; sy = -1732.0; sz = 13.4; sa = 90.0;
    }

    new vid = CreateVehicle(
        gPlayerVeh[playerid][slot][pvModel],
        sx, sy, sz, sa,
        gPlayerVeh[playerid][slot][pvColor1],
        gPlayerVeh[playerid][slot][pvColor2],
        -1);
    if (vid == INVALID_VEHICLE_ID) return INVALID_VEHICLE_ID;

    new Float:hp = gPlayerVeh[playerid][slot][pvHealth];
    if (hp < 300.0) hp = 300.0;
    SetVehicleHealth(vid, hp);
    SetVehicleNumberPlate(vid, gPlayerVeh[playerid][slot][pvPlate]);
    new engine, lights, alarm, doors, bonnet, boot, objective;
    GetVehicleParamsEx(vid, engine, lights, alarm, doors, bonnet, boot, objective);
    SetVehicleParamsEx(vid, engine, lights, alarm, gPlayerVeh[playerid][slot][pvLocked] ? VEHICLE_PARAMS_ON : VEHICLE_PARAMS_OFF, bonnet, boot, objective);

    gPlayerVeh[playerid][slot][pvVehId] = vid;
    gPlayerVeh[playerid][slot][pvPosX] = sx;
    gPlayerVeh[playerid][slot][pvPosY] = sy;
    gPlayerVeh[playerid][slot][pvPosZ] = sz;
    gPlayerVeh[playerid][slot][pvPosA] = sa;

    gVehDbId[vid] = gPlayerVeh[playerid][slot][pvDbId];
    gVehOwnerDbId[vid] = PlayerData[playerid][pDbId];
    gVehColor1[vid] = gPlayerVeh[playerid][slot][pvColor1];
    gVehColor2[vid] = gPlayerVeh[playerid][slot][pvColor2];
    gVehFuel[vid] = gPlayerVeh[playerid][slot][pvFuel];
    gVehHealth[vid] = hp;
    gVehMileage[vid] = gPlayerVeh[playerid][slot][pvMileage];
    gVehLocked[vid] = gPlayerVeh[playerid][slot][pvLocked];
    gVehStored[vid] = gPlayerVeh[playerid][slot][pvStored];
    gVehGarkotId[vid] = gPlayerVeh[playerid][slot][pvGarkotId];
    gVehInsured[vid] = gPlayerVeh[playerid][slot][pvInsured];
    gVehInInsurance[vid] = gPlayerVeh[playerid][slot][pvInInsurance];
    gVehInsuClaims[vid] = gPlayerVeh[playerid][slot][pvInsuClaims];
    gVehImpounded[vid] = gPlayerVeh[playerid][slot][pvImpounded];
    format(gVehPlate[vid], VEHICLE_PLATE_LEN, "%s", gPlayerVeh[playerid][slot][pvPlate]);

    pOwnedVehHandle[playerid] = vid;
    pOwnedVehDbId[playerid] = gPlayerVeh[playerid][slot][pvDbId];
    pOwnedVehModel[playerid] = gPlayerVeh[playerid][slot][pvModel];
    return vid;
}

stock SavePlayerVehSlotToDB(playerid, slot, bool:captureLive = true)
{
    if (slot < 0 || slot >= MAX_VEH_PER_PLAYER || !gPlayerVeh[playerid][slot][pvExists]) return;
    new vid = gPlayerVeh[playerid][slot][pvVehId];
    if (captureLive && vid != INVALID_VEHICLE_ID)
    {
        new Float:x, Float:y, Float:z, Float:a, Float:hp;
        GetVehiclePos(vid, x, y, z);
        GetVehicleZAngle(vid, a);
        GetVehicleHealth(vid, hp);
        gPlayerVeh[playerid][slot][pvPosX] = x;
        gPlayerVeh[playerid][slot][pvPosY] = y;
        gPlayerVeh[playerid][slot][pvPosZ] = z;
        gPlayerVeh[playerid][slot][pvPosA] = a;
        gPlayerVeh[playerid][slot][pvHealth] = hp;
        gPlayerVeh[playerid][slot][pvFuel] = gVehFuel[vid];
        gPlayerVeh[playerid][slot][pvColor1] = gVehColor1[vid];
        gPlayerVeh[playerid][slot][pvColor2] = gVehColor2[vid];
        new engine, lights, alarm, doors, bonnet, boot, objective;
        GetVehicleParamsEx(vid, engine, lights, alarm, doors, bonnet, boot, objective);
        gPlayerVeh[playerid][slot][pvLocked] = (doors == VEHICLE_PARAMS_ON) ? 1 : 0;
    }
    if (gDB == MYSQL_INVALID_HANDLE || mysql_errno(gDB) != 0 || gPlayerVeh[playerid][slot][pvDbId] <= 0) return;
    new q[512];
    mysql_format(gDB, q, sizeof(q),
        "UPDATE `player_vehicles` SET `color1`=%d,`color2`=%d,`fuel`=%d,`health`=%f,`mileage`=%f,`plate`='%e',`locked`=%d,`veh_stored`=%d,`garkot_id`=%d,`insured`=%d,`in_insurance`=%d,`insurance_claims`=%d,`insurance_ready_ts`=%d,`impounded`=%d,`pos_x`=%f,`pos_y`=%f,`pos_z`=%f,`pos_a`=%f,`last_used`=UNIX_TIMESTAMP() WHERE `id`=%d",
        gPlayerVeh[playerid][slot][pvColor1],
        gPlayerVeh[playerid][slot][pvColor2],
        gPlayerVeh[playerid][slot][pvFuel],
        gPlayerVeh[playerid][slot][pvHealth],
        gPlayerVeh[playerid][slot][pvMileage],
        gPlayerVeh[playerid][slot][pvPlate],
        gPlayerVeh[playerid][slot][pvLocked],
        gPlayerVeh[playerid][slot][pvStored],
        gPlayerVeh[playerid][slot][pvGarkotId],
        gPlayerVeh[playerid][slot][pvInsured],
        gPlayerVeh[playerid][slot][pvInInsurance],
        gPlayerVeh[playerid][slot][pvInsuClaims],
        gPlayerVeh[playerid][slot][pvInsuReadyTs],
        gPlayerVeh[playerid][slot][pvImpounded],
        gPlayerVeh[playerid][slot][pvPosX],
        gPlayerVeh[playerid][slot][pvPosY],
        gPlayerVeh[playerid][slot][pvPosZ],
        gPlayerVeh[playerid][slot][pvPosA],
        gPlayerVeh[playerid][slot][pvDbId]);
    mysql_tquery(gDB, q);
}

public LoadPlayerVehicles(playerid)
{
    ResetPlayerVehCache(playerid);
    if (!IsPlayerConnected(playerid) || PlayerData[playerid][pDbId] <= 0) return 1;
    if (gDB == MYSQL_INVALID_HANDLE || mysql_errno(gDB) != 0) return 1;
    new q[320];
    mysql_format(gDB, q, sizeof(q),
        "SELECT `id`,`model`,`color1`,`color2`,`fuel`,`health`,`mileage`,`plate`,`locked`,`veh_stored`,`garkot_id`,`insured`,`in_insurance`,`insurance_claims`,`insurance_ready_ts`,`impounded`,`pos_x`,`pos_y`,`pos_z`,`pos_a` FROM `player_vehicles` WHERE `account_id`=%d ORDER BY `id` ASC LIMIT %d",
        PlayerData[playerid][pDbId], MAX_VEH_PER_PLAYER);
    mysql_tquery(gDB, q, "OnPlayerVehiclesLoaded", "i", playerid);
    return 1;
}

public OnOwnedVehLoaded(playerid)
{
    return LoadPlayerVehicles(playerid);
}

public OnPlayerVehiclesLoaded(playerid)
{
    if (!IsPlayerConnected(playerid)) return 1;
    new rows = cache_num_rows();
    if (rows <= 0) return 1;
    for (new s = 0; s < rows && s < MAX_VEH_PER_PLAYER; s++)
    {
        gPlayerVeh[playerid][s][pvExists] = true;
        cache_get_value_name_int(s, "id", gPlayerVeh[playerid][s][pvDbId]);
        cache_get_value_name_int(s, "model", gPlayerVeh[playerid][s][pvModel]);
        cache_get_value_name_int(s, "color1", gPlayerVeh[playerid][s][pvColor1]);
        cache_get_value_name_int(s, "color2", gPlayerVeh[playerid][s][pvColor2]);
        cache_get_value_name_int(s, "fuel", gPlayerVeh[playerid][s][pvFuel]);
        cache_get_value_name_float(s, "health", gPlayerVeh[playerid][s][pvHealth]);
        cache_get_value_name_float(s, "mileage", gPlayerVeh[playerid][s][pvMileage]);
        cache_get_value_name(s, "plate", gPlayerVeh[playerid][s][pvPlate], VEHICLE_PLATE_LEN);
        cache_get_value_name_int(s, "locked", gPlayerVeh[playerid][s][pvLocked]);
        cache_get_value_name_int(s, "veh_stored", gPlayerVeh[playerid][s][pvStored]);
        cache_get_value_name_int(s, "garkot_id", gPlayerVeh[playerid][s][pvGarkotId]);
        cache_get_value_name_int(s, "insured", gPlayerVeh[playerid][s][pvInsured]);
        cache_get_value_name_int(s, "in_insurance", gPlayerVeh[playerid][s][pvInInsurance]);
        cache_get_value_name_int(s, "insurance_claims", gPlayerVeh[playerid][s][pvInsuClaims]);
        cache_get_value_name_int(s, "insurance_ready_ts", gPlayerVeh[playerid][s][pvInsuReadyTs]);
        cache_get_value_name_int(s, "impounded", gPlayerVeh[playerid][s][pvImpounded]);
        cache_get_value_name_float(s, "pos_x", gPlayerVeh[playerid][s][pvPosX]);
        cache_get_value_name_float(s, "pos_y", gPlayerVeh[playerid][s][pvPosY]);
        cache_get_value_name_float(s, "pos_z", gPlayerVeh[playerid][s][pvPosZ]);
        cache_get_value_name_float(s, "pos_a", gPlayerVeh[playerid][s][pvPosA]);
        gPlayerVeh[playerid][s][pvVehId] = INVALID_VEHICLE_ID;

        if (!strlen(gPlayerVeh[playerid][s][pvPlate]))
            format(gPlayerVeh[playerid][s][pvPlate], VEHICLE_PLATE_LEN, "XYRON");
        if (gPlayerVeh[playerid][s][pvHealth] < 300.0)
            gPlayerVeh[playerid][s][pvHealth] = 1000.0;

        // Hanya spawn kendaraan yang tidak di garkot, tidak di asuransi, dan tidak disita
        if (!gPlayerVeh[playerid][s][pvStored] && !gPlayerVeh[playerid][s][pvInInsurance] && !gPlayerVeh[playerid][s][pvImpounded])
        {
            SpawnPlayerVehSlot(playerid, s);
        }
    }
    return 1;
}

public OnDealerVehInserted(playerid, vid, slot)
{
    if (!IsPlayerConnected(playerid) || slot < 0 || slot >= MAX_VEH_PER_PLAYER) return 1;
    new dbId = cache_insert_id();
    gPlayerVeh[playerid][slot][pvDbId] = dbId;
    if (vid != INVALID_VEHICLE_ID)
    {
        gVehDbId[vid] = dbId;
        pOwnedVehDbId[playerid] = dbId;
    }
    return 1;
}

public DespawnAndSavePlayerVehicles(playerid)
{
    for (new s = 0; s < MAX_VEH_PER_PLAYER; s++)
    {
        if (!gPlayerVeh[playerid][s][pvExists]) continue;
        new vid = gPlayerVeh[playerid][s][pvVehId];
        if (vid != INVALID_VEHICLE_ID)
        {
            SavePlayerVehSlotToDB(playerid, s, true);
            gVehOwnerDbId[vid] = 0;
            gVehDbId[vid] = 0;
            DestroyVehicle(vid);
            gPlayerVeh[playerid][s][pvVehId] = INVALID_VEHICLE_ID;
        }
    }
    pOwnedVehHandle[playerid] = INVALID_VEHICLE_ID;
    pOwnedVehDbId[playerid] = 0;
    return 1;
}

// =====================================================================
// Sistem Asuransi — OnVehicleDeath Handler
// =====================================================================
public HandleVehicleDestroyed(vehicleid)
{
    if (vehicleid <= 0 || vehicleid >= MAX_VEHICLES) return 1;
    new ownerDbId = gVehOwnerDbId[vehicleid];
    new dbId = gVehDbId[vehicleid];
    if (ownerDbId <= 0 || dbId <= 0) return 1;

    new ownerPid = FindOwnerOnlineByDbId(ownerDbId);
    new slot = (ownerPid != INVALID_PLAYER_ID) ? FindPlayerVehSlotByVid(ownerPid, vehicleid) : -1;
    new readyTs = gettime() + INSURANCE_COOLDOWN_SEC;

    if (ownerPid != INVALID_PLAYER_ID && slot != -1)
    {
        if (gPlayerVeh[ownerPid][slot][pvInsuClaims] > 0)
        {
            gPlayerVeh[ownerPid][slot][pvInsuClaims] -= 1;
        }
        gPlayerVeh[ownerPid][slot][pvInInsurance] = 1;
        gPlayerVeh[ownerPid][slot][pvStored] = 0;
        gPlayerVeh[ownerPid][slot][pvGarkotId] = 0;
        gPlayerVeh[ownerPid][slot][pvInsuReadyTs] = readyTs;
        gPlayerVeh[ownerPid][slot][pvHealth] = 1000.0;
        gPlayerVeh[ownerPid][slot][pvVehId] = INVALID_VEHICLE_ID;
        SavePlayerVehSlotToDB(ownerPid, slot, false);

        new vname[28], msg[160];
        GetVehicleModelLabel(gPlayerVeh[ownerPid][slot][pvModel], vname, sizeof(vname));
        if (gPlayerVeh[ownerPid][slot][pvInsuClaims] > 0)
        {
            format(msg, sizeof(msg),
                "[ASURANSI] %s (%s) hancur! Sisa slot asuransi: %d. Klaim di Kantor Asuransi dlm %d dtk.",
                vname, gPlayerVeh[ownerPid][slot][pvPlate], gPlayerVeh[ownerPid][slot][pvInsuClaims], INSURANCE_COOLDOWN_SEC);
        }
        else
        {
            format(msg, sizeof(msg),
                "[ASURANSI] %s (%s) hancur! Slot asuransi HABIS. Tebus pemulihan Rp %d di Kantor Asuransi.",
                vname, gPlayerVeh[ownerPid][slot][pvPlate], INSURANCE_RECOVERY_FEE);
        }
        SendClientMessage(ownerPid, 0xF59E0BFF, msg);
        SendPushNotify(ownerPid, "Kantor Asuransi", msg, "system");
    }
    else if (gDB != MYSQL_INVALID_HANDLE && mysql_errno(gDB) == 0)
    {
        new q[256];
        mysql_format(gDB, q, sizeof(q),
            "UPDATE `player_vehicles` SET `in_insurance`=1,`veh_stored`=0,`garkot_id`=0,`insurance_ready_ts`=%d,`insurance_claims`=IF(`insurance_claims`>0,`insurance_claims`-1,0) WHERE `id`=%d",
            readyTs, dbId);
        mysql_tquery(gDB, q);
    }

    gVehOwnerDbId[vehicleid] = 0;
    gVehDbId[vehicleid] = 0;
    DestroyVehicle(vehicleid);
    return 1;
}

// =====================================================================
// Dialog Openers (Garkot, Asuransi, MyVeh)
// =====================================================================
stock OpenGarkotDialog(playerid, gkSlot)
{
    if (gkSlot < 0 || gkSlot >= MAX_GARKOT || !gGarkots[gkSlot][gkActive]) return 0;
    pActiveGarkotSlot[playerid] = gkSlot;
    new title[96];
    format(title, sizeof(title), "Garkot — %s", gGarkots[gkSlot][gkName]);
    ShowPlayerDialog(playerid, DLG_GARKOT_MAIN, DIALOG_STYLE_LIST, title,
        "Simpan Kendaraan ke Garkot Ini\nAmbil Kendaraan dari Garkot\nLihat Semua Kendaraan Saya",
        "Pilih", "Tutup");
    return 1;
}

stock OpenGarkotTakeDialog(playerid, gkSlot)
{
    pActiveGarkotSlot[playerid] = gkSlot;
    pGarkotTakeCount[playerid] = 0;
    new list[768], row[128], vname[28], status[32];
    format(list, sizeof(list), "Kendaraan\tPlat\tBensin\tStatus\n");
    for (new s = 0; s < MAX_VEH_PER_PLAYER; s++)
    {
        if (!gPlayerVeh[playerid][s][pvExists]) continue;
        GetVehicleModelLabel(gPlayerVeh[playerid][s][pvModel], vname, sizeof(vname));
        if (gPlayerVeh[playerid][s][pvInInsurance])
            format(status, sizeof(status), "{EF4444}ASURANSI");
        else if (gPlayerVeh[playerid][s][pvImpounded])
            format(status, sizeof(status), "{F59E0B}DISITA");
        else if (gPlayerVeh[playerid][s][pvStored])
            format(status, sizeof(status), "{22C55E}STORED");
        else if (gPlayerVeh[playerid][s][pvVehId] != INVALID_VEHICLE_ID)
            format(status, sizeof(status), "{38BDF8}AKTIF");
        else
            format(status, sizeof(status), "{FACC15}SIAP");

        format(row, sizeof(row), "%s\t%s\t%d%%\t%s\n", vname, gPlayerVeh[playerid][s][pvPlate], gPlayerVeh[playerid][s][pvFuel], status);
        strcat(list, row);
        pGarkotTakeMap[playerid][pGarkotTakeCount[playerid]] = s;
        pGarkotTakeCount[playerid]++;
    }
    if (pGarkotTakeCount[playerid] <= 0)
    {
        SendClientMessage(playerid, 0xF59E0BFF, "[GARKOT] Kamu belum memiliki kendaraan pribadi (/dealership).");
        return;
    }
    ShowPlayerDialog(playerid, DLG_GARKOT_TAKE, DIALOG_STYLE_TABLIST_HEADERS,
        "Ambil Kendaraan — Garkot", list, "Ambil", "Kembali");
}

stock StoreVehicleInGarkot(playerid, gkSlot)
{
    if (gkSlot < 0 || gkSlot >= MAX_GARKOT || !gGarkots[gkSlot][gkActive]) return 0;
    new vid = INVALID_VEHICLE_ID;
    if (IsPlayerInAnyVehicle(playerid))
    {
        if (GetPlayerVehicleSeat(playerid) != 0)
        {
            SendClientMessage(playerid, 0xEF4444FF, "[GARKOT] Kamu harus menjadi pengemudi kendaraan.");
            return 0;
        }
        vid = GetPlayerVehicleID(playerid);
    }
    else
    {
        vid = GetNearestVehicle(playerid, 8.0);
    }
    new slot = FindPlayerVehSlotByVid(playerid, vid);
    if (slot == -1)
    {
        SendClientMessage(playerid, 0xEF4444FF, "[GARKOT] Tidak ada kendaraan pribadi milikmu di dekat garkot ini.");
        return 0;
    }

    SavePlayerVehSlotToDB(playerid, slot, true);
    gPlayerVeh[playerid][slot][pvStored] = 1;
    gPlayerVeh[playerid][slot][pvGarkotId] = gGarkots[gkSlot][gkDbId] > 0 ? gGarkots[gkSlot][gkDbId] : (gkSlot + 1);
    SavePlayerVehSlotToDB(playerid, slot, false);

    if (IsPlayerInVehicle(playerid, vid)) RemovePlayerFromVehicle(playerid);
    gVehOwnerDbId[vid] = 0;
    gVehDbId[vid] = 0;
    DestroyVehicle(vid);
    gPlayerVeh[playerid][slot][pvVehId] = INVALID_VEHICLE_ID;
    if (pOwnedVehHandle[playerid] == vid) pOwnedVehHandle[playerid] = INVALID_VEHICLE_ID;

    new msg[128], vname[28];
    GetVehicleModelLabel(gPlayerVeh[playerid][slot][pvModel], vname, sizeof(vname));
    format(msg, sizeof(msg), "[GARKOT] %s (%s) berhasil disimpan ke %s (STORED).",
        vname, gPlayerVeh[playerid][slot][pvPlate], gGarkots[gkSlot][gkName]);
    SendClientMessage(playerid, 0x22C55EFF, msg);
    return 1;
}

stock OpenInsuranceDialog(playerid, spotIdx)
{
    pActiveInsuranceIdx[playerid] = spotIdx;
    new title[80];
    if (spotIdx >= 0 && spotIdx < sizeof(gInsuranceSpots))
    {
        format(title, sizeof(title), "Asuransi — %s", gInsuranceSpots[spotIdx][inName]);
    }
    else
    {
        format(title, sizeof(title), "Asuransi — Kantor Asuransi");
    }
    ShowPlayerDialog(playerid, DLG_INSURANCE_MAIN, DIALOG_STYLE_LIST, title,
        "Klaim Kendaraan Hancur\nBeli / Tambah Slot Asuransi (+1)\nLihat Status Asuransi Kendaraan",
        "Pilih", "Tutup");
    return 1;
}

stock OpenInsuranceListDialog(playerid, bool:buyMode)
{
    pInsuDlgCount[playerid] = 0;
    new list[768], row[140], vname[28], info[48];
    format(list, sizeof(list), "Kendaraan\tPlat\tSlot\tStatus\n");
    new nowTs = gettime();
    for (new s = 0; s < MAX_VEH_PER_PLAYER; s++)
    {
        if (!gPlayerVeh[playerid][s][pvExists]) continue;
        if (!buyMode && !gPlayerVeh[playerid][s][pvInInsurance]) continue;

        GetVehicleModelLabel(gPlayerVeh[playerid][s][pvModel], vname, sizeof(vname));
        if (buyMode)
        {
            format(info, sizeof(info), "Rp %d / +1", INSURANCE_BUY_FEE);
        }
        else
        {
            new left = gPlayerVeh[playerid][s][pvInsuReadyTs] - nowTs;
            if (left > 0)
                format(info, sizeof(info), "{F59E0B}Tunggu %d dtk", left);
            else if (gPlayerVeh[playerid][s][pvInsuClaims] > 0)
                format(info, sizeof(info), "{22C55E}SIAP (Rp %d)", INSURANCE_CLAIM_FEE);
            else
                format(info, sizeof(info), "{EF4444}TEBUS (Rp %d)", INSURANCE_RECOVERY_FEE);
        }
        format(row, sizeof(row), "%s\t%s\t%d/%d\t%s\n",
            vname, gPlayerVeh[playerid][s][pvPlate], gPlayerVeh[playerid][s][pvInsuClaims], INSURANCE_MAX_CLAIMS, info);
        strcat(list, row);
        pInsuDlgMap[playerid][pInsuDlgCount[playerid]] = s;
        pInsuDlgCount[playerid]++;
    }
    if (pInsuDlgCount[playerid] <= 0)
    {
        SendClientMessage(playerid, 0x38BDF8FF,
            buyMode ? "[ASURANSI] Kamu belum memiliki kendaraan pribadi." : "[ASURANSI] Tidak ada kendaraan yang sedang di kantor asuransi.");
        return;
    }
    ShowPlayerDialog(playerid, buyMode ? DLG_INSURANCE_BUY : DLG_INSURANCE_CLAIM,
        DIALOG_STYLE_TABLIST_HEADERS,
        buyMode ? "Beli Slot Asuransi (+1)" : "Klaim Kendaraan Asuransi",
        list, buyMode ? "Beli" : "Klaim", "Kembali");
}

public OpenMyVehDialog(playerid)
{
    new list[768], row[128], vname[28], status[28];
    new count = 0;
    format(list, sizeof(list), "Kendaraan\tPlat\tAsuransi\tStatus\n");
    for (new s = 0; s < MAX_VEH_PER_PLAYER; s++)
    {
        if (!gPlayerVeh[playerid][s][pvExists]) continue;
        GetVehicleModelLabel(gPlayerVeh[playerid][s][pvModel], vname, sizeof(vname));
        if (gPlayerVeh[playerid][s][pvInInsurance])
            format(status, sizeof(status), "{EF4444}ASURANSI");
        else if (gPlayerVeh[playerid][s][pvImpounded])
            format(status, sizeof(status), "{F59E0B}DISITA");
        else if (gPlayerVeh[playerid][s][pvStored])
            format(status, sizeof(status), "{22C55E}STORED");
        else if (gPlayerVeh[playerid][s][pvVehId] != INVALID_VEHICLE_ID)
            format(status, sizeof(status), "{38BDF8}ACTIVE");
        else
            format(status, sizeof(status), "{FACC15}READY");
        format(row, sizeof(row), "%s\t%s\t%d/%d\t%s\n",
            vname, gPlayerVeh[playerid][s][pvPlate], gPlayerVeh[playerid][s][pvInsuClaims], INSURANCE_MAX_CLAIMS, status);
        strcat(list, row);
        pGarkotTakeMap[playerid][count] = s;
        count++;
    }
    pGarkotTakeCount[playerid] = count;
    if (count <= 0)
    {
        SendClientMessage(playerid, 0xF59E0BFF, "[KENDARAAN] Kamu belum memiliki kendaraan pribadi (/dealership).");
        return 1;
    }
    ShowPlayerDialog(playerid, DLG_MYVEH_LIST, DIALOG_STYLE_TABLIST_HEADERS,
        "Kendaraan Saya (MyVeh)", list, "Pilih", "Tutup");
    return 1;
}

// =====================================================================
// Key & Dialog Hooks (called from gm.pwn)
// =====================================================================
public bool:HandleVehicleStoreAtGarkot(playerid)
{
    new gkSlot = FindNearestGarkot(playerid, 5.5);
    if (gkSlot == -1) return false;
    OpenGarkotDialog(playerid, gkSlot);
    return true;
}

public bool:HandleVehicleKeyY(playerid)
{
    new gkSlot = FindNearestGarkot(playerid, 2.5);
    if (gkSlot != -1)
    {
        OpenGarkotDialog(playerid, gkSlot);
        return true;
    }
    new insuIdx = FindNearestInsuranceSpot(playerid, 2.0);
    if (insuIdx != -1)
    {
        OpenInsuranceDialog(playerid, insuIdx);
        return true;
    }
    return false;
}

public bool:HandleVehicleDialogs(playerid, dialogid, response, listitem, const inputtext[])
{
    #pragma unused inputtext
    switch (dialogid)
    {
        case DLG_GARKOT_MAIN:
        {
            if (!response) return true;
            new gkSlot = pActiveGarkotSlot[playerid];
            switch (listitem)
            {
                case 0: StoreVehicleInGarkot(playerid, gkSlot);
                case 1: OpenGarkotTakeDialog(playerid, gkSlot);
                case 2: OpenMyVehDialog(playerid);
            }
            return true;
        }
        case DLG_GARKOT_TAKE:
        {
            if (!response) return OpenGarkotDialog(playerid, pActiveGarkotSlot[playerid]), true;
            if (listitem < 0 || listitem >= pGarkotTakeCount[playerid]) return true;
            new slot = pGarkotTakeMap[playerid][listitem];
            new gkSlot = pActiveGarkotSlot[playerid];
            if (slot < 0 || slot >= MAX_VEH_PER_PLAYER || !gPlayerVeh[playerid][slot][pvExists]) return true;
            if (gPlayerVeh[playerid][slot][pvInInsurance])
                return SendClientMessage(playerid, 0xEF4444FF, "[GARKOT] Kendaraan berada di Kantor Asuransi! Klaim terlebih dahulu (/asuransi)."), true;
            if (gPlayerVeh[playerid][slot][pvImpounded])
                return SendClientMessage(playerid, 0xEF4444FF, "[GARKOT] Kendaraan sedang disita polisi."), true;
            if (gPlayerVeh[playerid][slot][pvVehId] != INVALID_VEHICLE_ID)
                return SendClientMessage(playerid, 0xF59E0BFF, "[GARKOT] Kendaraan sudah aktif di luar garasi! Gunakan /myveh untuk GPS."), true;

            new Float:sx = 1536.0, Float:sy = -1678.0, Float:sz = 13.4, Float:sa = 270.0;
            if (gkSlot >= 0 && gkSlot < MAX_GARKOT && gGarkots[gkSlot][gkActive])
            {
                sx = gGarkots[gkSlot][gkSpawnX];
                sy = gGarkots[gkSlot][gkSpawnY];
                sz = gGarkots[gkSlot][gkSpawnZ];
                sa = gGarkots[gkSlot][gkSpawnA];
            }
            gPlayerVeh[playerid][slot][pvStored] = 0;
            gPlayerVeh[playerid][slot][pvGarkotId] = 0;
            new vid = SpawnPlayerVehSlot(playerid, slot, sx, sy, sz, sa, true);
            if (vid == INVALID_VEHICLE_ID)
                return SendClientMessage(playerid, 0xEF4444FF, "[GARKOT] Gagal mengeluarkan kendaraan (slot penuh)."), true;
            SavePlayerVehSlotToDB(playerid, slot, false);
            DisablePlayerCheckpoint(playerid);
            PutPlayerInVehicle(playerid, vid, 0);
            SendClientMessage(playerid, 0x22C55EFF, "[GARKOT] Kendaraan berhasil dikeluarkan — kamu otomatis duduk di kursi pengemudi!");
            return true;
        }
        case DLG_INSURANCE_MAIN:
        {
            if (!response) return true;
            switch (listitem)
            {
                case 0: OpenInsuranceListDialog(playerid, false);
                case 1: OpenInsuranceListDialog(playerid, true);
                case 2: OpenMyVehDialog(playerid);
            }
            return true;
        }
        case DLG_INSURANCE_CLAIM:
        {
            if (!response) return OpenInsuranceDialog(playerid, pActiveInsuranceIdx[playerid]), true;
            if (listitem < 0 || listitem >= pInsuDlgCount[playerid]) return true;
            new slot = pInsuDlgMap[playerid][listitem];
            if (slot < 0 || slot >= MAX_VEH_PER_PLAYER || !gPlayerVeh[playerid][slot][pvExists]) return true;
            if (!gPlayerVeh[playerid][slot][pvInInsurance])
                return SendClientMessage(playerid, 0xF59E0BFF, "[ASURANSI] Kendaraan ini tidak sedang berada di asuransi."), true;
            new left = gPlayerVeh[playerid][slot][pvInsuReadyTs] - gettime();
            if (left > 0)
            {
                new emsg[96];
                format(emsg, sizeof(emsg), "[ASURANSI] Proses klaim belum selesai! Tunggu %d detik lagi.", left);
                SendClientMessage(playerid, 0xF59E0BFF, emsg);
                return true;
            }
            new fee = (gPlayerVeh[playerid][slot][pvInsuClaims] > 0) ? INSURANCE_CLAIM_FEE : INSURANCE_RECOVERY_FEE;
            if (PlayerData[playerid][pBank] < fee)
            {
                new emsg[96];
                format(emsg, sizeof(emsg), "[ASURANSI] Saldo bank tidak cukup! Butuh Rp %d.", fee);
                SendClientMessage(playerid, 0xEF4444FF, emsg);
                return true;
            }
            PlayerData[playerid][pBank] -= fee;
            LogTransaction(playerid, "insurance_claim", "bank", -fee, PlayerData[playerid][pBank], "Klaim asuransi kendaraan");
            SendBankAutoSms(playerid, "Pembayaran klaim asuransi kendaraan berhasil.");

            new Float:px, Float:py, Float:pz, Float:pa;
            GetPlayerPos(playerid, px, py, pz);
            GetPlayerFacingAngle(playerid, pa);
            gPlayerVeh[playerid][slot][pvInInsurance] = 0;
            gPlayerVeh[playerid][slot][pvStored] = 0;
            gPlayerVeh[playerid][slot][pvGarkotId] = 0;
            gPlayerVeh[playerid][slot][pvHealth] = 1000.0;
            gPlayerVeh[playerid][slot][pvFuel] = 100;
            gPlayerVeh[playerid][slot][pvInsuReadyTs] = 0;
            SpawnPlayerVehSlot(playerid, slot, px + 3.5, py + 1.5, pz, pa, true);
            SavePlayerVehSlotToDB(playerid, slot, false);
            SyncPlayerHud(playerid);
            SendClientMessage(playerid, 0x22C55EFF, "[ASURANSI] Klaim berhasil! Kendaraan sudah siap di dekatmu.");
            return true;
        }
        case DLG_INSURANCE_BUY:
        {
            if (!response) return OpenInsuranceDialog(playerid, pActiveInsuranceIdx[playerid]), true;
            if (listitem < 0 || listitem >= pInsuDlgCount[playerid]) return true;
            new slot = pInsuDlgMap[playerid][listitem];
            if (slot < 0 || slot >= MAX_VEH_PER_PLAYER || !gPlayerVeh[playerid][slot][pvExists]) return true;
            if (gPlayerVeh[playerid][slot][pvInsuClaims] >= INSURANCE_MAX_CLAIMS)
                return SendClientMessage(playerid, 0xF59E0BFF, "[ASURANSI] Slot asuransi kendaraan ini sudah maksimal!"), true;
            if (PlayerData[playerid][pBank] < INSURANCE_BUY_FEE && PlayerData[playerid][pMoney] < INSURANCE_BUY_FEE)
            {
                new emsg[96];
                format(emsg, sizeof(emsg), "[ASURANSI] Uang/Bank tidak cukup! Biaya +1 slot asuransi Rp %d.", INSURANCE_BUY_FEE);
                SendClientMessage(playerid, 0xEF4444FF, emsg);
                return true;
            }
            if (PlayerData[playerid][pBank] >= INSURANCE_BUY_FEE)
            {
                PlayerData[playerid][pBank] -= INSURANCE_BUY_FEE;
                LogTransaction(playerid, "insurance_buy", "bank", -INSURANCE_BUY_FEE, PlayerData[playerid][pBank], "Tambah slot asuransi");
            }
            else
            {
                GivePlayerCash(playerid, -INSURANCE_BUY_FEE);
                LogTransaction(playerid, "insurance_buy", "cash", -INSURANCE_BUY_FEE, PlayerData[playerid][pMoney], "Tambah slot asuransi");
            }
            gPlayerVeh[playerid][slot][pvInsuClaims] += 1;
            gPlayerVeh[playerid][slot][pvInsured] = 1;
            SavePlayerVehSlotToDB(playerid, slot, false);
            SyncPlayerHud(playerid);
            new msg[128];
            format(msg, sizeof(msg), "[ASURANSI] Berhasil menambah +1 slot asuransi (%d/%d).",
                gPlayerVeh[playerid][slot][pvInsuClaims], INSURANCE_MAX_CLAIMS);
            SendClientMessage(playerid, 0x22C55EFF, msg);
            return true;
        }
        case DLG_MYVEH_LIST:
        {
            if (!response) return true;
            if (listitem < 0 || listitem >= pGarkotTakeCount[playerid]) return true;
            new slot = pGarkotTakeMap[playerid][listitem];
            pSelectedVehSlot[playerid] = slot;
            new vname[28], title[64];
            GetVehicleModelLabel(gPlayerVeh[playerid][slot][pvModel], vname, sizeof(vname));
            format(title, sizeof(title), "%s (%s)", vname, gPlayerVeh[playerid][slot][pvPlate]);
            ShowPlayerDialog(playerid, DLG_MYVEH_ACTION, DIALOG_STYLE_LIST, title,
                "Spawn / Ambil Kendaraan\nGPS Lokasi Kendaraan\nParkir & Simpan Posisi (/parkveh)\nKunci / Buka Kunci",
                "OK", "Kembali");
            return true;
        }
        case DLG_MYVEH_ACTION:
        {
            if (!response) return OpenMyVehDialog(playerid), true;
            new slot = pSelectedVehSlot[playerid];
            if (slot < 0 || slot >= MAX_VEH_PER_PLAYER || !gPlayerVeh[playerid][slot][pvExists]) return true;
            new vid = gPlayerVeh[playerid][slot][pvVehId];
            switch (listitem)
            {
                case 0: // Spawn / Info
                {
                    if (gPlayerVeh[playerid][slot][pvInInsurance])
                        return SendClientMessage(playerid, 0xEF4444FF, "[KENDARAAN] Sedang di Kantor Asuransi! Gunakan /asuransi."), true;
                    if (gPlayerVeh[playerid][slot][pvStored])
                        return SendClientMessage(playerid, 0xF59E0BFF, "[KENDARAAN] Tersimpan di Garkot! Ambil langsung di lokasi Garkot (/garkot)."), true;
                    if (vid != INVALID_VEHICLE_ID)
                        return SendClientMessage(playerid, 0x38BDF8FF, "[KENDARAAN] Kendaraan sudah aktif! Pilih GPS untuk melacak."), true;
                    SpawnPlayerVehSlot(playerid, slot);
                    SendClientMessage(playerid, 0x22C55EFF, "[KENDARAAN] Kendaraan berhasil di-spawn di posisi parkir terakhir.");
                }
                case 1: // GPS
                {
                    new Float:gx, Float:gy, Float:gz;
                    if (gPlayerVeh[playerid][slot][pvInInsurance])
                    {
                        gx = gInsuranceSpots[0][inX]; gy = gInsuranceSpots[0][inY]; gz = gInsuranceSpots[0][inZ];
                        SendClientMessage(playerid, 0xF59E0BFF, "[GPS] Kendaraan ada di Kantor Asuransi. Marker dipasang!");
                    }
                    else if (gPlayerVeh[playerid][slot][pvStored])
                    {
                        new gkSlot = FindGarkotSlotByDbId(gPlayerVeh[playerid][slot][pvGarkotId]);
                        if (gkSlot == -1) gkSlot = 0;
                        if (gGarkots[gkSlot][gkActive])
                        {
                            gx = gGarkots[gkSlot][gkX]; gy = gGarkots[gkSlot][gkY]; gz = gGarkots[gkSlot][gkZ];
                        }
                        SendClientMessage(playerid, 0x38BDF8FF, "[GPS] Marker dipasang ke Garkot tempat kendaraan disimpan.");
                    }
                    else if (vid != INVALID_VEHICLE_ID)
                    {
                        GetVehiclePos(vid, gx, gy, gz);
                        SendClientMessage(playerid, 0x22C55EFF, "[GPS] Marker dipasang ke lokasi kendaraan aktif.");
                    }
                    else
                    {
                        gx = gPlayerVeh[playerid][slot][pvPosX]; gy = gPlayerVeh[playerid][slot][pvPosY]; gz = gPlayerVeh[playerid][slot][pvPosZ];
                        SendClientMessage(playerid, 0x22C55EFF, "[GPS] Marker dipasang ke posisi parkir terakhir kendaraan.");
                    }
                    SetPlayerCheckpoint(playerid, gx, gy, gz, 5.0);
                    SyncPlayerGpsCef(playerid, true, gx, gy, gz, "Kendaraan");
                }
                case 2: // Parkveh
                {
                    if (vid == INVALID_VEHICLE_ID || !IsPlayerInVehicle(playerid, vid) || GetPlayerVehicleSeat(playerid) != 0)
                        return SendClientMessage(playerid, 0xEF4444FF, "[PARK] Kamu harus mengemudikan kendaraan tersebut untuk parkir."), true;
                    SavePlayerVehSlotToDB(playerid, slot, true);
                    SendClientMessage(playerid, 0x22C55EFF, "[PARK] Posisi, bensin, dan kondisi kendaraan disimpan ke database!");
                }
                case 3: // Lock/Unlock
                {
                    if (vid == INVALID_VEHICLE_ID)
                        return SendClientMessage(playerid, 0xEF4444FF, "[KENDARAAN] Kendaraan belum spawn."), true;
                    new engine, lights, alarm, doors, bonnet, boot, objective;
                    GetVehicleParamsEx(vid, engine, lights, alarm, doors, bonnet, boot, objective);
                    new newLock = (doors == VEHICLE_PARAMS_ON) ? 0 : 1;
                    SetVehicleParamsEx(vid, engine, lights, alarm, newLock ? VEHICLE_PARAMS_ON : VEHICLE_PARAMS_OFF, bonnet, boot, objective);
                    gVehLocked[vid] = newLock;
                    gPlayerVeh[playerid][slot][pvLocked] = newLock;
                    SavePlayerVehSlotToDB(playerid, slot, false);
                    SendClientMessage(playerid, 0x38BDF8FF, newLock ? "[KENDARAAN] Kendaraan dikunci." : "[KENDARAAN] Kunci kendaraan dibuka.");
                }
            }
            return true;
        }
    }
    return false;
}

// =====================================================================
// Vehicle, Dealer, Garkot & Asuransi Commands
// =====================================================================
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
        new slot = FindFreePlayerVehSlot(playerid);
        if (slot == -1)
            return SendClientMessage(playerid, 0xEF4444FF, "[DEALER] Slot garasi penuh! Maksimal 5 kendaraan per akun."), true;
        new price = gDealerCars[idx][dcPrice];
        if (PlayerData[playerid][pBank] < price)
            return SendClientMessage(playerid, 0xEF4444FF, "[DEALER] Saldo bank tidak mencukupi!"), true;

        PlayerData[playerid][pBank] -= price;
        LogTransaction(playerid, "buy_vehicle", "bank", -price, PlayerData[playerid][pBank], gDealerCars[idx][dcName]);
        SendBankAutoSms(playerid, "Pembelian kendaraan di Dealer Xyron berhasil.");

        new Float:px, Float:py, Float:pz, Float:pa, plate[VEHICLE_PLATE_LEN];
        GetPlayerPos(playerid, px, py, pz);
        GetPlayerFacingAngle(playerid, pa);
        GenerateRandomPlate(plate, sizeof(plate));

        new vid = CreateVehicle(gDealerCars[idx][dcModel], px + 2.5, py, pz, pa, 1, 1, -1);
        if (vid != INVALID_VEHICLE_ID)
        {
            SetVehicleNumberPlate(vid, plate);
            gVehOwnerDbId[vid] = PlayerData[playerid][pDbId];
            gVehFuel[vid] = 100;
            gVehHealth[vid] = 1000.0;
            gVehInsured[vid] = 1;
            gVehInsuClaims[vid] = 3;
            gVehInInsurance[vid] = 0;
            gVehStored[vid] = 0;
            gVehGarkotId[vid] = 0;
            gVehColor1[vid] = 1;
            gVehColor2[vid] = 1;
            format(gVehPlate[vid], VEHICLE_PLATE_LEN, "%s", plate);
            pOwnedVehHandle[playerid] = vid;
            pOwnedVehModel[playerid] = gDealerCars[idx][dcModel];
        }

        gPlayerVeh[playerid][slot][pvExists] = true;
        gPlayerVeh[playerid][slot][pvDbId] = 0;
        gPlayerVeh[playerid][slot][pvModel] = gDealerCars[idx][dcModel];
        gPlayerVeh[playerid][slot][pvColor1] = 1;
        gPlayerVeh[playerid][slot][pvColor2] = 1;
        gPlayerVeh[playerid][slot][pvFuel] = 100;
        gPlayerVeh[playerid][slot][pvHealth] = 1000.0;
        gPlayerVeh[playerid][slot][pvMileage] = 0.0;
        format(gPlayerVeh[playerid][slot][pvPlate], VEHICLE_PLATE_LEN, "%s", plate);
        gPlayerVeh[playerid][slot][pvLocked] = 0;
        gPlayerVeh[playerid][slot][pvStored] = 0;
        gPlayerVeh[playerid][slot][pvGarkotId] = 0;
        gPlayerVeh[playerid][slot][pvInsured] = 1;
        gPlayerVeh[playerid][slot][pvInInsurance] = 0;
        gPlayerVeh[playerid][slot][pvInsuClaims] = 3;
        gPlayerVeh[playerid][slot][pvInsuReadyTs] = 0;
        gPlayerVeh[playerid][slot][pvImpounded] = 0;
        gPlayerVeh[playerid][slot][pvPosX] = px + 2.5;
        gPlayerVeh[playerid][slot][pvPosY] = py;
        gPlayerVeh[playerid][slot][pvPosZ] = pz;
        gPlayerVeh[playerid][slot][pvPosA] = pa;
        gPlayerVeh[playerid][slot][pvVehId] = vid;

        if (gDB != MYSQL_INVALID_HANDLE && mysql_errno(gDB) == 0 && PlayerData[playerid][pDbId] > 0)
        {
            new q[384];
            mysql_format(gDB, q, sizeof(q),
                "INSERT INTO `player_vehicles` (`account_id`,`model`,`color1`,`color2`,`fuel`,`health`,`plate`,`insured`,`insurance_claims`,`pos_x`,`pos_y`,`pos_z`,`pos_a`) VALUES (%d,%d,1,1,100,1000.0,'%e',1,3,%f,%f,%f,%f)",
                PlayerData[playerid][pDbId], gDealerCars[idx][dcModel], plate, px + 2.5, py, pz, pa);
            mysql_tquery(gDB, q, "OnDealerVehInserted", "iii", playerid, vid, slot);
        }
        new msg[128];
        format(msg, sizeof(msg), "[DEALER] %s (Plat: %s) berhasil dibeli dengan 3 slot asuransi!", gDealerCars[idx][dcName], plate);
        SendClientMessage(playerid, 0x22C55EFF, msg);
        return true;
    }
    if (!strcmp(cmd, "/myveh", true))
    {
        OpenMyVehDialog(playerid);
        return true;
    }
    if (!strcmp(cmd, "/parkveh", true))
    {
        if (!IsPlayerInAnyVehicle(playerid))
            return SendClientMessage(playerid, 0xEF4444FF, "[PARK] Kamu tidak berada di dalam kendaraan."), true;
        if (GetPlayerVehicleSeat(playerid) != 0)
            return SendClientMessage(playerid, 0xEF4444FF, "[PARK] Kamu harus berada di kursi pengemudi."), true;
        new vid = GetPlayerVehicleID(playerid);
        new slot = FindPlayerVehSlotByVid(playerid, vid);
        if (slot == -1)
            return SendClientMessage(playerid, 0xEF4444FF, "[PARK] Ini bukan kendaraan pribadimu."), true;
        SavePlayerVehSlotToDB(playerid, slot, true);
        SendClientMessage(playerid, 0x22C55EFF, "[PARK] Posisi parkir, bensin & kondisi kendaraan berhasil disimpan!");
        return true;
    }
    if (!strcmp(cmd, "/garkot", true))
    {
        new gkSlot = FindNearestGarkot(playerid, 8.5);
        if (gkSlot != -1)
        {
            OpenGarkotDialog(playerid, gkSlot);
            return true;
        }
        new Float:px, Float:py, Float:pz, best = -1, Float:bestD = 99999.0;
        GetPlayerPos(playerid, px, py, pz);
        for (new i = 0; i < MAX_GARKOT; i++)
        {
            if (!gGarkots[i][gkActive]) continue;
            new Float:d = VectorSize(px - gGarkots[i][gkX], py - gGarkots[i][gkY], pz - gGarkots[i][gkZ]);
            if (d < bestD) { bestD = d; best = i; }
        }
        if (best == -1)
            return SendClientMessage(playerid, 0xEF4444FF, "[GARKOT] Belum ada lokasi garkot terdaftar."), true;
        SetPlayerCheckpoint(playerid, gGarkots[best][gkX], gGarkots[best][gkY], gGarkots[best][gkZ], 5.0);
        SyncPlayerGpsCef(playerid, true, gGarkots[best][gkX], gGarkots[best][gkY], gGarkots[best][gkZ], gGarkots[best][gkName]);
        new msg[128];
        format(msg, sizeof(msg), "[GARKOT] GPS diarahkan ke %s terdekat (%.0fm). Tekan Y di sana.", gGarkots[best][gkName], bestD);
        SendClientMessage(playerid, 0x38BDF8FF, msg);
        return true;
    }
    if (!strcmp(cmd, "/storeveh", true))
    {
        new gkSlot = FindNearestGarkot(playerid, 12.0);
        if (gkSlot == -1)
            return SendClientMessage(playerid, 0xEF4444FF, "[GARKOT] Mendekatlah ke titik Garkot terlebih dahulu (/garkot)."), true;
        StoreVehicleInGarkot(playerid, gkSlot);
        return true;
    }
    if (!strcmp(cmd, "/takeveh", true))
    {
        new gkSlot = FindNearestGarkot(playerid, 10.0);
        if (gkSlot == -1)
            return SendClientMessage(playerid, 0xEF4444FF, "[GARKOT] Mendekatlah ke titik Garkot terlebih dahulu (/garkot)."), true;
        OpenGarkotTakeDialog(playerid, gkSlot);
        return true;
    }
    if (!strcmp(cmd, "/asuransi", true) || !strcmp(cmd, "/claimveh", true))
    {
        new spot = FindNearestInsuranceSpot(playerid, 6.0);
        if (spot != -1)
        {
            OpenInsuranceDialog(playerid, spot);
            return true;
        }
        new Float:px, Float:py, Float:pz, best = 0, Float:bestD = 99999.0;
        GetPlayerPos(playerid, px, py, pz);
        for (new i = 0; i < sizeof(gInsuranceSpots); i++)
        {
            new Float:d = VectorSize(px - gInsuranceSpots[i][inX], py - gInsuranceSpots[i][inY], pz - gInsuranceSpots[i][inZ]);
            if (d < bestD) { bestD = d; best = i; }
        }
        SetPlayerCheckpoint(playerid, gInsuranceSpots[best][inX], gInsuranceSpots[best][inY], gInsuranceSpots[best][inZ], 5.0);
        SyncPlayerGpsCef(playerid, true, gInsuranceSpots[best][inX], gInsuranceSpots[best][inY], gInsuranceSpots[best][inZ], gInsuranceSpots[best][inName]);
        new msg[128];
        format(msg, sizeof(msg), "[ASURANSI] GPS diarahkan ke %s terdekat (%.0fm). Tekan Y di sana.", gInsuranceSpots[best][inName], bestD);
        SendClientMessage(playerid, 0x22C55EFF, msg);
        return true;
    }
    // ---- Admin Dynamic Garkot Commands ----
    if (!strcmp(cmd, "/creategarkot", true))
    {
        if (PlayerData[playerid][pAdminLevel] < STAFF_ADMIN)
            return SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] Akses ditolak."), true;
        if (!strlen(params))
            return SendClientMessage(playerid, 0xFACC15FF, "Gunakan: /creategarkot [nama garasi]"), true;
        new Float:px, Float:py, Float:pz, Float:pa;
        GetPlayerPos(playerid, px, py, pz);
        GetPlayerFacingAngle(playerid, pa);
        new Float:sx = px + (4.5 * floatsin(-pa, degrees));
        new Float:sy = py + (4.5 * floatcos(-pa, degrees));
        new vw = GetPlayerVirtualWorld(playerid);
        new interior = GetPlayerInterior(playerid);
        new slot = CreateGarkotEntry(0, params, px, py, pz, sx, sy, pz, pa, vw, interior, 50);
        if (slot == -1)
            return SendClientMessage(playerid, 0xEF4444FF, "[GARKOT] Batas maksimal dynamic garkot tercapai."), true;
        if (gDB != MYSQL_INVALID_HANDLE && mysql_errno(gDB) == 0)
        {
            new q[320];
            mysql_format(gDB, q, sizeof(q),
                "INSERT INTO `dynamic_garkot` (`name`,`x`,`y`,`z`,`spawn_x`,`spawn_y`,`spawn_z`,`spawn_a`,`vw`,`interior`,`capacity`) VALUES ('%e',%f,%f,%f,%f,%f,%f,%f,%d,%d,50)",
                params, px, py, pz, sx, sy, pz, pa, vw, interior);
            mysql_tquery(gDB, q, "OnGarkotInserted", "i", slot);
        }
        new msg[128];
        format(msg, sizeof(msg), "[GARKOT] Dynamic garkot '%s' berhasil dibuat! Atur titik spawn dengan /setgarkotspawn [id].", params);
        SendClientMessage(playerid, 0x22C55EFF, msg);
        return true;
    }
    if (!strcmp(cmd, "/setgarkotspawn", true))
    {
        if (PlayerData[playerid][pAdminLevel] < STAFF_ADMIN)
            return SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] Akses ditolak."), true;
        new id = strval(params);
        new slot = FindGarkotSlotByDbId(id);
        if (slot == -1 && id >= 1 && id <= MAX_GARKOT && gGarkots[id - 1][gkActive]) slot = id - 1;
        if (slot == -1)
            return SendClientMessage(playerid, 0xEF4444FF, "[GARKOT] ID garkot tidak ditemukan (lihat /garkotlist)."), true;
        new Float:sx, Float:sy, Float:sz, Float:sa;
        GetPlayerPos(playerid, sx, sy, sz);
        GetPlayerFacingAngle(playerid, sa);
        gGarkots[slot][gkSpawnX] = sx;
        gGarkots[slot][gkSpawnY] = sy;
        gGarkots[slot][gkSpawnZ] = sz;
        gGarkots[slot][gkSpawnA] = sa;
        if (gDB != MYSQL_INVALID_HANDLE && mysql_errno(gDB) == 0 && gGarkots[slot][gkDbId] > 0)
        {
            new q[220];
            mysql_format(gDB, q, sizeof(q),
                "UPDATE `dynamic_garkot` SET `spawn_x`=%f,`spawn_y`=%f,`spawn_z`=%f,`spawn_a`=%f WHERE `id`=%d",
                sx, sy, sz, sa, gGarkots[slot][gkDbId]);
            mysql_tquery(gDB, q);
        }
        SendClientMessage(playerid, 0x22C55EFF, "[GARKOT] Titik spawn keluar kendaraan berhasil diperbarui!");
        return true;
    }
    if (!strcmp(cmd, "/editgarkot", true))
    {
        if (PlayerData[playerid][pAdminLevel] < STAFF_ADMIN)
            return SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] Akses ditolak."), true;
        new slot = -1;
        if (strlen(params) > 0)
        {
            new id = strval(params);
            slot = FindGarkotSlotByDbId(id);
            if (slot == -1 && id >= 1 && id <= MAX_GARKOT && gGarkots[id - 1][gkActive]) slot = id - 1;
        }
        else slot = FindNearestGarkot(playerid, 8.0);
        if (slot == -1)
            return SendClientMessage(playerid, 0xEF4444FF, "[GARKOT] Gunakan: /editgarkot [id] (lihat /garkotlist) atau berdiri dekat garkot."), true;
        StartPosEditor(playerid, EDIT_TYPE_GARKOT, slot);
        return true;
    }
    if (!strcmp(cmd, "/delgarkot", true))
    {
        if (PlayerData[playerid][pAdminLevel] < STAFF_ADMIN)
            return SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] Akses ditolak."), true;
        new id = strval(params);
        new slot = FindGarkotSlotByDbId(id);
        if (slot == -1 && id >= 1 && id <= MAX_GARKOT && gGarkots[id - 1][gkActive]) slot = id - 1;
        if (slot == -1)
            return SendClientMessage(playerid, 0xEF4444FF, "[GARKOT] ID garkot tidak ditemukan."), true;
        if (gGarkots[slot][gkPickupId] != INVALID_OBJECT_ID && gGarkots[slot][gkPickupId] != -1) DestroyObject(gGarkots[slot][gkPickupId]);
        if (gGarkots[slot][gkSpawnObjId] != INVALID_OBJECT_ID && gGarkots[slot][gkSpawnObjId] != -1) DestroyObject(gGarkots[slot][gkSpawnObjId]);
        if (gGarkots[slot][gkLabel] != Text3D:INVALID_3DTEXT_ID) Delete3DTextLabel(gGarkots[slot][gkLabel]);
        if (gDB != MYSQL_INVALID_HANDLE && mysql_errno(gDB) == 0 && gGarkots[slot][gkDbId] > 0)
        {
            new q[128];
            mysql_format(gDB, q, sizeof(q), "UPDATE `player_vehicles` SET `garkot_id`=0 WHERE `garkot_id`=%d", gGarkots[slot][gkDbId]);
            mysql_tquery(gDB, q);
            mysql_format(gDB, q, sizeof(q), "DELETE FROM `dynamic_garkot` WHERE `id`=%d", gGarkots[slot][gkDbId]);
            mysql_tquery(gDB, q);
        }
        gGarkots[slot][gkActive] = false;
        gGarkots[slot][gkDbId] = 0;
        gGarkots[slot][gkPickupId] = INVALID_OBJECT_ID;
        gGarkots[slot][gkSpawnObjId] = INVALID_OBJECT_ID;
        gGarkots[slot][gkLabel] = Text3D:INVALID_3DTEXT_ID;
        SendClientMessage(playerid, 0x22C55EFF, "[GARKOT] Dynamic garkot berhasil dihapus!");
        return true;
    }
    if (!strcmp(cmd, "/garkotlist", true))
    {
        SendClientMessage(playerid, 0x38BDF8FF, "=== Daftar Dynamic Garkot ===");
        new msg[128], cnt = 0;
        for (new i = 0; i < MAX_GARKOT; i++)
        {
            if (!gGarkots[i][gkActive]) continue;
            format(msg, sizeof(msg), "ID %d | %s (%.1f, %.1f, %.1f)",
                gGarkots[i][gkDbId] > 0 ? gGarkots[i][gkDbId] : (i + 1),
                gGarkots[i][gkName], gGarkots[i][gkX], gGarkots[i][gkY], gGarkots[i][gkZ]);
            SendClientMessage(playerid, 0xFFFFFFFF, msg);
            cnt++;
        }
        if (!cnt) SendClientMessage(playerid, 0x94A3B8FF, "Belum ada dynamic garkot.");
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
        GivePlayerCash(playerid, -cost);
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
        new slot = FindPlayerVehSlotByVid(playerid, vid);
        if (slot != -1) SavePlayerVehSlotToDB(playerid, slot, true);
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
