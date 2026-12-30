// =====================================================================
// Xyron Roleplay — WIB Clock, Dynamic Weather, Safe/Red Zones & Needs
// =====================================================================

stock GetWibTimestamp()
{
    return gettime() + WIB_OFFSET_SECONDS;
}

stock GetWibHour()
{
    return (GetWibTimestamp() / 3600) % 24;
}

stock GetWibMinute()
{
    return (GetWibTimestamp() / 60) % 60;
}

stock IsPlayerInSafeZone(playerid, zoneName[] = "", nameSize = 0)
{
    new Float:px, Float:py, Float:pz;
    GetPlayerPos(playerid, px, py, pz);
    for (new i = 0; i < sizeof(gZones); i++)
    {
        if (gZones[i][zIsSafe] && VectorSize(px - gZones[i][zX], py - gZones[i][zY], pz - gZones[i][zZ]) <= gZones[i][zRadius])
        {
            if (nameSize > 0) format(zoneName, nameSize, "%s", gZones[i][zName]);
            return true;
        }
    }
    return false;
}

stock IsPlayerInRedZone(playerid, zoneName[] = "", nameSize = 0)
{
    new Float:px, Float:py, Float:pz;
    GetPlayerPos(playerid, px, py, pz);
    for (new i = 0; i < sizeof(gZones); i++)
    {
        if (!gZones[i][zIsSafe] && VectorSize(px - gZones[i][zX], py - gZones[i][zY], pz - gZones[i][zZ]) <= gZones[i][zRadius])
        {
            if (nameSize > 0) format(zoneName, nameSize, "%s", gZones[i][zName]);
            return true;
        }
    }
    return false;
}

stock GetWeatherLabel(wid, out[], size = sizeof(out))
{
    for (new i = 0; i < sizeof(gWeatherCycle); i++)
    {
        if (gWeatherCycle[i] == wid)
        {
            format(out, size, "%s", gWeatherNames[i]);
            return;
        }
    }
    format(out, size, "Cerah");
}

public SyncWorldCef(playerid)
{
    if (!IsPlayerConnected(playerid)) return;
    new curLbl[32], nextLbl[32], curZoneName[32], zoneType[16], json[256];
    GetWeatherLabel(gCurrentWeatherId, curLbl, sizeof(curLbl));
    GetWeatherLabel(gNextWeatherId, nextLbl, sizeof(nextLbl));
    if (IsPlayerInSafeZone(playerid, curZoneName, sizeof(curZoneName))) format(zoneType, sizeof(zoneType), "safe");
    else if (IsPlayerInRedZone(playerid, curZoneName, sizeof(curZoneName))) format(zoneType, sizeof(zoneType), "red");
    else { format(zoneType, sizeof(zoneType), "normal"); format(curZoneName, sizeof(curZoneName), "Los Santos"); }

    format(json, sizeof(json),
        "{\"wibTs\":%d,\"hour\":%d,\"min\":%d,\"weatherId\":%d,\"weather\":\"%s\",\"nextWeather\":\"%s\",\"zoneType\":\"%s\",\"zoneName\":\"%s\",\"maintenance\":%s}",
        GetWibTimestamp(), GetWibHour(), GetWibMinute(),
        gCurrentWeatherId, curLbl, nextLbl, zoneType, curZoneName,
        gMaintenanceMode ? "true" : "false");
    SendApkCefPacket(playerid, EV_WORLD_SYNC, json);
}

stock SyncWorldCefAll()
{
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (IsPlayerConnected(i) && PlayerData[i][pLoggedIn]) SyncWorldCef(i);
    }
}

public OnDynamicWorldTick()
{
    new hour = GetWibHour();
    SetWorldTime(hour);

    gWeatherTickCount++;
    if (gWeatherTickCount >= 12) // ganti cuaca tiap ~12 menit
    {
        gWeatherTickCount = 0;
        gCurrentWeatherId = gNextWeatherId;
        new idx = random(sizeof(gWeatherCycle));
        gNextWeatherId = gWeatherCycle[idx];
        SetWeather(gCurrentWeatherId);
        new lbl[32], msg[112];
        GetWeatherLabel(gCurrentWeatherId, lbl, sizeof(lbl));
        format(msg, sizeof(msg), "[BMKG XYRON] Cuaca kota kini: %s (%02d:%02d WIB).", lbl, hour, GetWibMinute());
        SendClientMessageToAll(0x38BDF8FF, msg);
    }
    SyncWorldCefAll();
    return 1;
}

stock ApplyRealNeedsEffects(playerid)
{
    if (!IsPlayerConnected(playerid) || !PlayerData[playerid][pLoggedIn] || pDowned[playerid]) return;
    new Float:hp;
    GetPlayerHealth(playerid, hp);

    if (PlayerData[playerid][pHunger] <= 0 || PlayerData[playerid][pThirst] <= 0)
    {
        new Float:newHp = hp - 5.0;
        if (newHp < 5.0) newHp = 5.0;
        SetPlayerHealth(playerid, newHp);
        SendClientMessage(playerid, 0xEF4444FF, "[KEBUTUHAN] HP turun karena kelaparan/dehidrasi! Segera makan & minum.");
    }
    if (PlayerData[playerid][pSleep] <= 5)
    {
        ApplyAnimation(playerid, "CRACK", "crckidle2", 4.1, false, false, false, false, 3500);
        SendClientMessage(playerid, 0xF59E0BFF, "[KEBUTUHAN] Kamu terlalu mengantuk & lemas! Istirahat atau minum kopi.");
    }
    if (PlayerData[playerid][pStress] >= 85)
    {
        SendClientMessage(playerid, 0xA855F7FF, "[KEBUTUHAN] Tingkat stres tinggi! Tenangkan diri di pantai atau ngobrol.");
    }
}
