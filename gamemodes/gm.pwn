/*
 * Xyron Roleplay — Open.MP Gamemode dengan Dukungan CEF
 * Kompatibel dengan:
 *   - SAMPMobileCef.inc (Denis Akazuki v1.0.0)
 *   - Direct APK Bridge ID_CUSTOM_CEF (Packet 252) pada Samp-Launcher-Projek-Akhir
 *   - Perintah RadialMenu, Inventory 30-slot + Ground Drops, Phone Apps, Dokumen RP, Kendaraan, & GPS
 */

#include <open.mp>
#include "qawno/include/Pawn.RakNet.inc"
#include <json>
#include <gvar>
#include <SAMPMobileCef>
#tryinclude <a_mysql>
#if !defined mysql_included
    #include "qawno/include/a_mysql.inc"
#endif

// ======================== KONFIGURASI ========================
#define SERVER_NAME         "Xyron Roleplay | Open.MP CEF"
#define SERVER_VERSION      "1.0.0"

// Spawn default: Bandara Los Santos (LSIA)
#define DEFAULT_SPAWN_X     1642.5931
#define DEFAULT_SPAWN_Y     -2241.2385
#define DEFAULT_SPAWN_Z     13.5468
#define DEFAULT_SPAWN_A     0.0

// Packet ID untuk bridge APK langsung (cocok dengan netgame.cpp / sistemas.cpp: ID_CUSTOM_CEF = 252)
#define PKT_CUSTOM_CEF      252
// Packet ID untuk SAMPMobileCef.inc (dipisah agar tidak bentrok dengan 252)
#define CEF_MOBILE_PKT_ID   253
#define CEF_HUD_URL         "https://example.com/ui/index.html" // Ganti dengan URL hosting server_assets/ui/index.html

// Event ID bridge ID_CUSTOM_CEF (252)
#define EV_HUD_SYNC         1
#define EV_INV_SYNC         2
#define EV_PHONE_SYNC       3
#define EV_DOC_SHOW         4
#define EV_VEH_STATUS       5
#define EV_GPS_SET          6
#define EV_NOTIFY           7
#define EV_WEAPON_WHEEL     8
#define EV_UI_OPEN          9
#define EV_INV_DROP         10
#define EV_INV_PICKUP       11
#define EV_INV_GIVE         12
#define EV_NEARBY_PLAYERS   13
#define EV_INV_USE          14
#define EV_BANK_DATA        15
#define EV_BANK_ACTION      16
#define EV_TAXI_ORDER       17
#define EV_TAXI_LIST        18
#define EV_TAXI_ACTION      19
#define EV_TAXI_DUTY        20
#define EV_TWT_FEED         21
#define EV_TWT_POST         22
#define EV_AIRDROP          23
#define EV_SHOP_OPEN        24
#define EV_SHOP_BUY         25
#define EV_DATA_SYNC        26
#define EV_DATA_TICK        27
#define EV_DATA_DENIED      28
#define EV_FACTION_SYNC     29
#define EV_ATM_OPEN         30
#define EV_GOJEK_ACTION     31
#define EV_DATA_WIFI        32
#define EV_CALL_ACTION      33
#define EV_CHAT_SEND        34
#define EV_ADMIN_SYNC       35

// ======================== KUOTA DATA & WIFI ========================
#define WIFI_REQUIRE_PROPERTY false
#define DATA_EXPIRE_DAYS      0
#define DEFAULT_DATA_KB       512000 // 500 MB bonus awal
#define MAX_ATMS              30
#define MAX_WIFI_ZONES        8

// Faction IDs
#define FACTION_NONE          0
#define FACTION_POLICE        1
#define FACTION_EMS           2
#define FACTION_GOV           3
#define FACTION_PEDAGANG      4
#define FACTION_GOJEK         5
#define FACTION_MEKANIK       6

// Satu tabel biaya kuota (KB) - mudah diubah
enum eDataCostTable
{
    COST_CHAT_TEXT,
    COST_SEND_PHOTO,
    COST_VOICENOTE_SEC,
    COST_CALL_SEC,
    COST_VC_SEC,
    COST_YT_144_MIN,
    COST_YT_360_MIN,
    COST_YT_720_MIN,
    COST_YT_1080_MIN,
    COST_YT_LOAD,
    COST_X_REFRESH,
    COST_X_POST,
    COST_X_PHOTO,
    COST_GOJEK_ORDER,
    COST_GOJEK_TRACK_MIN,
    COST_BANK_OPEN,
    COST_BANK_ACTION,
    COST_GPS_OPEN,
    COST_GPS_NAV_MIN,
    COST_GPS_SEARCH
};

new const gDataCost[eDataCostTable] = {
    3,     // COST_CHAT_TEXT (WA / DM X)
    250,   // COST_SEND_PHOTO
    3,     // COST_VOICENOTE_SEC
    7,     // COST_CALL_SEC (VoIP ~0.4 MB/mnt)
    100,   // COST_VC_SEC (Video call ~6 MB/mnt)
    1024,  // COST_YT_144_MIN (1 MB/mnt)
    4096,  // COST_YT_360_MIN (4 MB/mnt)
    14336, // COST_YT_720_MIN (14 MB/mnt)
    28672, // COST_YT_1080_MIN (28 MB/mnt)
    150,   // COST_YT_LOAD (beranda/cari)
    40,    // COST_X_REFRESH
    4,     // COST_X_POST
    300,   // COST_X_PHOTO
    8,     // COST_GOJEK_ORDER
    10,    // COST_GOJEK_TRACK_MIN
    20,    // COST_BANK_OPEN
    5,     // COST_BANK_ACTION
    120,   // COST_GPS_OPEN
    80,    // COST_GPS_NAV_MIN
    10     // COST_GPS_SEARCH
};

enum eDataPack
{
    dpId[16],
    dpName[24],
    dpKb,
    dpPrice
};

static const gDataPacks[][eDataPack] = {
    {"data_500mb", "Paket Data 500 MB", 512000,   85000},
    {"data_1gb",   "Paket Data 1 GB",   1048576,  150000},
    {"data_3gb",   "Paket Data 3 GB",   3145728,  420000},
    {"data_10gb",  "Paket Data 10 GB",  10485760, 1250000}
};

enum eWifiZone
{
    wzName[32],
    Float:wzX,
    Float:wzY,
    Float:wzZ,
    Float:wzRadius
};

static const gWifiZones[][eWifiZone] = {
    {"WiFi Bandara LSIA",   1642.59, -2241.24, 13.55, 45.0},
    {"WiFi Tech Zone LS",   1466.20, -1742.50, 13.50, 35.0},
    {"WiFi Tech Zone East", 2407.10, -1386.40, 24.10, 35.0},
    {"WiFi Balai Kota",     1480.80, -1749.20, 15.40, 40.0},
    {"WiFi RS All Saints",  1178.90, -1323.50, 14.10, 35.0},
    {"WiFi Tech Zone SF",  -1980.80,   138.00, 27.70, 35.0},
    {"WiFi Tech Zone LV",   2104.50,  2257.60, 11.00, 35.0},
    {"WiFi Lounge Pedagang",2000.30, -1445.00, 13.55, 35.0}
};

enum eFactionDutySpot
{
    fdFaction,
    fdName[32],
    Float:fdX,
    Float:fdY,
    Float:fdZ,
    Float:fdIntX,
    Float:fdIntY,
    Float:fdIntZ,
    fdIntId,
    fdVw
};

static const gFactionSpots[][eFactionDutySpot] = {
    {FACTION_POLICE,   "Markas Polisi (SAPD)",     956.1,  2468.8, 10.9,  935.0, 2478.4,   23.2, 0,   0},
    {FACTION_EMS,      "Rumah Sakit (EMS)",       1919.5,   602.4, 10.8,  203.9,  -49.7, 1001.8, 1,  21},
    {FACTION_GOV,      "Balai Kota",              1122.8, -2037.0, 69.9, 2485.8,   27.7, 1069.7, 3,  31},
    {FACTION_PEDAGANG, "Pedagang Pantai",          494.0, -1816.7,  5.5, 1212.1,  -26.2, 1000.9, 3,  41},
    {FACTION_GOJEK,    "Basecamp Gojek/Grab",     1778.1, -1701.2, 13.5, 1778.1, -1701.2,   13.5, 0,   0},
    {FACTION_MEKANIK,  "Mekanik / Bengkel",        990.1,   501.7, 25.9,  990.1,   501.7,   25.9, 0,   0}
};

static const gFactionNames[][] = {
    "Warga",
    "Polisi (SAPD)",
    "Dokter (EMS)",
    "Pemerintah",
    "Pedagang",
    "Gojek / Grab",
    "Mekanik"
};

static const gFactionSalaries[] = {
    0,
    180000,
    175000,
    190000,
    120000,
    95000,
    130000
};

#define MAX_TWT_POSTS       20
#define MAX_BANK_HIST       8
#define MAX_AIRDROP_DIST    10.0

#define MAX_DROP_DIST       3.5
#define MAX_GIVE_DIST       4.0
#define MAX_HOOD_TRUNK_DIST 3.0

// Batas sistem
#define MAX_INV_SLOTS       30
#define MAX_HOTBAR_SLOTS    5
#define MAX_GROUND_DROPS    128
#define MAX_INV_WEIGHT_G    80000 // 80.00 KG
#define MAX_GROUND_WEIGHT_G 85000 // 85.00 KG
#define MAX_INVOICES        5
#define MAX_CONTACTS        10

// ID Dialog
enum
{
    DLG_REGISTER = 1000,
    DLG_LOGIN,
    DLG_INVENTORY,
    DLG_INV_ACTION,
    DLG_PHONE_MENU,
    DLG_BANK_MENU,
    DLG_BANK_DEPOSIT,
    DLG_BANK_WITHDRAW,
    DLG_BANK_TRANSFER,
    DLG_GPS_MENU,
    DLG_SHOP_MENU,
    DLG_FASHION_MENU,
    DLG_INVOICE_MENU,
    DLG_MY_VEHICLE,
    DLG_BAGASI,
    DLG_DOC_VIEW,
    DLG_CONTACTS_MENU,
    DLG_CONTACT_ADD,
    DLG_SMS_SEND,
    DLG_WA_MENU,
    DLG_WA_BROADCAST,
    DLG_MYSQL_GUEST,
    DLG_GARKOT_MAIN,
    DLG_GARKOT_TAKE,
    DLG_INSURANCE_MAIN,
    DLG_INSURANCE_CLAIM,
    DLG_INSURANCE_BUY,
    DLG_MYVEH_LIST,
    DLG_MYVEH_ACTION,
    DLG_WOUND_REPORT
};

// Tipe Item Inventory
enum
{
    ITEM_NONE = 0,
    ITEM_SANDWICH,
    ITEM_RADIO,
    ITEM_PHONE,
    ITEM_WATER,
    ITEM_ID_CARD,
    ITEM_MONEY,
    ITEM_HANDCUFFS,
    ITEM_REPAIRKIT,
    ITEM_LOCKPICK,
    ITEM_ROKOK,
    ITEM_KOREK,
    ITEM_KASUR,
    ITEM_KOPI,
    ITEM_PERBAN,
    ITEM_SENTER,
    ITEM_TABLET,
    ITEM_BOOMBOX,
    ITEM_POWERBANK,
    ITEM_SMARTWATCH,
    ITEM_KAMERA,
    ITEM_HEADSET
};

enum eItemMeta
{
    imName[24],
    imWeightG,
    imPrice
};

static const gItemMeta[][eItemMeta] =
{
    {"Kosong",         0,    0},
    {"Roti Lapis",     200,  20000},
    {"Radio HT",       500,  250000},
    {"Ponsel",         200,  1500000},
    {"Air Putih",      500,  10000},
    {"KTP / ID",       50,   0},
    {"Uang",           0,    1},
    {"Borgol",         750,  350000},
    {"Repair Kit",     1000, 250000},
    {"Lockpick",       100,  120000},
    {"Rokok",          50,   25000},
    {"Korek Api",      30,   5000},
    {"Kasur Lipat",    2500, 150000},
    {"Kopi Panas",     250,  15000},
    {"Perban",         100,  35000},
    {"Senter",         300,  45000},
    {"Tablet",         500,  3500000},
    {"Boombox",        2000, 750000},
    {"Powerbank",      250,  180000},
    {"Smartwatch",     100,  650000},
    {"Kamera Digital", 400,  900000},
    {"Headset Gaming", 350,  420000}
};

// Destinasi GPS utama (LS / SF / LV)
enum eGpsDest
{
    gName[32],
    Float:gX,
    Float:gY,
    Float:gZ
};

static const gGpsPlaces[][eGpsDest] =
{
    {"Markas Polisi (SAPD)",     956.1,   2468.8, 10.9},
    {"Rumah Sakit (EMS)",       1919.5,    602.4, 10.8},
    {"Balai Kota",              1122.8,  -2037.0, 69.9},
    {"Pedagang Pantai",          494.0,  -1816.7,  5.5},
    {"Mekanik / Bengkel",        990.1,    501.7, 25.9},
    {"Basecamp Gojek/Grab",     1778.1,  -1701.2, 13.5},
    {"Bank Asia Afrika Pusat",  1461.2,  -1012.0, 26.8},
    {"Kantor Asuransi Pusat",   1449.5,  -1011.2, 26.8},
    {"Toko Gadget East LS",     2407.1,  -1386.4, 24.1},
    {"Bandara Los Santos",      1642.6,  -2241.2, 13.5}
};

// ======================== STRUKTUR DATA ========================
new MySQL:gDB = MYSQL_INVALID_HANDLE;

enum ePlayerData
{
    pDbId,
    bool:pLoggedIn,
    bool:pRegistered,
    pPassHash[65],
    pSalt[17],
    pMoney,
    pBank,
    pSkin,
    pScore,
    Float:pPosX,
    Float:pPosY,
    Float:pPosZ,
    Float:pPosA,
    pPhoneNumber[16],
    pRadioFreq,
    bool:pRadioOn,
    pHunger,
    pThirst,
    pSleep,
    pStress,
    bool:pHasKTA,
    bool:pHasBPJS,
    bool:pHasSKS,
    bool:pHandcuffed,
    bool:pGpsActive,
    Float:pGpsX,
    Float:pGpsY,
    Float:pGpsZ,
    pCallTarget,
    pSelectedInvSlot,
    pPersonalVeh,
    pPersonalVehModel,
    bool:pFashionOn,
    pFashionSlot,
    pInvoiceCount,
    pInvoiceAmount[MAX_INVOICES],
    pContactCount,
    pInvType[MAX_INV_SLOTS],
    pInvQty[MAX_INV_SLOTS],
    pDataKB,
    pDataMaxKB,
    bool:pWifiEnabled,
    bool:pDataDirty,
    bool:pWarnedLowData,
    pDataLastTick,
    pDataUsedWA,
    pDataUsedX,
    pDataUsedYT,
    pDataUsedGojek,
    pDataUsedBank,
    pDataUsedGps,
    pDataUsedCall,
    pDataUsedVC,
    pFaction,
    pFactionRank,
    bool:pFactionDuty,
    pAdminLevel,
    bool:pAdminDuty,
    bool:pCallIsVideo,
    pActiveCallSec
};

new PlayerData[MAX_PLAYERS][ePlayerData];
new pInvoiceReason[MAX_PLAYERS][MAX_INVOICES][32];
new pInvoiceDbId[MAX_PLAYERS][MAX_INVOICES];
new pContactName[MAX_PLAYERS][MAX_CONTACTS][24];
new pContactNum[MAX_PLAYERS][MAX_CONTACTS][16];

enum eGroundDrop
{
    bool:gdActive,
    gdItemType,
    gdQty,
    Float:gdX,
    Float:gdY,
    Float:gdZ,
    gdPickupId,
    Text3D:gdLabel
};

new GroundDrops[MAX_GROUND_DROPS][eGroundDrop];

// ======================== GOJEK / TAXI, TWT, BANK, TOKO ========================
new bool:pTaxiDuty[MAX_PLAYERS];
new bool:pTaxiOrdering[MAX_PLAYERS];
new pTaxiNote[MAX_PLAYERS][64];
new Float:pTaxiOrderX[MAX_PLAYERS];
new Float:pTaxiOrderY[MAX_PLAYERS];
new Float:pTaxiOrderZ[MAX_PLAYERS];
new pTaxiDriver[MAX_PLAYERS];          // playerid driver yang menerima pesanan penumpang ini (-1 jika belum)
new pTaxiTargetPassenger[MAX_PLAYERS]; // playerid penumpang yang sedang dijemput driver ini (-1 jika kosong)
new bool:pTaxiRejected[MAX_PLAYERS][MAX_PLAYERS];
new pTaxiMode[MAX_PLAYERS][12]; // goride / gofood / gosend
new pTaxiItem[MAX_PLAYERS][40];
new Float:pTaxiDestX[MAX_PLAYERS];
new Float:pTaxiDestY[MAX_PLAYERS];
new Float:pTaxiDestZ[MAX_PLAYERS];

enum eDynamicAtm {
    bool:atmActive,
    atmDbId,
    Float:atmX,
    Float:atmY,
    Float:atmZ,
    Float:atmRZ,
    atmObjId,
    atmPickupId,
    Text3D:atmLabel
};
new gAtms[MAX_ATMS][eDynamicAtm];
new gDataSaveTimer = -1;
new gCallTimer = -1;
new gSalaryTimer = -1;

// ======================== MODULAR #INCLUDE SUBSYSTEMS ========================
#include "gamemodes/modules/config_ext.inc"


new gTwitCount = 0;
new gTwitId[MAX_TWT_POSTS];
new gTwitNextId = 1;
new gTwitAuthor[MAX_TWT_POSTS][MAX_PLAYER_NAME];
new gTwitText[MAX_TWT_POSTS][120];
new gTwitLikes[MAX_TWT_POSTS];

new pBankHistCount[MAX_PLAYERS];
new pBankHistTitle[MAX_PLAYERS][MAX_BANK_HIST][40];
new pBankHistAmt[MAX_PLAYERS][MAX_BANK_HIST];

enum eShopLoc {
    shName[32],
    bool:shElec,
    Float:shX,
    Float:shY,
    Float:shZ
};
// 14 Toko 24/7 + 4 Toko Elektronik (sinkron dengan peta GTA 5 di APK!)
static const gShopLocations[][eShopLoc] = {
    {"24/7 Idlewood",        false,  1929.5, -1776.2, 13.5},
    {"24/7 Vinewood",        false,  1315.4,  -898.6, 39.6},
    {"24/7 Mulholland",      false,  1352.3, -1759.2, 13.5},
    {"24/7 Commerce",        false,  1000.3,  -919.9, 42.3},
    {"24/7 Marina",          false,   811.4, -1616.0, 13.5},
    {"24/7 East Beach",      false,  2884.9, -1521.1, 11.1},
    {"24/7 Blueberry",       false,   254.9,   -55.0,  1.6},
    {"24/7 Palomino",        false,  2244.4,    -5.0, 26.5},
    {"24/7 Dillimore",       false,   662.2,  -573.3, 16.3},
    {"24/7 Angel Pine",      false, -2162.8, -2385.6, 30.6},
    {"24/7 SF Juniper",      false, -2442.7,   754.8, 35.2},
    {"24/7 SF Garcia",       false, -2225.4,   -80.2, 35.3},
    {"24/7 LV Strip",        false,  2194.6,  1991.0, 12.3},
    {"24/7 LV Creek",        false,  2884.8,  2453.2, 11.1},
    {"Tech Zone LS",         true,   1466.2, -1742.5, 13.5},
    {"Tech Zone Market",     true,   1124.2, -1489.0, 22.8},
    {"Tech Zone SF",         true,  -1980.8,   138.0, 27.7},
    {"Tech Zone LV",         true,   2104.5,  2257.6, 11.0},
    {"Tech Zone East LS",    true,   2407.1, -1386.4, 24.1},
    {"24/7 East LS CopyGM",  false,  2520.0, -1526.8, 22.5}
};

new gHudTimer = -1;
new gNeedsTimer = -1;

// ======================== FORWARD ========================
forward SyncAllPlayersHud();
forward DecayAllPlayersNeeds();
forward OnCefClientAction(playerid, const event_data[]);
forward OnAccountCheck(playerid);
forward OnAccountCreated(playerid);
forward OnAccountLoaded(playerid);
forward OnInventoryLoaded(playerid);
forward SaveDirtyDataQuota();
forward ProcessActiveCalls();
forward PayFactionSalaries();
forward OnAtmsLoaded();
forward OnAtmCreated(slot);
forward OnPlayerKeyStateChange(playerid, KEY:newkeys, KEY:oldkeys);
forward OnContactsLoaded(playerid);
forward OnInvoicesLoaded(playerid);

// ======================== HELPER UMUM ========================
stock FormatRupiah(amount, output[], size = sizeof(output))
{
    new tmp[24], len, i, j, neg;
    if (amount < 0)
    {
        neg = 1;
        amount = -amount;
    }
    format(tmp, sizeof(tmp), "%d", amount);
    len = strlen(tmp);

    output[0] = EOS;
    j = 0;
    if (neg && j < size - 1) output[j++] = '-';
    if (j + 3 < size)
    {
        output[j++] = 'R';
        output[j++] = 'p';
        output[j++] = ' ';
    }
    for (i = 0; i < len && j < size - 1; i++)
    {
        if (i > 0 && ((len - i) % 3) == 0 && j < size - 1)
        {
            output[j++] = '.';
        }
        output[j++] = tmp[i];
    }
    output[j] = EOS;
}

stock GetPlayerNameClean(playerid, name[], size = sizeof(name))
{
    GetPlayerName(playerid, name, size);
}

stock GenerateSalt(salt[], size = sizeof(salt))
{
    static const chars[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789";
    new clen = sizeof(chars) - 1;
    for (new i = 0; i < size - 1; i++)
    {
        salt[i] = chars[random(clen)];
    }
    salt[size - 1] = EOS;
}

stock GetPlayerInvWeightG(playerid)
{
    new total = 0;
    for (new i = 0; i < MAX_INV_SLOTS; i++)
    {
        new t = PlayerData[playerid][pInvType][i];
        if (t > ITEM_NONE && t < sizeof(gItemMeta))
        {
            total += gItemMeta[t][imWeightG] * PlayerData[playerid][pInvQty][i];
        }
    }
    return total;
}

stock FindFreeInvSlot(playerid)
{
    for (new i = 0; i < MAX_INV_SLOTS; i++)
    {
        if (PlayerData[playerid][pInvType][i] == ITEM_NONE || PlayerData[playerid][pInvQty][i] <= 0)
        {
            return i;
        }
    }
    return -1;
}

stock FindInvSlotByType(playerid, itemType)
{
    for (new i = 0; i < MAX_INV_SLOTS; i++)
    {
        if (PlayerData[playerid][pInvType][i] == itemType && PlayerData[playerid][pInvQty][i] > 0)
        {
            return i;
        }
    }
    return -1;
}

stock bool:AddPlayerItem(playerid, itemType, qty)
{
    if (itemType <= ITEM_NONE || itemType >= sizeof(gItemMeta) || qty <= 0) return false;
    new addWeight = gItemMeta[itemType][imWeightG] * qty;
    if (GetPlayerInvWeightG(playerid) + addWeight > MAX_INV_WEIGHT_G) return false;

    new slot = FindInvSlotByType(playerid, itemType);
    if (slot != -1)
    {
        PlayerData[playerid][pInvQty][slot] += qty;
        return true;
    }
    slot = FindFreeInvSlot(playerid);
    if (slot == -1) return false;
    PlayerData[playerid][pInvType][slot] = itemType;
    PlayerData[playerid][pInvQty][slot] = qty;
    return true;
}

stock bool:RemovePlayerItem(playerid, itemType, qty)
{
    new slot = FindInvSlotByType(playerid, itemType);
    if (slot == -1 || PlayerData[playerid][pInvQty][slot] < qty) return false;
    PlayerData[playerid][pInvQty][slot] -= qty;
    if (PlayerData[playerid][pInvQty][slot] <= 0)
    {
        PlayerData[playerid][pInvType][slot] = ITEM_NONE;
        PlayerData[playerid][pInvQty][slot] = 0;
    }
    return true;
}

stock GivePlayerCash(playerid, amount)
{
    PlayerData[playerid][pMoney] += amount;
    if (PlayerData[playerid][pMoney] < 0) PlayerData[playerid][pMoney] = 0;
    ResetPlayerMoney(playerid);
    GivePlayerMoney(playerid, PlayerData[playerid][pMoney]);
}

// Kirim paket JSON langsung ke APK (ID_CUSTOM_CEF = 252)
stock SendApkCefPacket(playerid, eventId, const json[])
{
    if (!IsPlayerConnected(playerid)) return;
    new len = strlen(json);
    if (len <= 0 || len > 1900) return;

    new BitStream:bs = BS_New();
    BS_WriteValue(
        bs,
        PR_UINT8, PKT_CUSTOM_CEF,
        PR_INT32, eventId,
        PR_UINT16, len,
        PR_STRING, json
    );
    PR_SendPacket(bs, playerid, PR_HIGH_PRIORITY, PR_RELIABLE_ORDERED);
    BS_Delete(bs);
}

stock SendApkNotify(playerid, const msg[])
{
    new escaped[160], json[220];
    strmid(escaped, msg, 0, strlen(msg), sizeof(escaped));
    for (new i = 0; escaped[i] != EOS; i++)
    {
        if (escaped[i] == '"' || escaped[i] == '\\') escaped[i] = '\'';
    }
    format(json, sizeof(json), "{\"message\":\"%s\"}", escaped);
    SendApkCefPacket(playerid, EV_NOTIFY, json);
}

stock SyncPlayerHud(playerid)
{
    if (!IsPlayerConnected(playerid) || !PlayerData[playerid][pLoggedIn]) return;
    new Float:hp, Float:armour, json[320];
    GetPlayerHealth(playerid, hp);
    GetPlayerArmour(playerid, armour);
    format(
        json, sizeof(json),
        "{\"money\":%d,\"bank\":%d,\"health\":%d,\"armour\":%d,\"hunger\":%d,\"thirst\":%d,\"sleep\":%d,\"stress\":%d,\"phone\":\"%s\",\"weapon\":%d,\"admin\":%d}",
        PlayerData[playerid][pMoney],
        PlayerData[playerid][pBank],
        floatround(hp),
        floatround(armour),
        PlayerData[playerid][pHunger],
        PlayerData[playerid][pThirst],
        PlayerData[playerid][pSleep],
        PlayerData[playerid][pStress],
        PlayerData[playerid][pPhoneNumber],
        GetPlayerWeapon(playerid),
        PlayerData[playerid][pAdminLevel]
    );
    SendApkCefPacket(playerid, EV_HUD_SYNC, json);

    if (CefIsPlayerHasLibrary(playerid))
    {
        CefSendEvent(playerid, "hud:sync", json);
    }
}

stock SyncPlayerInventoryCef(playerid)
{
    if (!IsPlayerConnected(playerid)) return;
    new json[1536], entry[80], count = 0;
    new Float:px, Float:py, Float:pz;
    GetPlayerPos(playerid, px, py, pz);

    format(json, sizeof(json), "{\"weightG\":%d,\"maxWeightG\":%d,\"money\":%d,\"items\":[",
           GetPlayerInvWeightG(playerid), MAX_INV_WEIGHT_G, PlayerData[playerid][pMoney]);
    for (new i = 0; i < MAX_INV_SLOTS; i++)
    {
        new t = PlayerData[playerid][pInvType][i];
        new q = PlayerData[playerid][pInvQty][i];
        if (t <= ITEM_NONE || t == ITEM_MONEY || q <= 0 || t >= sizeof(gItemMeta)) continue;
        if (count > 0) strcat(json, ",");
        format(entry, sizeof(entry), "{\"s\":%d,\"t\":%d,\"q\":%d}", i, t, q);
        if (strlen(json) + strlen(entry) + 32 < sizeof(json))
        {
            strcat(json, entry);
            count++;
        }
    }
    strcat(json, "],\"drops\":[");
    new dcount = 0;
    for (new i = 0; i < MAX_GROUND_DROPS; i++)
    {
        if (!GroundDrops[i][gdActive] || GroundDrops[i][gdQty] <= 0) continue;
        new Float:dist = VectorSize(px - GroundDrops[i][gdX], py - GroundDrops[i][gdY], pz - GroundDrops[i][gdZ]);
        if (dist > MAX_DROP_DIST) continue;
        if (dcount > 0) strcat(json, ",");
        format(entry, sizeof(entry), "{\"id\":%d,\"t\":%d,\"q\":%d,\"d\":%.1f}",
               i, GroundDrops[i][gdItemType], GroundDrops[i][gdQty], dist);
        if (strlen(json) + strlen(entry) + 8 < sizeof(json))
        {
            strcat(json, entry);
            dcount++;
        }
    }
    strcat(json, "]}");
    SendApkCefPacket(playerid, EV_INV_SYNC, json);
}

stock SyncNearbyPlayersCef(playerid)
{
    if (!IsPlayerConnected(playerid)) return;
    new json[1024], entry[96], name[MAX_PLAYER_NAME], count = 0;
    new Float:px, Float:py, Float:pz, Float:ox, Float:oy, Float:oz;
    GetPlayerPos(playerid, px, py, pz);

    format(json, sizeof(json), "{\"maxDist\":%.1f,\"players\":[", MAX_GIVE_DIST);
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (i == playerid || !IsPlayerConnected(i) || !PlayerData[i][pLoggedIn]) continue;
        if (GetPlayerVirtualWorld(i) != GetPlayerVirtualWorld(playerid)) continue;
        if (GetPlayerInterior(i) != GetPlayerInterior(playerid)) continue;
        GetPlayerPos(i, ox, oy, oz);
        new Float:dist = VectorSize(px - ox, py - oy, pz - oz);
        if (dist > MAX_GIVE_DIST) continue;
        GetPlayerName(i, name, sizeof(name));
        if (count > 0) strcat(json, ",");
        format(entry, sizeof(entry), "{\"id\":%d,\"name\":\"%s\",\"d\":%.1f}", i, name, dist);
        if (strlen(json) + strlen(entry) + 8 < sizeof(json))
        {
            strcat(json, entry);
            count++;
        }
    }
    strcat(json, "]}");
    SendApkCefPacket(playerid, EV_NEARBY_PLAYERS, json);
}

stock SyncInventoryNearPos(Float:x, Float:y, Float:z, Float:radius = 5.0)
{
    new Float:ox, Float:oy, Float:oz;
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (!IsPlayerConnected(i) || !PlayerData[i][pLoggedIn]) continue;
        GetPlayerPos(i, ox, oy, oz);
        if (VectorSize(x - ox, y - oy, z - oz) <= radius)
        {
            SyncPlayerInventoryCef(i);
        }
    }
}

stock GetVehiclePartDistance(playerid, vid, bool:isFront, &Float:outDist)
{
    new Float:vx, Float:vy, Float:vz, Float:va;
    new Float:sx, Float:sy, Float:sz;
    new Float:px, Float:py, Float:pz;
    GetVehiclePos(vid, vx, vy, vz);
    GetVehicleZAngle(vid, va);
    GetVehicleModelInfo(GetVehicleModel(vid), VEHICLE_MODEL_INFO_SIZE, sx, sy, sz);
    if (sy < 1.0) sy = 4.5;
    new Float:fx = -floatsin(va, degrees);
    new Float:fy = floatcos(va, degrees);
    new Float:halfLen = sy * 0.5;
    new Float:partX = isFront ? (vx + fx * halfLen) : (vx - fx * halfLen);
    new Float:partY = isFront ? (vy + fy * halfLen) : (vy - fy * halfLen);
    GetPlayerPos(playerid, px, py, pz);
    outDist = VectorSize(px - partX, py - partY, pz - vz);
    return 1;
}

stock GetNearestVehiclePart(playerid, bool:isFront, Float:maxPartDist = MAX_HOOD_TRUNK_DIST)
{
    new Float:bestDist = maxPartDist;
    new bestVid = INVALID_VEHICLE_ID;
    for (new v = 1; v < MAX_VEHICLES; v++)
    {
        if (!IsValidVehicle(v)) continue;
        new Float:d;
        GetVehiclePartDistance(playerid, v, isFront, d);
        if (d <= bestDist)
        {
            bestDist = d;
            bestVid = v;
        }
    }
    return bestVid;
}

stock UpdateGroundDropLabel(dropIdx)
{
    if (dropIdx < 0 || dropIdx >= MAX_GROUND_DROPS || !GroundDrops[dropIdx][gdActive]) return;
    if (GroundDrops[dropIdx][gdLabel] != Text3D:INVALID_3DTEXT_ID)
    {
        Delete3DTextLabel(GroundDrops[dropIdx][gdLabel]);
    }
    new labelText[128];
    format(labelText, sizeof(labelText), "{F59E0B}[DROP]\n{FFFFFF}%dx %s\n{AAAAAA}Buka Tas (/m) / /pickupitem",
           GroundDrops[dropIdx][gdQty], gItemMeta[GroundDrops[dropIdx][gdItemType]][imName]);
    GroundDrops[dropIdx][gdLabel] = Create3DTextLabel(labelText, 0xFFFFFFFF,
        GroundDrops[dropIdx][gdX], GroundDrops[dropIdx][gdY], GroundDrops[dropIdx][gdZ] + 0.45, 10.0, 0, false);
}

stock EscapeJsonSafe(const src[], dest[], destSize = sizeof(dest))
{
    new j = 0;
    for (new i = 0; src[i] != EOS && j < destSize - 2; i++)
    {
        new c = src[i];
        if (c == '"' || c == '\\')
        {
            if (j < destSize - 3) { dest[j++] = '\\'; dest[j++] = c; }
        }
        else if (c == '\n' || c == '\r')
        {
            dest[j++] = ' ';
        }
        else if (c >= 32)
        {
            dest[j++] = c;
        }
    }
    dest[j] = EOS;
}

stock AddBankHistory(playerid, const title[], amount)
{
    if (playerid < 0 || playerid >= MAX_PLAYERS) return;
    new maxIdx = (pBankHistCount[playerid] < MAX_BANK_HIST) ? pBankHistCount[playerid] : (MAX_BANK_HIST - 1);
    for (new i = maxIdx; i > 0; i--)
    {
        format(pBankHistTitle[playerid][i], 40, "%s", pBankHistTitle[playerid][i - 1]);
        pBankHistAmt[playerid][i] = pBankHistAmt[playerid][i - 1];
    }
    format(pBankHistTitle[playerid][0], 40, "%s", title);
    pBankHistAmt[playerid][0] = amount;
    if (pBankHistCount[playerid] < MAX_BANK_HIST) pBankHistCount[playerid]++;
}

stock SyncPlayerPhoneCef(playerid)
{
    if (!IsPlayerConnected(playerid)) return;
    new name[MAX_PLAYER_NAME], escName[64], json[256];
    GetPlayerName(playerid, name, sizeof(name));
    EscapeJsonSafe(name, escName, sizeof(escName));
    format(json, sizeof(json),
           "{\"name\":\"%s\",\"phone\":\"%s\",\"cash\":%d,\"bank\":%d,\"duty\":%s,\"serverTs\":%d,\"wibHour\":%d,\"wibMin\":%d,\"faction\":%d,\"icName\":\"%s\",\"sim\":%s}",
           escName, PlayerData[playerid][pPhoneNumber],
           PlayerData[playerid][pMoney], PlayerData[playerid][pBank],
           pTaxiDuty[playerid] ? "true" : "false",
           (gettime() + WIB_OFFSET_SECONDS), (((gettime() + WIB_OFFSET_SECONDS) / 3600) % 24), (((gettime() + WIB_OFFSET_SECONDS) / 60) % 60),
           PlayerData[playerid][pFaction], pIcName[playerid],
           (pHasSim[playerid] && pSimExpireTs[playerid] > gettime()) ? "true" : "false");
    SendApkCefPacket(playerid, EV_PHONE_SYNC, json);
}

stock GetBankCardDailyLimit(tier)
{
    switch (tier)
    {
        case 1: return 5000000;   // Classic Silver
        case 2: return 15000000;  // Gold Platinum
        case 3: return 30000000;  // Prioritas Emerald
    }
    return 0;
}

stock GetBankCardTierName(tier, out[], size = sizeof(out))
{
    switch (tier)
    {
        case 1: format(out, size, "Classic Silver");
        case 2: format(out, size, "Gold Platinum");
        case 3: format(out, size, "Prioritas Emerald");
        default: format(out, size, "-");
    }
}

stock bool:IsNearBankTeller(playerid)
{
    new Float:px, Float:py, Float:pz;
    GetPlayerPos(playerid, px, py, pz);
    for (new i = 0; i < sizeof(gBankTellerSpots); i++)
    {
        if (VectorSize(px - gBankTellerSpots[i][btX], py - gBankTellerSpots[i][btY], pz - gBankTellerSpots[i][btZ]) <= 2.0)
            return true;
    }
    return false;
}

stock SendBankResultCef(playerid, bool:ok, const txType[], amount, const refCode[], const msg[])
{
    new escT[32], escR[32], escM[140], json[420];
    EscapeJsonSafe(txType, escT, sizeof(escT));
    EscapeJsonSafe(refCode, escR, sizeof(escR));
    EscapeJsonSafe(msg, escM, sizeof(escM));
    format(json, sizeof(json),
        "{\"ok\":%s,\"type\":\"%s\",\"amount\":%d,\"ref\":\"%s\",\"msg\":\"%s\",\"bank\":%d,\"cash\":%d,\"accNum\":%d}",
        ok ? "true" : "false", escT, amount, escR, escM,
        PlayerData[playerid][pBank], PlayerData[playerid][pMoney], 270000 + PlayerData[playerid][pDbId]);
    SendApkCefPacket(playerid, EV_BANK_RESULT, json);
    return 1;
}

stock SyncPlayerBankCef(playerid)
{
    if (!IsPlayerConnected(playerid)) return;
    new today = gettime() / 86400;
    if (pBankDailyDay[playerid] != today)
    {
        pBankDailyDay[playerid] = today;
        pBankDailyUsed[playerid] = 0;
    }
    new ic[32], ucp[24], tierName[28], escIc[48], escUcp[36], escCard[32], escTier[36];
    if (strlen(pIcName[playerid]) > 0) format(ic, sizeof(ic), "%s", pIcName[playerid]);
    else GetPlayerName(playerid, ic, sizeof(ic));
    if (strlen(pUcpName[playerid]) > 0) format(ucp, sizeof(ucp), "%s", pUcpName[playerid]);
    else GetPlayerName(playerid, ucp, sizeof(ucp));
    GetBankCardTierName(pBankCardTier[playerid], tierName, sizeof(tierName));
    EscapeJsonSafe(ic, escIc, sizeof(escIc));
    EscapeJsonSafe(ucp, escUcp, sizeof(escUcp));
    EscapeJsonSafe(pBankCardNum[playerid], escCard, sizeof(escCard));
    EscapeJsonSafe(tierName, escTier, sizeof(escTier));

    new json[1600], entry[112], esc[64];
    format(json, sizeof(json),
        "{\"cash\":%d,\"bank\":%d,\"icName\":\"%s\",\"ucp\":\"%s\",\"accNum\":%d,\"hasCard\":%s,\"cardTier\":%d,\"cardName\":\"%s\",\"cardNum\":\"%s\",\"pinSet\":%s,\"dailyLimit\":%d,\"dailyUsed\":%d,\"hpDailyLimit\":2500000,\"tellerMode\":%s,\"pinVerified\":%s,\"wibTs\":%d,\"history\":[",
        PlayerData[playerid][pMoney], PlayerData[playerid][pBank],
        escIc, escUcp, 270000 + PlayerData[playerid][pDbId],
        pHasBankCard[playerid] ? "true" : "false",
        pBankCardTier[playerid], escTier, escCard,
        (strlen(pBankPin[playerid]) == 6) ? "true" : "false",
        GetBankCardDailyLimit(pBankCardTier[playerid]), pBankDailyUsed[playerid],
        pBankTellerSession[playerid] ? "true" : "false",
        pAtmPinOk[playerid] ? "true" : "false",
        GetWibTimestamp());
    for (new i = 0; i < pBankHistCount[playerid]; i++)
    {
        if (i > 0) strcat(json, ",");
        EscapeJsonSafe(pBankHistTitle[playerid][i], esc, sizeof(esc));
        format(entry, sizeof(entry), "{\"title\":\"%s\",\"amount\":%d}", esc, pBankHistAmt[playerid][i]);
        if (strlen(json) + strlen(entry) + 8 < sizeof(json)) strcat(json, entry);
    }
    strcat(json, "]}");
    SendApkCefPacket(playerid, EV_BANK_DATA, json);
}

stock SyncTaxiStateCef(playerid)
{
    if (!IsPlayerConnected(playerid)) return;
    new json[1280], entry[192], name[MAX_PLAYER_NAME], escNote[96];
    new Float:px, Float:py, Float:pz;
    GetPlayerPos(playerid, px, py, pz);

    new myStatus[16] = "idle";
    new myDriverId = pTaxiDriver[playerid];
    new myDriverName[MAX_PLAYER_NAME] = "";
    if (pTaxiOrdering[playerid])
    {
        if (myDriverId != -1 && IsPlayerConnected(myDriverId))
        {
            format(myStatus, sizeof(myStatus), "accepted");
            GetPlayerName(myDriverId, myDriverName, sizeof(myDriverName));
        }
        else format(myStatus, sizeof(myStatus), "waiting");
    }

    new targetPax = pTaxiTargetPassenger[playerid];
    new targetJson[192] = "null";
    if (targetPax != -1 && IsPlayerConnected(targetPax) && pTaxiOrdering[targetPax])
    {
        new tName[MAX_PLAYER_NAME];
        GetPlayerName(targetPax, tName, sizeof(tName));
        EscapeJsonSafe(pTaxiNote[targetPax], escNote, sizeof(escNote));
        new Float:tx, Float:ty, Float:tz;
        GetPlayerPos(targetPax, tx, ty, tz);
        new tMode[12];
        if (pTaxiMode[targetPax][0]) format(tMode, sizeof(tMode), "%s", pTaxiMode[targetPax]);
        else format(tMode, sizeof(tMode), "goride");
        format(targetJson, sizeof(targetJson),
               "{\"pid\":%d,\"name\":\"%s\",\"mode\":\"%s\",\"note\":\"%s\",\"x\":%.1f,\"y\":%.1f,\"z\":%.1f,\"d\":%.0f}",
               targetPax, tName, tMode, escNote, tx, ty, tz, VectorSize(px - tx, py - ty, pz - tz));
    }

    new canDutyStr[8], dutyStr[8];
    if (PlayerData[playerid][pFaction] == FACTION_GOJEK) format(canDutyStr, sizeof(canDutyStr), "true");
    else format(canDutyStr, sizeof(canDutyStr), "false");
    if (pTaxiDuty[playerid] && PlayerData[playerid][pFaction] == FACTION_GOJEK) format(dutyStr, sizeof(dutyStr), "true");
    else format(dutyStr, sizeof(dutyStr), "false");
    format(json, sizeof(json),
           "{\"canDuty\":%s,\"duty\":%s,\"myStatus\":\"%s\",\"myDriverId\":%d,\"myDriverName\":\"%s\",\"activeJob\":%s,\"orders\":[",
           canDutyStr, dutyStr, myStatus, myDriverId, myDriverName, targetJson);

    new count = 0;
    if (pTaxiDuty[playerid] && PlayerData[playerid][pFaction] == FACTION_GOJEK)
    {
        for (new i = 0; i < MAX_PLAYERS; i++)
        {
            if (i == playerid || !IsPlayerConnected(i) || !pTaxiOrdering[i]) continue;
            if (pTaxiDriver[i] != -1) continue;
            if (pTaxiRejected[playerid][i]) continue;
            GetPlayerName(i, name, sizeof(name));
            EscapeJsonSafe(pTaxiNote[i], escNote, sizeof(escNote));
            new Float:d = VectorSize(px - pTaxiOrderX[i], py - pTaxiOrderY[i], pz - pTaxiOrderZ[i]);
            if (count > 0) strcat(json, ",");
            new oMode[12];
            if (pTaxiMode[i][0]) format(oMode, sizeof(oMode), "%s", pTaxiMode[i]);
            else format(oMode, sizeof(oMode), "goride");
            format(entry, sizeof(entry),
                   "{\"pid\":%d,\"name\":\"%s\",\"mode\":\"%s\",\"phone\":\"%s\",\"note\":\"%s\",\"d\":%.0f,\"x\":%.1f,\"y\":%.1f,\"z\":%.1f}",
                   i, name, oMode, PlayerData[i][pPhoneNumber], escNote, d,
                   pTaxiOrderX[i], pTaxiOrderY[i], pTaxiOrderZ[i]);
            if (strlen(json) + strlen(entry) + 8 < sizeof(json))
            {
                strcat(json, entry);
                count++;
            }
        }
    }
    strcat(json, "]}");
    SendApkCefPacket(playerid, EV_TAXI_LIST, json);
}

stock BroadcastTaxiDrivers()
{
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (IsPlayerConnected(i) && PlayerData[i][pLoggedIn] && (pTaxiDuty[i] || pTaxiOrdering[i] || pTaxiTargetPassenger[i] != -1))
        {
            SyncTaxiStateCef(i);
        }
    }
}

stock SyncTwitFeedCef(playerid)
{
    if (!IsPlayerConnected(playerid)) return;
    new json[1792], entry[200], escTxt[140];
    strcat(json, "{\"posts\":[");
    new startIdx = (gTwitCount > 10) ? (gTwitCount - 10) : 0;
    new out = 0;
    for (new i = gTwitCount - 1; i >= startIdx; i--)
    {
        EscapeJsonSafe(gTwitText[i], escTxt, sizeof(escTxt));
        if (out > 0) strcat(json, ",");
        format(entry, sizeof(entry), "{\"id\":%d,\"author\":\"%s\",\"text\":\"%s\",\"likes\":%d}",
               gTwitId[i], gTwitAuthor[i], escTxt, gTwitLikes[i]);
        if (strlen(json) + strlen(entry) + 8 < sizeof(json))
        {
            strcat(json, entry);
            out++;
        }
    }
    strcat(json, "]}");
    SendApkCefPacket(playerid, EV_TWT_FEED, json);
}

stock BroadcastTwitFeed()
{
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (IsPlayerConnected(i) && PlayerData[i][pLoggedIn]) SyncTwitFeedCef(i);
    }
}

stock OpenShopUi(playerid, bool:isElec)
{
    new json[96];
    format(json, sizeof(json), "{\"mode\":\"%s\",\"cash\":%d}", isElec ? "elektronik" : "toko", PlayerData[playerid][pMoney]);
    SendApkCefPacket(playerid, EV_SHOP_OPEN, json);
}

stock SendOpenUi(playerid, const uiName[])
{
    new json[64];
    format(json, sizeof(json), "{\"ui\":\"%s\"}", uiName);
    SendApkCefPacket(playerid, EV_UI_OPEN, json);
}

stock SyncPlayerGpsCef(playerid, bool:active, Float:x, Float:y, Float:z, const label[])
{
    new json[192];
    format(json, sizeof(json), "{\"active\":%s,\"x\":%.2f,\"y\":%.2f,\"z\":%.2f,\"label\":\"%s\"}",
           active ? "true" : "false", x, y, z, label);
    SendApkCefPacket(playerid, EV_GPS_SET, json);
}

stock GetNearestVehicle(playerid, Float:maxDist = 6.0)
{
    new vid = GetPlayerVehicleID(playerid);
    if (vid != 0) return vid;

    new Float:px, Float:py, Float:pz, Float:vx, Float:vy, Float:vz;
    GetPlayerPos(playerid, px, py, pz);

    new bestVid = INVALID_VEHICLE_ID;
    new Float:bestDist = maxDist;
    for (new v = 1; v < MAX_VEHICLES; v++)
    {
        if (!IsValidVehicle(v)) continue;
        GetVehiclePos(v, vx, vy, vz);
        new Float:d = VectorSize(px - vx, py - vy, pz - vz);
        if (d < bestDist)
        {
            bestDist = d;
            bestVid = v;
        }
    }
    return bestVid;
}

stock GetNearestPlayer(playerid, Float:maxDist = 4.0)
{
    new Float:px, Float:py, Float:pz, Float:ox, Float:oy, Float:oz;
    GetPlayerPos(playerid, px, py, pz);

    new bestId = INVALID_PLAYER_ID;
    new Float:bestDist = maxDist;
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (i == playerid || !IsPlayerConnected(i) || !PlayerData[i][pLoggedIn]) continue;
        GetPlayerPos(i, ox, oy, oz);
        new Float:d = VectorSize(px - ox, py - oy, pz - oz);
        if (d < bestDist)
        {
            bestDist = d;
            bestId = i;
        }
    }
    return bestId;
}

stock CreateGroundDrop(itemType, qty, Float:x, Float:y, Float:z)
{
    for (new i = 0; i < MAX_GROUND_DROPS; i++)
    {
        if (GroundDrops[i][gdActive]) continue;
        GroundDrops[i][gdActive] = true;
        GroundDrops[i][gdItemType] = itemType;
        GroundDrops[i][gdQty] = qty;
        GroundDrops[i][gdX] = x;
        GroundDrops[i][gdY] = y;
        GroundDrops[i][gdZ] = z;
        new pickupModel = (itemType == ITEM_MONEY) ? 1212 : 1279;
        GroundDrops[i][gdPickupId] = CreatePickup(pickupModel, 1, x, y, z, 0);
        GroundDrops[i][gdLabel] = Text3D:INVALID_3DTEXT_ID;
        UpdateGroundDropLabel(i);
        return i;
    }
    return -1;
}

stock DestroyGroundDrop(dropIdx)
{
    if (dropIdx < 0 || dropIdx >= MAX_GROUND_DROPS || !GroundDrops[dropIdx][gdActive]) return;
    if (GroundDrops[dropIdx][gdPickupId] >= 0) DestroyPickup(GroundDrops[dropIdx][gdPickupId]);
    if (GroundDrops[dropIdx][gdLabel] != Text3D:INVALID_3DTEXT_ID) Delete3DTextLabel(GroundDrops[dropIdx][gdLabel]);
    GroundDrops[dropIdx][gdActive] = false;
    GroundDrops[dropIdx][gdPickupId] = -1;
    GroundDrops[dropIdx][gdLabel] = Text3D:INVALID_3DTEXT_ID;
}

stock TrimWhitespace(str[])
{
    new start = 0;
    while (str[start] == ' ' || str[start] == '\t' || str[start] == '\r' || str[start] == '\n') start++;
    if (start > 0)
    {
        new i = 0;
        while (str[start + i] != EOS) { str[i] = str[start + i]; i++; }
        str[i] = EOS;
    }
    new len = strlen(str);
    while (len > 0 && (str[len - 1] == ' ' || str[len - 1] == '\t' || str[len - 1] == '\r' || str[len - 1] == '\n'))
    {
        str[--len] = EOS;
    }
}

stock InitDatabaseTables(MySQL:handle)
{
    if (handle == MYSQL_INVALID_HANDLE || mysql_errno(handle) != 0) return;
    mysql_tquery(handle, "CREATE TABLE IF NOT EXISTS `accounts` (`id` INT UNSIGNED NOT NULL AUTO_INCREMENT, `username` VARCHAR(24) NOT NULL, `password` VARCHAR(64) NOT NULL, `salt` VARCHAR(16) NOT NULL, `money` INT NOT NULL DEFAULT 4500, `bank` INT NOT NULL DEFAULT 15000, `skin` INT NOT NULL DEFAULT 29, `score` INT NOT NULL DEFAULT 1, `pos_x` FLOAT NOT NULL DEFAULT 1642.5931, `pos_y` FLOAT NOT NULL DEFAULT -2241.2385, `pos_z` FLOAT NOT NULL DEFAULT 13.5468, `pos_a` FLOAT NOT NULL DEFAULT 0.0, `phone_number` VARCHAR(16) NOT NULL, `radio_freq` INT NOT NULL DEFAULT 100, `hunger` TINYINT UNSIGNED NOT NULL DEFAULT 90, `thirst` TINYINT UNSIGNED NOT NULL DEFAULT 90, `sleep` TINYINT UNSIGNED NOT NULL DEFAULT 95, `stress` TINYINT UNSIGNED NOT NULL DEFAULT 10, `has_kta` TINYINT(1) NOT NULL DEFAULT 1, `has_bpjs` TINYINT(1) NOT NULL DEFAULT 1, `has_sks` TINYINT(1) NOT NULL DEFAULT 1, `veh_model` INT NOT NULL DEFAULT 560, `data_kb` BIGINT NOT NULL DEFAULT 512000, `faction` TINYINT UNSIGNED NOT NULL DEFAULT 0, `faction_rank` TINYINT UNSIGNED NOT NULL DEFAULT 0, `admin_level` TINYINT UNSIGNED NOT NULL DEFAULT 0, `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, `last_login` TIMESTAMP NULL DEFAULT NULL, PRIMARY KEY (`id`), UNIQUE KEY `uq_accounts_username` (`username`), KEY `idx_accounts_phone` (`phone_number`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;");
    mysql_tquery(handle, "CREATE TABLE IF NOT EXISTS `dynamic_atms` (`id` INT UNSIGNED NOT NULL AUTO_INCREMENT, `x` FLOAT NOT NULL, `y` FLOAT NOT NULL, `z` FLOAT NOT NULL, `rz` FLOAT NOT NULL DEFAULT 0.0, PRIMARY KEY (`id`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;");
    mysql_tquery(handle, "ALTER TABLE `accounts` ADD COLUMN `data_kb` BIGINT NOT NULL DEFAULT 512000;");
    mysql_tquery(handle, "ALTER TABLE `accounts` ADD COLUMN `faction` TINYINT UNSIGNED NOT NULL DEFAULT 0;");
    mysql_tquery(handle, "ALTER TABLE `accounts` ADD COLUMN `faction_rank` TINYINT UNSIGNED NOT NULL DEFAULT 0;");
    mysql_tquery(handle, "CREATE TABLE IF NOT EXISTS `player_inventory` (`id` INT UNSIGNED NOT NULL AUTO_INCREMENT, `account_id` INT UNSIGNED NOT NULL, `slot` TINYINT UNSIGNED NOT NULL, `item_type` TINYINT UNSIGNED NOT NULL, `qty` INT UNSIGNED NOT NULL DEFAULT 1, PRIMARY KEY (`id`), UNIQUE KEY `uq_inv_account_slot` (`account_id`, `slot`), CONSTRAINT `fk_inv_account` FOREIGN KEY (`account_id`) REFERENCES `accounts` (`id`) ON DELETE CASCADE) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;");
    mysql_tquery(handle, "CREATE TABLE IF NOT EXISTS `player_contacts` (`id` INT UNSIGNED NOT NULL AUTO_INCREMENT, `account_id` INT UNSIGNED NOT NULL, `name` VARCHAR(24) NOT NULL, `phone_number` VARCHAR(16) NOT NULL, PRIMARY KEY (`id`), KEY `idx_contacts_account` (`account_id`), CONSTRAINT `fk_contacts_account` FOREIGN KEY (`account_id`) REFERENCES `accounts` (`id`) ON DELETE CASCADE) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;");
    mysql_tquery(handle, "CREATE TABLE IF NOT EXISTS `player_invoices` (`id` INT UNSIGNED NOT NULL AUTO_INCREMENT, `account_id` INT UNSIGNED NOT NULL, `reason` VARCHAR(32) NOT NULL, `amount` INT UNSIGNED NOT NULL DEFAULT 0, `paid` TINYINT(1) NOT NULL DEFAULT 0, `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, PRIMARY KEY (`id`), KEY `idx_invoices_account` (`account_id`), CONSTRAINT `fk_invoices_account` FOREIGN KEY (`account_id`) REFERENCES `accounts` (`id`) ON DELETE CASCADE) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;");
    mysql_tquery(handle, "CREATE TABLE IF NOT EXISTS `phone_messages` (`id` INT UNSIGNED NOT NULL AUTO_INCREMENT, `sender_name` VARCHAR(24) NOT NULL, `sender_number` VARCHAR(16) NOT NULL, `target_number` VARCHAR(16) NOT NULL DEFAULT '', `channel` ENUM('sms','wa','iklan','twt') NOT NULL DEFAULT 'sms', `message` VARCHAR(160) NOT NULL, `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, PRIMARY KEY (`id`), KEY `idx_messages_channel` (`channel`), KEY `idx_messages_target` (`target_number`)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;");
    InitDatabaseMigrations(handle);
    printf("[MYSQL] Inisialisasi struktur tabel database (IF NOT EXISTS) berhasil.");
}

stock MySQL:ConnectMySqlSafe(const iniPath[])
{
    new host[96] = "127.0.0.1", user[64] = "root", pass[128] = "", db[64] = "xyron_rp";
    new port = 3306;
    new bool:autoReconnect = true;

    new File:fh = fopen(iniPath, io_read);
    if (!fh && strcmp(iniPath, "mysql.ini", true) != 0) fh = fopen("mysql.ini", io_read);
    if (!fh) fh = fopen("scriptfiles/mysql.ini", io_read);
    if (fh)
    {
        new line[256], key[48], val[160];
        while (fread(fh, line))
        {
            TrimWhitespace(line);
            if (line[0] == EOS || line[0] == '#' || line[0] == ';') continue;
            new eq = strfind(line, "=");
            if (eq <= 0) continue;
            strmid(key, line, 0, eq, sizeof(key));
            strmid(val, line, eq + 1, strlen(line), sizeof(val));
            TrimWhitespace(key);
            TrimWhitespace(val);
            if (!strcmp(key, "hostname", true)) strmid(host, val, 0, strlen(val), sizeof(host));
            else if (!strcmp(key, "username", true)) strmid(user, val, 0, strlen(val), sizeof(user));
            else if (!strcmp(key, "password", true)) strmid(pass, val, 0, strlen(val), sizeof(pass));
            else if (!strcmp(key, "database", true)) strmid(db, val, 0, strlen(val), sizeof(db));
            else if (!strcmp(key, "port", true) || !strcmp(key, "server_port", true))
            {
                new parsed = strval(val);
                if (parsed > 0 && parsed < 65536) port = parsed;
            }
            else if (!strcmp(key, "auto_reconnect", true))
            {
                autoReconnect = (!strcmp(val, "true", true) || strval(val) == 1);
            }
        }
        fclose(fh);
    }
    else
    {
        printf("[MYSQL] Memuat %s dari folder root server...", iniPath);
        new MySQL:fb = mysql_connect_file(iniPath);
        if (fb == MYSQL_INVALID_HANDLE || mysql_errno(fb) != 0)
        {
            printf("[MYSQL] GAGAL fallback root %s! errno=%d (Tips: salin mysql.ini ke folder scriptfiles/mysql.ini jika password ada tanda '=')",
                   iniPath, mysql_errno(fb));
        }
        else
        {
            printf("[MYSQL] Berhasil terkoneksi via root %s!", iniPath);
            InitDatabaseTables(fb);
        }
        return fb;
    }

    new MySQLOpt:opt = mysql_init_options();
    mysql_set_option(opt, AUTO_RECONNECT, autoReconnect);
    mysql_set_option(opt, SERVER_PORT, port);
    mysql_set_option(opt, POOL_SIZE, 2);

    new MySQL:handle = mysql_connect(host, user, pass, db, opt);
    if (handle == MYSQL_INVALID_HANDLE || mysql_errno(handle) != 0)
    {
        printf("[MYSQL] GAGAL konek! errno=%d host=%s port=%d user=%s db=%s",
               mysql_errno(handle), host, port, user, db);
    }
    else
    {
        printf("[MYSQL] Berhasil terkoneksi! host=%s port=%d db=%s", host, port, db);
        InitDatabaseTables(handle);
    }
    return handle;
}

// ======================== SIMPAN & MUAT AKUN ========================
stock ResetPlayerData(playerid)
{
    PlayerData[playerid][pDbId] = 0;
    PlayerData[playerid][pLoggedIn] = false;
    PlayerData[playerid][pRegistered] = false;
    PlayerData[playerid][pPassHash][0] = EOS;
    PlayerData[playerid][pSalt][0] = EOS;
    PlayerData[playerid][pMoney] = 4500;
    PlayerData[playerid][pBank] = 15000;
    PlayerData[playerid][pSkin] = 29;
    PlayerData[playerid][pScore] = 1;
    PlayerData[playerid][pPosX] = DEFAULT_SPAWN_X;
    PlayerData[playerid][pPosY] = DEFAULT_SPAWN_Y;
    PlayerData[playerid][pPosZ] = DEFAULT_SPAWN_Z;
    PlayerData[playerid][pPosA] = DEFAULT_SPAWN_A;
    format(PlayerData[playerid][pPhoneNumber], 16, "0812-%04d", 1000 + random(8999));
    PlayerData[playerid][pRadioFreq] = 100;
    PlayerData[playerid][pRadioOn] = false;
    PlayerData[playerid][pHunger] = 90;
    PlayerData[playerid][pThirst] = 90;
    PlayerData[playerid][pSleep] = 95;
    PlayerData[playerid][pStress] = 10;
    PlayerData[playerid][pDataKB] = DEFAULT_DATA_KB;
    PlayerData[playerid][pDataMaxKB] = DEFAULT_DATA_KB;
    PlayerData[playerid][pWifiEnabled] = false;
    PlayerData[playerid][pDataDirty] = false;
    PlayerData[playerid][pWarnedLowData] = false;
    PlayerData[playerid][pDataLastTick] = 0;
    PlayerData[playerid][pDataUsedWA] = 0;
    PlayerData[playerid][pDataUsedX] = 0;
    PlayerData[playerid][pDataUsedYT] = 0;
    PlayerData[playerid][pDataUsedGojek] = 0;
    PlayerData[playerid][pDataUsedBank] = 0;
    PlayerData[playerid][pDataUsedGps] = 0;
    PlayerData[playerid][pDataUsedCall] = 0;
    PlayerData[playerid][pDataUsedVC] = 0;
    PlayerData[playerid][pFaction] = FACTION_NONE;
    PlayerData[playerid][pFactionRank] = 0;
    PlayerData[playerid][pFactionDuty] = false;
    PlayerData[playerid][pAdminLevel] = 0;
    PlayerData[playerid][pAdminDuty] = false;
    PlayerData[playerid][pCallIsVideo] = false;
    PlayerData[playerid][pActiveCallSec] = 0;
    format(pTaxiMode[playerid], 12, "goride");
    pTaxiItem[playerid][0] = EOS;
    PlayerData[playerid][pHasKTA] = true;
    PlayerData[playerid][pHasBPJS] = true;
    PlayerData[playerid][pHasSKS] = true;
    PlayerData[playerid][pHandcuffed] = false;
    PlayerData[playerid][pGpsActive] = false;
    PlayerData[playerid][pCallTarget] = INVALID_PLAYER_ID;
    PlayerData[playerid][pSelectedInvSlot] = -1;
    PlayerData[playerid][pPersonalVeh] = INVALID_VEHICLE_ID;
    PlayerData[playerid][pPersonalVehModel] = 560; // Sultan default
    PlayerData[playerid][pFashionOn] = false;
    PlayerData[playerid][pFashionSlot] = 1;

    // Default 1 invoice contoh
    PlayerData[playerid][pInvoiceCount] = 1;
    PlayerData[playerid][pInvoiceAmount][0] = 2500;
    pInvoiceDbId[playerid][0] = 0;
    format(pInvoiceReason[playerid][0], 32, "BPJS Kesehatan Bulanan");
    for (new i = 1; i < MAX_INVOICES; i++)
    {
        PlayerData[playerid][pInvoiceAmount][i] = 0;
        pInvoiceDbId[playerid][i] = 0;
        pInvoiceReason[playerid][i][0] = EOS;
    }

    // Kontak default
    PlayerData[playerid][pContactCount] = 2;
    format(pContactName[playerid][0], 24, "Layanan Polisi");
    format(pContactNum[playerid][0], 16, "110");
    format(pContactName[playerid][1], 24, "Rumah Sakit EMS");
    format(pContactNum[playerid][1], 16, "118");

    // Starter inventory (cocok dengan hotbar & tas di inventario/index.html)
    for (new i = 0; i < MAX_INV_SLOTS; i++)
    {
        PlayerData[playerid][pInvType][i] = ITEM_NONE;
        PlayerData[playerid][pInvQty][i] = 0;
    }
    PlayerData[playerid][pInvType][0] = ITEM_SANDWICH;  PlayerData[playerid][pInvQty][0] = 5;
    PlayerData[playerid][pInvType][1] = ITEM_RADIO;     PlayerData[playerid][pInvQty][1] = 1;
    PlayerData[playerid][pInvType][2] = ITEM_PHONE;     PlayerData[playerid][pInvQty][2] = 1;
    PlayerData[playerid][pInvType][3] = ITEM_WATER;     PlayerData[playerid][pInvQty][3] = 4;
    PlayerData[playerid][pInvType][4] = ITEM_ID_CARD;   PlayerData[playerid][pInvQty][4] = 1;
    PlayerData[playerid][pInvType][5] = ITEM_HANDCUFFS; PlayerData[playerid][pInvQty][5] = 1;
    PlayerData[playerid][pInvType][6] = ITEM_REPAIRKIT; PlayerData[playerid][pInvQty][6] = 1;
    PlayerData[playerid][pInvType][7] = ITEM_LOCKPICK;  PlayerData[playerid][pInvQty][7] = 3;

    pTaxiDuty[playerid] = false;
    pTaxiOrdering[playerid] = false;
    pTaxiNote[playerid][0] = EOS;
    pTaxiDriver[playerid] = -1;
    pTaxiTargetPassenger[playerid] = -1;
    for (new j = 0; j < MAX_PLAYERS; j++) pTaxiRejected[playerid][j] = false;
    pBankHistCount[playerid] = 0;
}

stock LogPhoneMessage(const senderName[], const senderNum[], const targetNum[], const channel[], const msg[])
{
    if (gDB == MYSQL_INVALID_HANDLE || mysql_errno(gDB) != 0) return;
    new q[384];
    mysql_format(gDB, q, sizeof(q),
        "INSERT INTO `phone_messages` (`sender_name`,`sender_number`,`target_number`,`channel`,`message`) VALUES ('%e','%e','%e','%e','%e')",
        senderName, senderNum, targetNum, channel, msg);
    mysql_tquery(gDB, q);
}

stock SaveAccount(playerid)
{
    if (!PlayerData[playerid][pLoggedIn] || PlayerData[playerid][pDbId] <= 0) return;
    if (gDB == MYSQL_INVALID_HANDLE || mysql_errno(gDB) != 0) return;

    if (IsPlayerConnected(playerid))
    {
        new PLAYER_STATE:pstate = GetPlayerState(playerid);
        if (pstate == PLAYER_STATE_ONFOOT || pstate == PLAYER_STATE_DRIVER || pstate == PLAYER_STATE_PASSENGER)
        {
            GetPlayerPos(playerid, PlayerData[playerid][pPosX], PlayerData[playerid][pPosY], PlayerData[playerid][pPosZ]);
            GetPlayerFacingAngle(playerid, PlayerData[playerid][pPosA]);
        }
    }

    new q[640];
    mysql_format(gDB, q, sizeof(q),
        "UPDATE `accounts` SET `money`=%d,`bank`=%d,`skin`=%d,`score`=%d,`pos_x`=%f,`pos_y`=%f,`pos_z`=%f,`pos_a`=%f,`phone_number`='%e',`radio_freq`=%d,`hunger`=%d,`thirst`=%d,`sleep`=%d,`stress`=%d,`has_kta`=%d,`has_bpjs`=%d,`has_sks`=%d,`veh_model`=%d,`data_kb`=%d,`faction`=%d,`faction_rank`=%d,`admin_level`=%d,`last_login`=NOW() WHERE `id`=%d",
        PlayerData[playerid][pMoney],
        PlayerData[playerid][pBank],
        PlayerData[playerid][pSkin],
        PlayerData[playerid][pScore],
        PlayerData[playerid][pPosX],
        PlayerData[playerid][pPosY],
        PlayerData[playerid][pPosZ],
        PlayerData[playerid][pPosA],
        PlayerData[playerid][pPhoneNumber],
        PlayerData[playerid][pRadioFreq],
        PlayerData[playerid][pHunger],
        PlayerData[playerid][pThirst],
        PlayerData[playerid][pSleep],
        PlayerData[playerid][pStress],
        PlayerData[playerid][pHasKTA] ? 1 : 0,
        PlayerData[playerid][pHasBPJS] ? 1 : 0,
        PlayerData[playerid][pHasSKS] ? 1 : 0,
        PlayerData[playerid][pPersonalVehModel],
        PlayerData[playerid][pDataKB],
        PlayerData[playerid][pFaction],
        PlayerData[playerid][pFactionRank],
        PlayerData[playerid][pAdminLevel],
        PlayerData[playerid][pDbId]);
    mysql_tquery(gDB, q);

    // Sinkronkan inventory pemain ke tabel player_inventory
    mysql_format(gDB, q, sizeof(q), "DELETE FROM `player_inventory` WHERE `account_id`=%d", PlayerData[playerid][pDbId]);
    mysql_tquery(gDB, q);

    for (new i = 0; i < MAX_INV_SLOTS; i++)
    {
        new t = PlayerData[playerid][pInvType][i];
        new qty = PlayerData[playerid][pInvQty][i];
        if (t > ITEM_NONE && qty > 0)
        {
            mysql_format(gDB, q, sizeof(q),
                "INSERT INTO `player_inventory` (`account_id`,`slot`,`item_type`,`qty`) VALUES (%d,%d,%d,%d)",
                PlayerData[playerid][pDbId], i, t, qty);
            mysql_tquery(gDB, q);
        }
    }
}

forward OnLoginCameraTimer(playerid);
public OnLoginCameraTimer(playerid)
{
    if (!IsPlayerConnected(playerid) || PlayerData[playerid][pLoggedIn]) return 1;
    SetPlayerInterior(playerid, 0);
    SetPlayerVirtualWorld(playerid, 0);
    SetPlayerCameraPos(playerid, DEFAULT_SPAWN_X + 18.0, DEFAULT_SPAWN_Y + 20.0, DEFAULT_SPAWN_Z + 12.0);
    SetPlayerCameraLookAt(playerid, DEFAULT_SPAWN_X, DEFAULT_SPAWN_Y, DEFAULT_SPAWN_Z + 1.0);
    return 1;
}

stock SetLoginCamera(playerid)
{
    SetPlayerInterior(playerid, 0);
    SetPlayerVirtualWorld(playerid, 0);
    SetPlayerCameraPos(playerid, DEFAULT_SPAWN_X + 18.0, DEFAULT_SPAWN_Y + 20.0, DEFAULT_SPAWN_Z + 12.0);
    SetPlayerCameraLookAt(playerid, DEFAULT_SPAWN_X, DEFAULT_SPAWN_Y, DEFAULT_SPAWN_Z + 1.0);
}

forward OnPostSpawnUnfreeze(playerid, clearAnim);
public OnPostSpawnUnfreeze(playerid, clearAnim)
{
    if (!IsPlayerConnected(playerid) || !PlayerData[playerid][pLoggedIn]) return 1;
    if (GetPlayerState(playerid) == PLAYER_STATE_SPECTATING)
    {
        SetSpawnInfo(playerid, 0, PlayerData[playerid][pSkin], PlayerData[playerid][pPosX], PlayerData[playerid][pPosY], PlayerData[playerid][pPosZ], PlayerData[playerid][pPosA], WEAPON_FIST, 0, WEAPON_FIST, 0, WEAPON_FIST, 0);
        TogglePlayerSpectating(playerid, false);
        return 1;
    }
    if (clearAnim)
    {
        ClearAnimations(playerid);
    }
    SetCameraBehindPlayer(playerid);
    TogglePlayerControllable(playerid, !PlayerData[playerid][pHandcuffed]);
    return 1;
}

stock IsBadAirportRoofPos(Float:x, Float:y, Float:z)
{
    if (z < -5.0 || z > 200.0) return 1;
    if (x >= 1600.0 && x <= 1720.0 && y >= -2300.0 && y <= -2180.0 && z > 18.0) return 1;
    return 0;
}

stock FinishPlayerSpawn(playerid)
{
    if (IsBadAirportRoofPos(PlayerData[playerid][pPosX], PlayerData[playerid][pPosY], PlayerData[playerid][pPosZ]))
    {
        PlayerData[playerid][pPosX] = DEFAULT_SPAWN_X;
        PlayerData[playerid][pPosY] = DEFAULT_SPAWN_Y;
        PlayerData[playerid][pPosZ] = DEFAULT_SPAWN_Z;
        PlayerData[playerid][pPosA] = DEFAULT_SPAWN_A;
    }
    SetPlayerInterior(playerid, 0);
    SetPlayerVirtualWorld(playerid, 0);
    if (CefIsPlayerHasLibrary(playerid)) CefInitBrowser(playerid, CEF_HUD_URL);
    SetSpawnInfo(playerid, 0, PlayerData[playerid][pSkin], PlayerData[playerid][pPosX], PlayerData[playerid][pPosY], PlayerData[playerid][pPosZ], PlayerData[playerid][pPosA], WEAPON_FIST, 0, WEAPON_FIST, 0, WEAPON_FIST, 0);
    if (GetPlayerState(playerid) == PLAYER_STATE_SPECTATING)
    {
        TogglePlayerSpectating(playerid, false);
    }
    else
    {
        SpawnPlayer(playerid);
    }
    // Map icons khusus 1 lokasi resmi CopyGM (Polisi, RS, Balkot, Pedagang, Mekanik, Gojek, Bank, Asuransi, Garkot)
    SetPlayerMapIcon(playerid, 1,   956.1,  2468.8, 10.9, 30, 0, MAPICON_GLOBAL); // Polisi (SAPD)
    SetPlayerMapIcon(playerid, 2,  1919.5,   602.4, 10.8, 22, 0, MAPICON_GLOBAL); // Rumah Sakit (EMS)
    SetPlayerMapIcon(playerid, 3,  1122.8, -2037.0, 69.9, 56, 0, MAPICON_GLOBAL); // Balai Kota
    SetPlayerMapIcon(playerid, 4,   494.0, -1816.7,  5.5, 17, 0, MAPICON_GLOBAL); // Pedagang
    SetPlayerMapIcon(playerid, 5,   990.1,   501.7, 25.9, 27, 0, MAPICON_GLOBAL); // Mekanik / Bengkel
    SetPlayerMapIcon(playerid, 6,  1778.1, -1701.2, 13.5, 55, 0, MAPICON_GLOBAL); // Basecamp Gojek/Grab
    SetPlayerMapIcon(playerid, 7,  1461.2, -1012.0, 26.8, 52, 0, MAPICON_GLOBAL); // Bank Asia Afrika (1 saja)
    SetPlayerMapIcon(playerid, 8,  1449.5, -1011.2, 26.8, 19, 0, MAPICON_GLOBAL); // Kantor Asuransi Pusat
    SetPlayerMapIcon(playerid, 9,  1528.8, -1678.0, 13.4, 53, 0, MAPICON_GLOBAL); // Garkot Pershing
    SetPlayerMapIcon(playerid, 10, 1696.0, -2251.5, 13.5, 53, 0, MAPICON_GLOBAL); // Garkot Bandara LSIA
    SetPlayerMapIcon(playerid, 11,  367.5, -2038.5,  7.8, 53, 0, MAPICON_GLOBAL); // Garkot Santa Maria
    SetPlayerMapIcon(playerid, 12, 2407.1, -1386.4, 24.1, 18, 0, MAPICON_GLOBAL); // Toko Gadget East LS
    SetTimerEx("OnPostSpawnUnfreeze", 450, false, "ii", playerid, 1);
    SetTimerEx("OnPostSpawnUnfreeze", 1200, false, "ii", playerid, 0);
}

public OnAccountCheck(playerid)
{
    if (!IsPlayerConnected(playerid)) return 1;
    new name[MAX_PLAYER_NAME], msg[256];
    GetPlayerName(playerid, name, sizeof(name));

    #pragma unused msg
    if (cache_num_rows() > 0)
    {
        PlayerData[playerid][pRegistered] = true;
        cache_get_value_name_int(0, "id", PlayerData[playerid][pDbId]);
        cache_get_value_name(0, "password", PlayerData[playerid][pPassHash], 65);
        cache_get_value_name(0, "salt", PlayerData[playerid][pSalt], 17);
        SendAuthCefOpen(playerid, true, name, "");
    }
    else
    {
        PlayerData[playerid][pRegistered] = false;
        SendAuthCefOpen(playerid, false, name, "");
    }
    SetTimerEx("OnAuthResendTimer", 1200, false, "ii", playerid, 1);
    SetTimerEx("OnAuthResendTimer", 3000, false, "ii", playerid, 2);
    return 1;
}

public OnAuthResendTimer(playerid, attempt)
{
    if (!IsPlayerConnected(playerid) || PlayerData[playerid][pLoggedIn]) return 1;
    new name[MAX_PLAYER_NAME];
    GetPlayerName(playerid, name, sizeof(name));
    SendAuthCefOpen(playerid, PlayerData[playerid][pRegistered], name, "");
    if (attempt == 2)
    {
        SendClientMessage(playerid, 0xFBBF24FF, "[AKUN] Belum muncul layar login UCP? Ketik /login untuk membuka ulang.");
    }
    return 1;
}

public OnQueryError(errorid, const error[], const callback[], const query[], MySQL:handle)
{
    #pragma unused handle
    if (errorid == 1060) return 1; // Duplicate column name dari ALTER TABLE migrasi startup
    printf("[MYSQL-ERR %d] %s | cb=%s | q=%s", errorid, error, callback, query);
    return 1;
}

public OnAccountCreated(playerid)
{
    if (!IsPlayerConnected(playerid)) return 1;
    PlayerData[playerid][pDbId] = cache_insert_id();
    if (IsBadAirportRoofPos(PlayerData[playerid][pPosX], PlayerData[playerid][pPosY], PlayerData[playerid][pPosZ]))
    {
        PlayerData[playerid][pPosX] = DEFAULT_SPAWN_X;
        PlayerData[playerid][pPosY] = DEFAULT_SPAWN_Y;
        PlayerData[playerid][pPosZ] = DEFAULT_SPAWN_Z;
        PlayerData[playerid][pPosA] = DEFAULT_SPAWN_A;
    }

    PlayerData[playerid][pLoggedIn] = true;
    PlayerData[playerid][pRegistered] = true;

    // Seed invoice & kontak awal di MySQL
    new q[256];
    mysql_format(gDB, q, sizeof(q),
        "INSERT INTO `player_invoices` (`account_id`,`reason`,`amount`,`paid`) VALUES (%d,'BPJS Kesehatan Bulanan',2500,0)",
        PlayerData[playerid][pDbId]);
    mysql_tquery(gDB, q);
    mysql_format(gDB, q, sizeof(q),
        "INSERT INTO `player_contacts` (`account_id`,`name`,`phone_number`) VALUES (%d,'Layanan Polisi','110'),(%d,'Rumah Sakit EMS','118')",
        PlayerData[playerid][pDbId], PlayerData[playerid][pDbId]);
    mysql_tquery(gDB, q);

    SaveAccount(playerid);
    SaveExtendedAccountFields(playerid);
    LoadPlayerVehicles(playerid);
    FinishPlayerSpawn(playerid);
    SyncWorldCef(playerid);
    SendBankAutoSms(playerid, "Selamat datang kembali! Cek saldo & riwayat lewat Bank Xyron.");
    SendClientMessage(playerid, 0x22C55EFF, "[AKUN] Pendaftaran berhasil & tersimpan di MySQL!");
    return 1;
}

public OnAccountLoaded(playerid)
{
    if (!IsPlayerConnected(playerid) || cache_num_rows() <= 0) return 1;

    new tmpBool;
    cache_get_value_name_int(0, "id", PlayerData[playerid][pDbId]);
    cache_get_value_name_int(0, "money", PlayerData[playerid][pMoney]);
    cache_get_value_name_int(0, "bank", PlayerData[playerid][pBank]);
    cache_get_value_name_int(0, "skin", PlayerData[playerid][pSkin]);
    cache_get_value_name_int(0, "score", PlayerData[playerid][pScore]);
    cache_get_value_name_float(0, "pos_x", PlayerData[playerid][pPosX]);
    cache_get_value_name_float(0, "pos_y", PlayerData[playerid][pPosY]);
    cache_get_value_name_float(0, "pos_z", PlayerData[playerid][pPosZ]);
    cache_get_value_name_float(0, "pos_a", PlayerData[playerid][pPosA]);
    cache_get_value_name(0, "phone_number", PlayerData[playerid][pPhoneNumber], 16);
    cache_get_value_name_int(0, "radio_freq", PlayerData[playerid][pRadioFreq]);
    cache_get_value_name_int(0, "hunger", PlayerData[playerid][pHunger]);
    cache_get_value_name_int(0, "thirst", PlayerData[playerid][pThirst]);
    cache_get_value_name_int(0, "sleep", PlayerData[playerid][pSleep]);
    cache_get_value_name_int(0, "stress", PlayerData[playerid][pStress]);
    cache_get_value_name_int(0, "veh_model", PlayerData[playerid][pPersonalVehModel]);
    new loadedKb = DEFAULT_DATA_KB;
    cache_get_value_name_int(0, "data_kb", loadedKb);
    if (loadedKb < 0) loadedKb = 0;
    PlayerData[playerid][pDataKB] = loadedKb;
    PlayerData[playerid][pDataMaxKB] = (loadedKb > DEFAULT_DATA_KB) ? loadedKb : DEFAULT_DATA_KB;
    cache_get_value_name_int(0, "faction", PlayerData[playerid][pFaction]);
    cache_get_value_name_int(0, "faction_rank", PlayerData[playerid][pFactionRank]);
    cache_get_value_name_int(0, "admin_level", PlayerData[playerid][pAdminLevel]);
    cache_get_value_name_int(0, "has_kta", tmpBool);  PlayerData[playerid][pHasKTA] = (tmpBool != 0);
    cache_get_value_name_int(0, "has_bpjs", tmpBool); PlayerData[playerid][pHasBPJS] = (tmpBool != 0);
    cache_get_value_name_int(0, "has_sks", tmpBool);  PlayerData[playerid][pHasSKS] = (tmpBool != 0);
    cache_get_value_name(0, "ucp_name", pUcpName[playerid], 24);
    cache_get_value_name(0, "ic_name", pIcName[playerid], 32);
    cache_get_value_name(0, "dob", pDob[playerid], 16);
    cache_get_value_name(0, "birthplace", pBirthplace[playerid], 32);
    cache_get_value_name_int(0, "gender", pGender[playerid]);
    cache_get_value_name_int(0, "has_sim", tmpBool); pHasSim[playerid] = (tmpBool != 0);
    cache_get_value_name_int(0, "sim_expire_ts", pSimExpireTs[playerid]);
    cache_get_value_name_int(0, "jail_sec", pJailSec[playerid]);
    cache_get_value_name_int(0, "has_bank_card", tmpBool); pHasBankCard[playerid] = (tmpBool != 0);
    cache_get_value_name(0, "bank_pin", pBankPin[playerid], 16);
    cache_get_value_name_int(0, "bank_card_tier", pBankCardTier[playerid]);
    cache_get_value_name(0, "bank_card_num", pBankCardNum[playerid], 24);
    cache_get_value_name_int(0, "bank_daily_used", pBankDailyUsed[playerid]);
    cache_get_value_name_int(0, "bank_daily_day", pBankDailyDay[playerid]);

    PlayerData[playerid][pLoggedIn] = true;

    new q[160];
    mysql_format(gDB, q, sizeof(q), "SELECT `slot`,`item_type`,`qty` FROM `player_inventory` WHERE `account_id`=%d", PlayerData[playerid][pDbId]);
    mysql_tquery(gDB, q, "OnInventoryLoaded", "i", playerid);

    mysql_format(gDB, q, sizeof(q), "SELECT `name`,`phone_number` FROM `player_contacts` WHERE `account_id`=%d LIMIT %d", PlayerData[playerid][pDbId], MAX_CONTACTS);
    mysql_tquery(gDB, q, "OnContactsLoaded", "i", playerid);

    mysql_format(gDB, q, sizeof(q), "SELECT `id`,`reason`,`amount`,`paid` FROM `player_invoices` WHERE `account_id`=%d ORDER BY `id` DESC LIMIT %d", PlayerData[playerid][pDbId], MAX_INVOICES);
    mysql_tquery(gDB, q, "OnInvoicesLoaded", "i", playerid);

    LoadPlayerVehicles(playerid);
    FinishPlayerSpawn(playerid);
    SendClientMessage(playerid, 0x22C55EFF, "[AKUN] Login berhasil! Data akun dimuat dari MySQL.");
    return 1;
}

public OnInventoryLoaded(playerid)
{
    if (!IsPlayerConnected(playerid)) return 1;
    new rows = cache_num_rows();
    if (rows <= 0) return 1;

    for (new s = 0; s < MAX_INV_SLOTS; s++)
    {
        PlayerData[playerid][pInvType][s] = ITEM_NONE;
        PlayerData[playerid][pInvQty][s] = 0;
    }
    for (new r = 0; r < rows; r++)
    {
        new slot, t, qty;
        cache_get_value_name_int(r, "slot", slot);
        cache_get_value_name_int(r, "item_type", t);
        cache_get_value_name_int(r, "qty", qty);
        if (slot >= 0 && slot < MAX_INV_SLOTS && t > ITEM_NONE && t < sizeof(gItemMeta) && qty > 0)
        {
            PlayerData[playerid][pInvType][slot] = t;
            PlayerData[playerid][pInvQty][slot] = qty;
        }
    }
    SyncPlayerInventoryCef(playerid);
    SyncPlayerDataCef(playerid);
    SyncPlayerFactionCef(playerid);
    return 1;
}

public OnContactsLoaded(playerid)
{
    if (!IsPlayerConnected(playerid)) return 1;
    new rows = cache_num_rows();
    if (rows <= 0) return 1;

    PlayerData[playerid][pContactCount] = 0;
    for (new r = 0; r < rows && r < MAX_CONTACTS; r++)
    {
        cache_get_value_name(r, "name", pContactName[playerid][r], 24);
        cache_get_value_name(r, "phone_number", pContactNum[playerid][r], 16);
        PlayerData[playerid][pContactCount]++;
    }
    return 1;
}

public OnInvoicesLoaded(playerid)
{
    if (!IsPlayerConnected(playerid)) return 1;
    new rows = cache_num_rows();
    if (rows <= 0) return 1;

    PlayerData[playerid][pInvoiceCount] = 0;
    for (new r = 0; r < rows && r < MAX_INVOICES; r++)
    {
        new paid;
        cache_get_value_name_int(r, "id", pInvoiceDbId[playerid][r]);
        cache_get_value_name(r, "reason", pInvoiceReason[playerid][r], 32);
        cache_get_value_name_int(r, "amount", PlayerData[playerid][pInvoiceAmount][r]);
        cache_get_value_name_int(r, "paid", paid);
        if (paid) PlayerData[playerid][pInvoiceAmount][r] = 0;
        PlayerData[playerid][pInvoiceCount]++;
    }
    return 1;
}

// ======================== MENU & DIALOG HELPERS ========================
stock ShowInventoryDialog(playerid)
{
    new body[1024], row[64], weightG = GetPlayerInvWeightG(playerid);
    format(body, sizeof(body), "Slot\tItem\tJumlah\tBerat\n");
    for (new i = 0; i < MAX_INV_SLOTS; i++)
    {
        new t = PlayerData[playerid][pInvType][i];
        new q = PlayerData[playerid][pInvQty][i];
        if (t <= ITEM_NONE || q <= 0 || t >= sizeof(gItemMeta)) continue;
        new Float:kg = float(gItemMeta[t][imWeightG] * q) / 1000.0;
        format(row, sizeof(row), "%d\t%s%s\t%dx\t%.2f kg\n",
               i + 1, (i < MAX_HOTBAR_SLOTS) ? "[Hotbar] " : "", gItemMeta[t][imName], q, kg);
        strcat(body, row);
    }
    new title[64];
    format(title, sizeof(title), "Inventory (%.2f / 80.00 KG)", float(weightG) / 1000.0);
    ShowPlayerDialog(playerid, DLG_INVENTORY, DIALOG_STYLE_TABLIST_HEADERS, title, body, "Pilih", "Tutup");
    SyncPlayerInventoryCef(playerid);
    return 1;
}

stock ShowPhoneDialog(playerid)
{
    new bankStr[28], body[512];
    FormatRupiah(PlayerData[playerid][pBank], bankStr, sizeof(bankStr));
    format(body, sizeof(body),
        "Bank & ATM (%s)\n" "GPS & Rute Peta\n" "WhatsApp (Status & Grup)\n" "Kontak (%d)\n" "Marketplace / Shop\n" "Kendaraan Saya (/mv)\n" "Pesan Taxi / Uber\n" "Pasang Iklan (/iklan)\n" "Info Nomor HP (%s)",
        bankStr,
        PlayerData[playerid][pContactCount],
        PlayerData[playerid][pPhoneNumber]
    );
    ShowPlayerDialog(playerid, DLG_PHONE_MENU, DIALOG_STYLE_LIST, "Smartphone RP", body, "Buka", "Tutup");
    return 1;
}

stock ShowGpsDialog(playerid)
{
    new body[512], line[64];
    body[0] = EOS;
    for (new i = 0; i < sizeof(gGpsPlaces); i++)
    {
        format(line, sizeof(line), "%s\n", gGpsPlaces[i][gName]);
        strcat(body, line);
    }
    strcat(body, "{EF4444}Hapus Rute GPS");
    ShowPlayerDialog(playerid, DLG_GPS_MENU, DIALOG_STYLE_LIST, "GPS & Navigasi", body, "Arahkan", "Tutup");
}

stock ShowDocumentCard(playerid, targetid, docType)
{
    new name[MAX_PLAYER_NAME], msg[384], title[48];
    GetPlayerName(playerid, name, sizeof(name));
    switch (docType)
    {
        case 0: // KTP / Lisensi
        {
            format(title, sizeof(title), "KTP & Lisensi — %s", name);
            format(msg, sizeof(msg),
                "{FFFFFF}Nama Lengkap: {FBBF24}%s\n{FFFFFF}Nomor HP: {38BDF8}%s\n{FFFFFF}ID Warga: {A3E635}XYR-%04d\n{FFFFFF}SIM Kendaraan: {A3E635}Aktif (A / C)\n{FFFFFF}Status: {A3E635}Warga Terdaftar",
                name, PlayerData[playerid][pPhoneNumber], 1000 + playerid);
        }
        case 1: // KTA
        {
            format(title, sizeof(title), "Kartu Tanda Anggota (KTA)");
            format(msg, sizeof(msg),
                "{FFFFFF}Nama: {FBBF24}%s\n{FFFFFF}Nomor Anggota: {38BDF8}KTA-%05d\n{FFFFFF}Status: %s",
                name, 20000 + playerid, PlayerData[playerid][pHasKTA] ? "{22C55E}Aktif" : "{EF4444}Tidak Ada");
        }
        case 2: // BPJS
        {
            format(title, sizeof(title), "Kartu BPJS Kesehatan");
            format(msg, sizeof(msg),
                "{FFFFFF}Nama: {FBBF24}%s\n{FFFFFF}No. BPJS: {38BDF8}000188%04d\n{FFFFFF}Kelas: {A3E635}Kelas 1\n{FFFFFF}Status: %s",
                name, 3000 + playerid, PlayerData[playerid][pHasBPJS] ? "{22C55E}Aktif" : "{EF4444}Tertunggak");
        }
        case 3: // SKS
        {
            format(title, sizeof(title), "Surat Keterangan Sehat (SKS)");
            format(msg, sizeof(msg),
                "{FFFFFF}Nama: {FBBF24}%s\n{FFFFFF}Pemeriksaan: {22C55E}Sehat Jasmani & Rohani\n{FFFFFF}Tingkat Stres: {38BDF8}%d%%\n{FFFFFF}Diterbitkan oleh: {A3E635}All Saints General Hospital",
                name, PlayerData[playerid][pStress]);
        }
    }
    ShowPlayerDialog(targetid, DLG_DOC_VIEW, DIALOG_STYLE_MSGBOX, title, msg, "Tutup", "");
}

stock ToggleVehicleParam(playerid, paramType)
{
    new PLAYER_STATE:pState = GetPlayerState(playerid);
    new vid = INVALID_VEHICLE_ID;

    switch (paramType)
    {
        case 0, 1: // engine & lights: WAJIB di dalam kendaraan sebagai pengemudi
        {
            if (pState != PLAYER_STATE_DRIVER)
            {
                SendClientMessage(playerid, 0xEF4444FF,
                    (paramType == 0)
                    ? "[KENDARAAN] Kamu harus berada di kursi pengemudi untuk menyalakan/mematikan mesin!"
                    : "[KENDARAAN] Kamu harus berada di kursi pengemudi untuk menyalakan/mematikan lampu!");
                return;
            }
            vid = GetPlayerVehicleID(playerid);
        }
        case 2: // lock: di dalam kendaraan atau dekat kendaraan (<= 5.0m)
        {
            vid = GetNearestVehicle(playerid, 5.0);
            if (vid == INVALID_VEHICLE_ID)
            {
                SendClientMessage(playerid, 0xEF4444FF, "[KENDARAAN] Kamu harus berada di dekat kendaraan (maks 5m).");
                return;
            }
        }
        case 3: // hood / bonnet: pengemudi atau berdiri dekat bagian DEPAN/HOOD (<= 3.0m)
        {
            if (pState == PLAYER_STATE_DRIVER)
            {
                vid = GetPlayerVehicleID(playerid);
            }
            else
            {
                vid = GetNearestVehiclePart(playerid, true, MAX_HOOD_TRUNK_DIST);
                if (vid == INVALID_VEHICLE_ID)
                {
                    SendClientMessage(playerid, 0xEF4444FF, "[KENDARAAN] Kamu harus dekat dengan kap mesin (hood) kendaraan!");
                    return;
                }
            }
        }
        case 4: // trunk / bagasi: pengemudi atau berdiri dekat bagian BELAKANG/TRUNK (<= 3.0m)
        {
            if (pState == PLAYER_STATE_DRIVER)
            {
                vid = GetPlayerVehicleID(playerid);
            }
            else
            {
                vid = GetNearestVehiclePart(playerid, false, MAX_HOOD_TRUNK_DIST);
                if (vid == INVALID_VEHICLE_ID)
                {
                    SendClientMessage(playerid, 0xEF4444FF, "[KENDARAAN] Kamu harus dekat dengan bagasi (trunk) kendaraan!");
                    return;
                }
            }
        }
    }

    if (vid == INVALID_VEHICLE_ID || !IsValidVehicle(vid))
    {
        SendClientMessage(playerid, 0xEF4444FF, "[KENDARAAN] Tidak ada kendaraan yang valid.");
        return;
    }

    new engine, lights, alarm, doors, bonnet, boot, objective;
    GetVehicleParamsEx(vid, engine, lights, alarm, doors, bonnet, boot, objective);

    new msg[96];
    switch (paramType)
    {
        case 0: // engine
        {
            engine = (engine == VEHICLE_PARAMS_ON) ? VEHICLE_PARAMS_OFF : VEHICLE_PARAMS_ON;
            format(msg, sizeof(msg), "[KENDARAAN] Mesin %s.", (engine == VEHICLE_PARAMS_ON) ? "{22C55E}dinyalakan" : "{EF4444}dimatikan");
        }
        case 1: // lights
        {
            lights = (lights == VEHICLE_PARAMS_ON) ? VEHICLE_PARAMS_OFF : VEHICLE_PARAMS_ON;
            format(msg, sizeof(msg), "[KENDARAAN] Lampu %s.", (lights == VEHICLE_PARAMS_ON) ? "{22C55E}dinyalakan" : "{EF4444}dimatikan");
        }
        case 2: // doors / lock (CopyGM LockVehicle + ownership/key check + sound)
        {
            if (gVehOwnerDbId[vid] > 0 && gVehOwnerDbId[vid] != PlayerData[playerid][pDbId]
                && PlayerData[playerid][pPersonalVeh] != vid && pOwnedVehHandle[playerid] != vid
                && !PlayerData[playerid][pAdminDuty])
            {
                SendClientMessage(playerid, 0xEF4444FF, "[KENDARAAN] Kendaraan ini bukan milikmu!");
                return;
            }
            doors = (doors == VEHICLE_PARAMS_ON) ? VEHICLE_PARAMS_OFF : VEHICLE_PARAMS_ON;
            PlayerPlaySound(playerid, 1147, 0.0, 0.0, 0.0);
            GameTextForPlayer(playerid, (doors == VEHICLE_PARAMS_ON) ? "~w~Kendaraan ~r~Terkunci" : "~w~Kendaraan ~g~Terbuka", 2500, 4);
            format(msg, sizeof(msg), "[KENDARAAN] Kunci kendaraan %s.", (doors == VEHICLE_PARAMS_ON) ? "{EF4444}terkunci" : "{22C55E}terbuka");
        }
        case 3: // hood / bonnet
        {
            bonnet = (bonnet == VEHICLE_PARAMS_ON) ? VEHICLE_PARAMS_OFF : VEHICLE_PARAMS_ON;
            format(msg, sizeof(msg), "[KENDARAAN] Kap mesin (Hood) %s.", (bonnet == VEHICLE_PARAMS_ON) ? "{22C55E}dibuka" : "{EF4444}ditutup");
        }
        case 4: // trunk / boot
        {
            boot = (boot == VEHICLE_PARAMS_ON) ? VEHICLE_PARAMS_OFF : VEHICLE_PARAMS_ON;
            format(msg, sizeof(msg), "[KENDARAAN] Bagasi (Trunk) %s.", (boot == VEHICLE_PARAMS_ON) ? "{22C55E}dibuka" : "{EF4444}ditutup");
        }
    }
    SetVehicleParamsEx(vid, engine, lights, alarm, doors, bonnet, boot, objective);
    SendClientMessage(playerid, 0xE2E8F0FF, msg);

    new json[128];
    format(json, sizeof(json), "{\"vid\":%d,\"engine\":%d,\"lights\":%d,\"locked\":%d,\"hood\":%d,\"trunk\":%d}",
           vid, engine == VEHICLE_PARAMS_ON, lights == VEHICLE_PARAMS_ON, doors == VEHICLE_PARAMS_ON,
           bonnet == VEHICLE_PARAMS_ON, boot == VEHICLE_PARAMS_ON);
    SendApkCefPacket(playerid, EV_VEH_STATUS, json);
}

stock UsePlayerItemByType(playerid, itemType)
{
    switch (itemType)
    {
        case ITEM_SANDWICH:
        {
            if (!RemovePlayerItem(playerid, ITEM_SANDWICH, 1))
                return SendClientMessage(playerid, 0xEF4444FF, "[INV] Kamu tidak punya Roti Lapis.");
            PlayerData[playerid][pHunger] = (PlayerData[playerid][pHunger] + 35 > 100) ? 100 : (PlayerData[playerid][pHunger] + 35);
            new Float:hp;
            GetPlayerHealth(playerid, hp);
            SetPlayerHealth(playerid, (hp + 15.0 > 100.0) ? 100.0 : (hp + 15.0));
            SendClientMessage(playerid, 0x22C55EFF, "[INV] Kamu memakan Roti Lapis (+35 lapar, +15 HP).");
            SyncPlayerInventoryCef(playerid);
            SyncPlayerHud(playerid);
            return 1;
        }
        case ITEM_WATER:
        {
            if (!RemovePlayerItem(playerid, ITEM_WATER, 1))
                return SendClientMessage(playerid, 0xEF4444FF, "[INV] Kamu tidak punya Air Mineral.");
            PlayerData[playerid][pThirst] = (PlayerData[playerid][pThirst] + 40 > 100) ? 100 : (PlayerData[playerid][pThirst] + 40);
            PlayerData[playerid][pSleep] = (PlayerData[playerid][pSleep] + 10 > 100) ? 100 : (PlayerData[playerid][pSleep] + 10);
            SendClientMessage(playerid, 0x38BDF8FF, "[INV] Kamu meminum Air Mineral (+40 haus, +10 energi).");
            SyncPlayerInventoryCef(playerid);
            SyncPlayerHud(playerid);
            return 1;
        }
        case ITEM_RADIO:
        {
            PlayerData[playerid][pRadioOn] = !PlayerData[playerid][pRadioOn];
            new msg[96];
            format(msg, sizeof(msg), "[RADIO] Radio %s (Frekuensi %d MHz).",
                   PlayerData[playerid][pRadioOn] ? "{22C55E}AKTIF" : "{EF4444}NONAKTIF",
                   PlayerData[playerid][pRadioFreq]);
            SendClientMessage(playerid, 0xF59E0BFF, msg);
            return 1;
        }
        case ITEM_PHONE:
        {
            SyncPlayerPhoneCef(playerid);
            SyncPlayerBankCef(playerid);
            SyncTwitFeedCef(playerid);
            SyncTaxiStateCef(playerid);
            SyncNearbyPlayersCef(playerid);
            SendOpenUi(playerid, "phone");
            return 1;
        }
        case ITEM_ID_CARD:
        {
            ShowDocumentCard(playerid, playerid, 0);
            return 1;
        }
        case ITEM_HANDCUFFS:
        {
            new target = GetNearestPlayer(playerid, 3.5);
            if (target == INVALID_PLAYER_ID)
                return SendClientMessage(playerid, 0xEF4444FF, "[BORGOL] Tidak ada pemain di dekatmu.");
            PlayerData[target][pHandcuffed] = !PlayerData[target][pHandcuffed];
            TogglePlayerControllable(target, !PlayerData[target][pHandcuffed]);
            SendClientMessage(playerid, 0xF59E0BFF, PlayerData[target][pHandcuffed] ? "[BORGOL] Pemain berhasil diborgol." : "[BORGOL] Borgol dilepas.");
            SendClientMessage(target, 0xF59E0BFF, PlayerData[target][pHandcuffed] ? "[BORGOL] Kamu diborgol oleh seseorang!" : "[BORGOL] Borgolmu telah dilepas.");
            return 1;
        }
        case ITEM_REPAIRKIT:
        {
            new vid = GetNearestVehicle(playerid, 6.0);
            if (vid == INVALID_VEHICLE_ID)
                return SendClientMessage(playerid, 0xEF4444FF, "[REPAIR] Tidak ada kendaraan di dekatmu.");
            if (!RemovePlayerItem(playerid, ITEM_REPAIRKIT, 1))
                return SendClientMessage(playerid, 0xEF4444FF, "[INV] Kamu tidak punya Repair Kit.");
            RepairVehicle(vid);
            SendClientMessage(playerid, 0x22C55EFF, "[REPAIR] Kendaraan berhasil diperbaiki sepenuhnya!");
            SyncPlayerInventoryCef(playerid);
            return 1;
        }
        case ITEM_ROKOK:
        {
            if (!RemovePlayerItem(playerid, ITEM_ROKOK, 1))
                return SendClientMessage(playerid, 0xEF4444FF, "[INV] Kamu tidak punya Rokok.");
            PlayerData[playerid][pStress] = (PlayerData[playerid][pStress] - 25 < 0) ? 0 : (PlayerData[playerid][pStress] - 25);
            ApplyAnimation(playerid, "SMOKING", "M_SMK_IN", 4.1, false, false, false, false, 0);
            SendClientMessage(playerid, 0xF59E0BFF, "[INV] Kamu merokok (-25 stres).");
            SyncPlayerHud(playerid);
            SyncPlayerInventoryCef(playerid);
            return 1;
        }
        case ITEM_KOPI:
        {
            if (!RemovePlayerItem(playerid, ITEM_KOPI, 1))
                return SendClientMessage(playerid, 0xEF4444FF, "[INV] Kamu tidak punya Kopi Panas.");
            PlayerData[playerid][pSleep] = (PlayerData[playerid][pSleep] + 35 > 100) ? 100 : (PlayerData[playerid][pSleep] + 35);
            PlayerData[playerid][pThirst] = (PlayerData[playerid][pThirst] + 15 > 100) ? 100 : (PlayerData[playerid][pThirst] + 15);
            SendClientMessage(playerid, 0xF59E0BFF, "[INV] Kamu meminum Kopi Panas (+35 energi, +15 haus).");
            SyncPlayerHud(playerid);
            SyncPlayerInventoryCef(playerid);
            return 1;
        }
        case ITEM_PERBAN:
        {
            if (!RemovePlayerItem(playerid, ITEM_PERBAN, 1))
                return SendClientMessage(playerid, 0xEF4444FF, "[INV] Kamu tidak punya Perban.");
            new Float:hp;
            GetPlayerHealth(playerid, hp);
            SetPlayerHealth(playerid, (hp + 40.0 > 100.0) ? 100.0 : (hp + 40.0));
            SendClientMessage(playerid, 0x22C55EFF, "[INV] Kamu memakai Perban (+40 HP).");
            SyncPlayerHud(playerid);
            SyncPlayerInventoryCef(playerid);
            return 1;
        }
        case ITEM_KASUR:
        {
            PlayerData[playerid][pSleep] = 100;
            PlayerData[playerid][pStress] = 0;
            ApplyAnimation(playerid, "CRACK", "CRCKIDLE2", 4.1, false, false, false, false, 0);
            SendClientMessage(playerid, 0x38BDF8FF, "[INV] Kamu beristirahat di Kasur Lipat (energi 100%, stres 0%).");
            SyncPlayerHud(playerid);
            SyncPlayerInventoryCef(playerid);
            return 1;
        }
        case ITEM_LOCKPICK:
        {
            new vid = GetNearestVehicle(playerid, 5.0);
            if (vid == INVALID_VEHICLE_ID)
                return SendClientMessage(playerid, 0xEF4444FF, "[LOCKPICK] Tidak ada kendaraan di dekatmu.");
            if (!RemovePlayerItem(playerid, ITEM_LOCKPICK, 1))
                return SendClientMessage(playerid, 0xEF4444FF, "[INV] Kamu tidak punya Lockpick.");
            new engine, lights, alarm, doors, bonnet, boot, objective;
            GetVehicleParamsEx(vid, engine, lights, alarm, doors, bonnet, boot, objective);
            SetVehicleParamsEx(vid, engine, lights, alarm, VEHICLE_PARAMS_OFF, bonnet, boot, objective);
            SendClientMessage(playerid, 0xF59E0BFF, "[LOCKPICK] Pintu kendaraan berhasil dibuka paksa!");
            SyncPlayerInventoryCef(playerid);
            return 1;
        }
    
        case ITEM_KOREK:
        {
            SendClientMessage(playerid, 0xF59E0BFF, "[INV] Korek Api Zippo dinyalakan.");
            return 1;
        }
        case ITEM_SENTER:
        {
            SendClientMessage(playerid, 0xFACC15FF, "[INV] Senter LED dinyalakan untuk menerangi area.");
            return 1;
        }
        case ITEM_POWERBANK:
        {
            SendClientMessage(playerid, 0x22C55EFF, "[INV] Powerbank mengisi penuh baterai ponsel.");
            return 1;
        }
        case ITEM_TABLET, ITEM_SMARTWATCH, ITEM_HEADSET, ITEM_BOOMBOX:
        {
            SendClientMessage(playerid, 0x38BDF8FF, "[INV] Perangkat elektronik aktif & siap dipakai.");
            return 1;
        }
        case ITEM_KAMERA:
        {
            SendClientMessage(playerid, 0x38BDF8FF, "[KAMERA] Buka aplikasi Kamera di HP untuk memotret & menyimpan ke Galeri.");
            return 1;
        }
    }
    return 0;
}

stock BroadcastProximity(playerid, Float:radius, color, const msg[])
{
    new Float:px, Float:py, Float:pz, Float:ox, Float:oy, Float:oz;
    GetPlayerPos(playerid, px, py, pz);
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (!IsPlayerConnected(i)) continue;
        GetPlayerPos(i, ox, oy, oz);
        if (VectorSize(px - ox, py - oy, pz - oz) <= radius)
        {
            SendClientMessage(i, color, msg);
        }
    }
}

// ======================== CALLBACKS UTAMA ========================
main()
{
    print("=============================================");
    print("  Xyron Roleplay Open.MP + CEF Gamemode      ");
    print("  Versi " SERVER_VERSION " dimuat!           ");
    print("=============================================");
}

// ======================== KUOTA DATA, WIFI, ATM, FRAKSI ========================
stock bool:IsPlayerOnValidWifi(playerid)
{
    if (!PlayerData[playerid][pWifiEnabled]) return false;
#if WIFI_REQUIRE_PROPERTY == false
    return true;
#else
    new Float:px, Float:py, Float:pz;
    GetPlayerPos(playerid, px, py, pz);
    for (new i = 0; i < sizeof(gWifiZones); i++)
    {
        if (VectorSize(px - gWifiZones[i][wzX], py - gWifiZones[i][wzY], pz - gWifiZones[i][wzZ]) <= gWifiZones[i][wzRadius])
            return true;
    }
    return false;
#endif
}

stock SyncPlayerDataCef(playerid)
{
    if (!IsPlayerConnected(playerid)) return;
    new bool:wifi = IsPlayerOnValidWifi(playerid);
    new usedTotal = PlayerData[playerid][pDataUsedWA] + PlayerData[playerid][pDataUsedX] + PlayerData[playerid][pDataUsedYT] + PlayerData[playerid][pDataUsedGojek] + PlayerData[playerid][pDataUsedBank] + PlayerData[playerid][pDataUsedGps] + PlayerData[playerid][pDataUsedCall] + PlayerData[playerid][pDataUsedVC];
    new json[360];
    format(json, sizeof(json), "{\"dataKb\":%d,\"maxKb\":%d,\"wifi\":%s,\"wifiToggle\":%s,\"wifiReqProp\":%s,\"usedToday\":%d,\"usage\":{\"wa\":%d,\"x\":%d,\"yt\":%d,\"gojek\":%d,\"bank\":%d,\"gps\":%d,\"call\":%d,\"vc\":%d}}",
           PlayerData[playerid][pDataKB], PlayerData[playerid][pDataMaxKB], wifi ? "true" : "false",
           PlayerData[playerid][pWifiEnabled] ? "true" : "false", WIFI_REQUIRE_PROPERTY ? "true" : "false",
           usedTotal, PlayerData[playerid][pDataUsedWA], PlayerData[playerid][pDataUsedX],
           PlayerData[playerid][pDataUsedYT], PlayerData[playerid][pDataUsedGojek],
           PlayerData[playerid][pDataUsedBank], PlayerData[playerid][pDataUsedGps],
           PlayerData[playerid][pDataUsedCall], PlayerData[playerid][pDataUsedVC]);
    SendApkCefPacket(playerid, EV_DATA_SYNC, json);
}

stock bool:UseData(playerid, kb, const app[])
{
    if (!IsPlayerConnected(playerid)) return false;
    if (kb <= 0) return true;
    if (!strcmp(app, "camera", true) || !strcmp(app, "airdrop", true)) return true;
    if (IsPlayerOnValidWifi(playerid))
    {
        return true;
    }
    if (PlayerData[playerid][pDataKB] < kb)
    {
        new json[160];
        format(json, sizeof(json), "{\"app\":\"%s\",\"neededKb\":%d,\"dataKb\":%d,\"reason\":\"kuota_habis\"}", app, kb, PlayerData[playerid][pDataKB]);
        SendApkCefPacket(playerid, EV_DATA_DENIED, json);
        SendClientMessage(playerid, 0xEF4444FF, "[KUOTA] Kuota habis! Beli paket data di Tech Zone atau aktifkan WiFi.");
        return false;
    }
    PlayerData[playerid][pDataKB] -= kb;
    PlayerData[playerid][pDataDirty] = true;
    if (!strcmp(app, "wa", true) || !strcmp(app, "dm", true)) PlayerData[playerid][pDataUsedWA] += kb;
    else if (!strcmp(app, "x", true) || !strcmp(app, "twt", true)) PlayerData[playerid][pDataUsedX] += kb;
    else if (!strcmp(app, "yt", true) || !strcmp(app, "youtube", true)) PlayerData[playerid][pDataUsedYT] += kb;
    else if (!strcmp(app, "gojek", true) || !strcmp(app, "taxi", true)) PlayerData[playerid][pDataUsedGojek] += kb;
    else if (!strcmp(app, "bank", true)) PlayerData[playerid][pDataUsedBank] += kb;
    else if (!strcmp(app, "gps", true)) PlayerData[playerid][pDataUsedGps] += kb;
    else if (!strcmp(app, "call", true)) PlayerData[playerid][pDataUsedCall] += kb;
    else if (!strcmp(app, "vc", true)) PlayerData[playerid][pDataUsedVC] += kb;

    new maxKb = PlayerData[playerid][pDataMaxKB];
    if (maxKb <= 0) maxKb = DEFAULT_DATA_KB;
    if (PlayerData[playerid][pDataKB] <= (maxKb / 10) && !PlayerData[playerid][pWarnedLowData] && PlayerData[playerid][pDataKB] > 0)
    {
        PlayerData[playerid][pWarnedLowData] = true;
        SendClientMessage(playerid, 0xF59E0BFF, "[KUOTA] Peringatan: Sisa kuota internet kamu di bawah 10%!");
    }
    else if (PlayerData[playerid][pDataKB] <= 0)
    {
        SendClientMessage(playerid, 0xEF4444FF, "[KUOTA] Kuota internet habis! Kunjungi Tech Zone untuk isi ulang.");
    }
    SyncPlayerDataCef(playerid);
    return true;
}

stock SyncPlayerFactionCef(playerid)
{
    if (!IsPlayerConnected(playerid)) return;
    new f = PlayerData[playerid][pFaction];
    if (f < 0 || f >= sizeof(gFactionNames)) f = 0;
    new json[220];
    format(json, sizeof(json), "{\"faction\":%d,\"factionName\":\"%s\",\"rank\":%d,\"duty\":%s,\"salary\":%d,\"admin\":%d}",
           f, gFactionNames[f], PlayerData[playerid][pFactionRank],
           PlayerData[playerid][pFactionDuty] ? "true" : "false", gFactionSalaries[f], PlayerData[playerid][pAdminLevel]);
    SendApkCefPacket(playerid, EV_FACTION_SYNC, json);
}

stock bool:IsPlayerNearElecShop(playerid)
{
    new Float:px, Float:py, Float:pz;
    GetPlayerPos(playerid, px, py, pz);
    for (new i = 0; i < sizeof(gShopLocations); i++)
    {
        if (gShopLocations[i][shElec] && VectorSize(px - gShopLocations[i][shX], py - gShopLocations[i][shY], pz - gShopLocations[i][shZ]) <= 12.0)
            return true;
    }
    return false;
}

#define MARKER_COLOR_GREEN  0xDD22C55E
#define MARKER_COLOR_RED    0xDDEF4444

stock CreateColorCircle(Float:x, Float:y, Float:z, color)
{
    new obj = CreateObject(1317, x, y, z - 0.85, 0.0, 0.0, 0.0);
    if (obj != INVALID_OBJECT_ID)
    {
        SetObjectMaterial(obj, 0, -1, "none", "none", color);
        SetObjectMaterial(obj, 1, -1, "none", "none", color);
    }
    return obj;
}

stock UpdateAtmVisual(slot)
{
    if (slot < 0 || slot >= MAX_ATMS || !gAtms[slot][atmActive]) return;
    if (gAtms[slot][atmObjId] != INVALID_OBJECT_ID) DestroyObject(gAtms[slot][atmObjId]);
    if (gAtms[slot][atmPickupId] != INVALID_OBJECT_ID && gAtms[slot][atmPickupId] != -1) DestroyObject(gAtms[slot][atmPickupId]);
    if (gAtms[slot][atmLabel] != Text3D:INVALID_3DTEXT_ID) Delete3DTextLabel(gAtms[slot][atmLabel]);
    new Float:x = gAtms[slot][atmX], Float:y = gAtms[slot][atmY], Float:z = gAtms[slot][atmZ];
    gAtms[slot][atmObjId] = CreateObject(2942, x, y, z - 0.35, 0.0, 0.0, gAtms[slot][atmRZ]);
    gAtms[slot][atmPickupId] = CreateColorCircle(x, y, z, MARKER_COLOR_GREEN);
    new lbl[140];
    format(lbl, sizeof(lbl), "{38BDF8}[ATM #%d - BANK ASIA AFRIKA]\n{FFFFFF}Tekan {FACC15}Y{FFFFFF} di dekat lingkaran",
        gAtms[slot][atmDbId] > 0 ? gAtms[slot][atmDbId] : (slot + 1));
    gAtms[slot][atmLabel] = Create3DTextLabel(lbl, 0xFFFFFFFF, x, y, z + 0.85, 10.0, 0, false);
}

stock CreateAtmEntity(slot, Float:x, Float:y, Float:z, Float:rz, dbId = 0)
{
    gAtms[slot][atmActive] = true;
    gAtms[slot][atmDbId] = dbId;
    gAtms[slot][atmX] = x;
    gAtms[slot][atmY] = y;
    gAtms[slot][atmZ] = z;
    gAtms[slot][atmRZ] = rz;
    gAtms[slot][atmObjId] = INVALID_OBJECT_ID;
    gAtms[slot][atmPickupId] = -1;
    gAtms[slot][atmLabel] = Text3D:INVALID_3DTEXT_ID;
    UpdateAtmVisual(slot);
}

stock FindAtmSlotByDbId(dbId)
{
    if (dbId <= 0) return -1;
    for (new i = 0; i < MAX_ATMS; i++)
        if (gAtms[i][atmActive] && gAtms[i][atmDbId] == dbId) return i;
    return -1;
}

stock SeedDefaultAtms()
{
    static const Float:defAtms[][4] = {
        {1452.0, -1012.2, 26.8, 180.0},
        {1638.0, -2238.5, 13.5, 0.0},
        {1928.1, -1772.0, 13.5, 90.0},
        {1176.2, -1320.2, 14.1, 270.0},
        {1546.5, -1672.5, 13.6, 90.0},
        {1464.0, -1744.5, 13.5, 180.0},
        {2404.5, -1385.0, 24.1, 90.0},
        {-1978.0, 140.0, 27.7, 0.0},
        {2107.0, 2259.0, 11.0, 90.0}
    };
    for (new i = 0; i < sizeof(defAtms) && i < MAX_ATMS; i++)
    {
        CreateAtmEntity(i, defAtms[i][0], defAtms[i][1], defAtms[i][2], defAtms[i][3]);
    }
}

stock FindNearestAtm(playerid, Float:maxDist = 1.8)
{
    new Float:px, Float:py, Float:pz;
    GetPlayerPos(playerid, px, py, pz);
    for (new i = 0; i < MAX_ATMS; i++)
    {
        if (gAtms[i][atmActive] && VectorSize(px - gAtms[i][atmX], py - gAtms[i][atmY], pz - gAtms[i][atmZ]) <= maxDist)
            return i;
    }
    return -1;
}

stock LoadTokoGadgetMapping()
{
    // Mapping Toko Gadget East LS memakai 100% objek vanilla GTA SA (aman di Android tanpa samp.img!)
    // Marker toko ditangani terpusat dengan pickup lingkaran/panah vanilla 1318
    CreateObject(1239, 2409.00, -1386.40, 24.10, 0.00, 0.00, 0.00);   // Info pickup marker
    CreateObject(2165, 2406.50, -1383.80, 23.10, 0.00, 0.00, 90.00);  // Counter desk
    CreateObject(1715, 2405.20, -1383.80, 23.10, 0.00, 0.00, 0.00);   // Customer chair
    CreateObject(1429, 2406.50, -1383.80, 24.05, 0.00, 0.00, 90.00);  // Display monitor / TV
}

public SaveDirtyDataQuota()
{
    if (gDB == MYSQL_INVALID_HANDLE || mysql_errno(gDB) != 0) return 1;
    new q[160];
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (IsPlayerConnected(i) && PlayerData[i][pLoggedIn] && PlayerData[i][pDbId] > 0 && PlayerData[i][pDataDirty])
        {
            PlayerData[i][pDataDirty] = false;
            mysql_format(gDB, q, sizeof(q), "UPDATE `accounts` SET `data_kb`=%d WHERE `id`=%d", PlayerData[i][pDataKB], PlayerData[i][pDbId]);
            mysql_tquery(gDB, q);
        }
    }
    return 1;
}

public ProcessActiveCalls()
{
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (!IsPlayerConnected(i) || !PlayerData[i][pLoggedIn]) continue;
        if (PlayerData[i][pCallTarget] == INVALID_PLAYER_ID && PlayerData[i][pActiveCallSec] <= 0) continue;
        new cost = PlayerData[i][pCallIsVideo] ? gDataCost[COST_VC_SEC] : gDataCost[COST_CALL_SEC];
        if (!UseData(i, cost, PlayerData[i][pCallIsVideo] ? "vc" : "call"))
        {
            new peer = PlayerData[i][pCallTarget];
            PlayerData[i][pCallTarget] = INVALID_PLAYER_ID;
            PlayerData[i][pCallIsVideo] = false;
            PlayerData[i][pActiveCallSec] = 0;
            SendApkCefPacket(i, EV_CALL_ACTION, "{\"action\":\"ended\",\"reason\":\"kuota_habis\"}");
            if (peer >= 0 && peer < MAX_PLAYERS && IsPlayerConnected(peer))
            {
                PlayerData[peer][pCallTarget] = INVALID_PLAYER_ID;
                PlayerData[peer][pCallIsVideo] = false;
                PlayerData[peer][pActiveCallSec] = 0;
                SendApkCefPacket(peer, EV_CALL_ACTION, "{\"action\":\"ended\",\"reason\":\"peer_kuota_habis\"}");
                SendClientMessage(peer, 0xF59E0BFF, "[TELEPON] Panggilan terputus (kuota lawan bicara habis).");
            }
        }
        else
        {
            PlayerData[i][pActiveCallSec]++;
        }
    }
    return 1;
}

public PayFactionSalaries()
{
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (!IsPlayerConnected(i) || !PlayerData[i][pLoggedIn] || !PlayerData[i][pFactionDuty]) continue;
        new f = PlayerData[i][pFaction];
        if (f <= FACTION_NONE || f >= sizeof(gFactionSalaries)) continue;
        new pay = gFactionSalaries[f] + (PlayerData[i][pFactionRank] * 15000);
        PlayerData[i][pBank] += pay;
        AddBankHistory(i, "Gaji Fraksi", pay);
        SyncPlayerBankCef(i);
        new msg[112];
        format(msg, sizeof(msg), "[GAJI] Kamu menerima gaji %s sebesar Rp %d ke rekening bank.", gFactionNames[f], pay);
        SendClientMessage(i, 0x22C55EFF, msg);
    }
    return 1;
}

public OnAtmsLoaded()
{
    new rows = cache_num_rows();
    if (rows <= 0)
    {
        SeedDefaultAtms();
        return 1;
    }
    for (new i = 0; i < rows && i < MAX_ATMS; i++)
    {
        new aid = 0, Float:ax, Float:ay, Float:az, Float:arz;
        cache_get_value_name_int(i, "id", aid);
        cache_get_value_name_float(i, "x", ax);
        cache_get_value_name_float(i, "y", ay);
        cache_get_value_name_float(i, "z", az);
        cache_get_value_name_float(i, "rz", arz);
        CreateAtmEntity(i, ax, ay, az, arz, aid);
    }
    return 1;
}

public OnAtmCreated(slot)
{
    if (slot < 0 || slot >= MAX_ATMS || !gAtms[slot][atmActive]) return 1;
    gAtms[slot][atmDbId] = cache_insert_id();
    UpdateAtmVisual(slot);
    return 1;
}

public OnPlayerKeyStateChange(playerid, KEY:newkeys, KEY:oldkeys)
{
    #pragma unused oldkeys
    if (!IsPlayerConnected(playerid) || !PlayerData[playerid][pLoggedIn]) return 1;
    // Jangan proses interaksi Y ketika sedang dalam mode live position editor
    if (pEditType[playerid] != EDIT_TYPE_NONE) return 1;
    // Klakson (KEY_CROUCH / H) atau Y di dalam kendaraan untuk simpan kendaraan di Garkot
    if (((newkeys & KEY_YES) || (newkeys & KEY_CROUCH)) && IsPlayerInAnyVehicle(playerid))
    {
        if (HandleVehicleStoreAtGarkot(playerid)) return 1;
    }
    if ((newkeys & KEY_YES) && !IsPlayerInAnyVehicle(playerid))
    {
        new Float:px, Float:py, Float:pz;
        GetPlayerPos(playerid, px, py, pz);
        // 1. Cek Toko 24/7 & Toko Elektronik (radius ketat 2.0m tepat di marker)
        for (new i = 0; i < sizeof(gShopLocations); i++)
        {
            if (VectorSize(px - gShopLocations[i][shX], py - gShopLocations[i][shY], pz - gShopLocations[i][shZ]) <= 2.0)
            {
                OpenShopUi(playerid, gShopLocations[i][shElec]);
                return 1;
            }
        }
        // 2. Cek Teller Bank Asia Afrika (radius ketat 2.0m)
        if (IsNearBankTeller(playerid))
        {
            pBankTellerSession[playerid] = true;
            pAtmPinOk[playerid] = false;
            SyncPlayerBankCef(playerid);
            SendOpenUi(playerid, "bank_teller");
            return 1;
        }
        // 3. Cek Dynamic ATM (radius ketat 1.8m tepat di depan mesin/marker)
        new atmId = FindNearestAtm(playerid, 1.8);
        if (atmId != -1)
        {
            pBankTellerSession[playerid] = false;
            pAtmPinOk[playerid] = false;
            SyncPlayerBankCef(playerid);
            new json[96];
            format(json, sizeof(json), "{\"atmId\":%d,\"bank\":%d,\"cash\":%d,\"hasCard\":%s}",
                atmId, PlayerData[playerid][pBank], PlayerData[playerid][pMoney], pHasBankCard[playerid] ? "true" : "false");
            SendApkCefPacket(playerid, EV_ATM_OPEN, json);
            SendOpenUi(playerid, "bank_atm");
            return 1;
        }
        // 3b. Cek Dynamic Garkot & Kantor Asuransi (radius ketat)
        if (HandleVehicleKeyY(playerid)) return 1;
        // 4. Cek Faction Duty & Interior/Exterior entrance (radius ketat 2.0m)
        for (new f = 0; f < sizeof(gFactionSpots); f++)
        {
            if (VectorSize(px - (gFactionSpots[f][fdX] + 2.5), py - gFactionSpots[f][fdY], pz - gFactionSpots[f][fdZ]) <= 2.0)
            {
                if (PlayerData[playerid][pFaction] != gFactionSpots[f][fdFaction])
                {
                    new emsg[112];
                    format(emsg, sizeof(emsg), "[FRAKSI] Kamu bukan anggota %s!", gFactionSpots[f][fdName]);
                    SendClientMessage(playerid, 0xEF4444FF, emsg);
                    return 1;
                }
                PlayerData[playerid][pFactionDuty] = !PlayerData[playerid][pFactionDuty];
                if (PlayerData[playerid][pFaction] == FACTION_GOJEK)
                {
                    pTaxiDuty[playerid] = PlayerData[playerid][pFactionDuty];
                    BroadcastTaxiDrivers();
                    SyncTaxiStateCef(playerid);
                }
                SyncPlayerFactionCef(playerid);
                new dmsg[112];
                if (PlayerData[playerid][pFactionDuty])
                {
                    format(dmsg, sizeof(dmsg), "[FRAKSI] %s sekarang ON-DUTY.", gFactionNames[PlayerData[playerid][pFaction]]);
                    SendClientMessage(playerid, 0x22C55EFF, dmsg);
                }
                else
                {
                    format(dmsg, sizeof(dmsg), "[FRAKSI] %s sekarang OFF-DUTY.", gFactionNames[PlayerData[playerid][pFaction]]);
                    SendClientMessage(playerid, 0xF59E0BFF, dmsg);
                }
                return 1;
            }
            if (VectorSize(px - gFactionSpots[f][fdX], py - gFactionSpots[f][fdY], pz - gFactionSpots[f][fdZ]) <= 2.0)
            {
                if (gFactionSpots[f][fdIntId] != 0)
                {
                    SetPlayerInterior(playerid, gFactionSpots[f][fdIntId]);
                    SetPlayerVirtualWorld(playerid, gFactionSpots[f][fdVw]);
                    SetPlayerPos(playerid, gFactionSpots[f][fdIntX], gFactionSpots[f][fdIntY], gFactionSpots[f][fdIntZ]);
                    SendClientMessage(playerid, 0x38BDF8FF, "[LOKASI] Kamu masuk ke interior. Tekan Y di pintu untuk keluar.");
                }
                else
                {
                    SendClientMessage(playerid, 0xFACC15FF, "[FRAKSI] Gunakan /duty untuk On/Off Duty.");
                }
                return 1;
            }
            if (gFactionSpots[f][fdIntId] != 0 && GetPlayerInterior(playerid) == gFactionSpots[f][fdIntId] && GetPlayerVirtualWorld(playerid) == gFactionSpots[f][fdVw])
            {
                if (VectorSize(px - gFactionSpots[f][fdIntX], py - gFactionSpots[f][fdIntY], pz - gFactionSpots[f][fdIntZ]) <= 2.0)
                {
                    SetPlayerInterior(playerid, 0);
                    SetPlayerVirtualWorld(playerid, 0);
                    SetPlayerPos(playerid, gFactionSpots[f][fdX], gFactionSpots[f][fdY], gFactionSpots[f][fdZ]);
                    SendClientMessage(playerid, 0x38BDF8FF, "[LOKASI] Kamu keluar ke exterior.");
                    return 1;
                }
            }
        }
    }
    return 1;
}

// ======================== FEATURE MODULES ========================
#include "gamemodes/modules/db_migrations.inc"
#include "gamemodes/modules/rp_world.inc"
#include "gamemodes/modules/rp_phone_ext.inc"
#include "gamemodes/modules/anticheat_admin.inc"
#include "gamemodes/modules/rp_ems_police.inc"
#include "gamemodes/modules/rp_vehicles.inc"
#include "gamemodes/modules/copygm_mappings.inc"
#include "gamemodes/modules/rp_aurion.inc"

public OnGameModeInit()
{
    SetGameModeText("Xyron RP CEF MySQL v" SERVER_VERSION);
    UsePlayerPedAnims();
    ShowPlayerMarkers(PLAYER_MARKERS_MODE_GLOBAL);
    ShowNameTags(true);
    EnableStuntBonusForAll(false);
    ManualVehicleEngineAndLights();

    // Inisialisasi SAMPMobileCef (pakai ID terpisah dari ID_CUSTOM_CEF 252)
    CefSetPacketId(CEF_MOBILE_PKT_ID);
    CefRegisterEventCallback("client:action", "OnCefClientAction");

    // Inisialisasi Ground Drop slots
    for (new i = 0; i < MAX_GROUND_DROPS; i++)
    {
        GroundDrops[i][gdActive] = false;
        GroundDrops[i][gdPickupId] = -1;
        GroundDrops[i][gdLabel] = Text3D:INVALID_3DTEXT_ID;
    }

    // Kelas player default (wajib agar tidak macet di titik 0,0,0 Blueberry Farm)
    AddPlayerClass(29, DEFAULT_SPAWN_X, DEFAULT_SPAWN_Y, DEFAULT_SPAWN_Z, DEFAULT_SPAWN_A,
                   WEAPON_FIST, 0, WEAPON_FIST, 0, WEAPON_FIST, 0);

    // Pickup & Label 3D Toko 24/7 (14) + Toko Elektronik (4)
    for (new si = 0; si < sizeof(gShopLocations); si++)
    {
        CreateColorCircle(gShopLocations[si][shX], gShopLocations[si][shY], gShopLocations[si][shZ], MARKER_COLOR_GREEN);
        new slbl[96];
        if (gShopLocations[si][shElec])
            format(slbl, sizeof(slbl), "{38BDF8}[TOKO ELEKTRONIK]\n{FFFFFF}%s\n{AAAAAA}Tekan Y untuk Belanja", gShopLocations[si][shName]);
        else
            format(slbl, sizeof(slbl), "{22C55E}[TOKO 24/7]\n{FFFFFF}%s\n{AAAAAA}Tekan Y untuk Belanja", gShopLocations[si][shName]);
        Create3DTextLabel(slbl, 0xFFFFFFFF, gShopLocations[si][shX], gShopLocations[si][shY], gShopLocations[si][shZ] + 0.65, 18.0, 0, false);
    }

    // Seed 1 postingan awal di X/Twit
    gTwitCount = 1;
    gTwitId[0] = gTwitNextId++;
    format(gTwitAuthor[0], MAX_PLAYER_NAME, "Xyron_News");
    format(gTwitText[0], 120, "Selamat datang di Xyron Roleplay! Gunakan aplikasi Gojek, Bank & GPS langsung dari HP.");
    gTwitLikes[0] = 5;

    // Kendaraan starter di Pershing Square / Grove Street
    AddStaticVehicle(560, 1492.5, -1732.0, 13.4, 90.0, 3, 1);  // Sultan
    AddStaticVehicle(411, 1502.0, -1732.0, 13.4, 90.0, 0, 1);  // Infernus
    AddStaticVehicle(522, 1485.0, -1725.0, 13.2, 180.0, 1, 6); // NRG-500
    AddStaticVehicle(420, 1468.0, -1735.0, 13.4, 270.0, 6, 1); // Taxi

    // Koneksi MySQL dengan parser mysql.ini aman (support karakter '=' di dalam password)
    gDB = ConnectMySqlSafe("mysql.ini");

    LoadTokoGadgetMapping();
    LoadCopyGmMappings();
    for (new bt = 0; bt < sizeof(gBankTellerSpots); bt++)
    {
        CreateColorCircle(gBankTellerSpots[bt][btX], gBankTellerSpots[bt][btY], gBankTellerSpots[bt][btZ], MARKER_COLOR_GREEN);
        new btlbl[128];
        format(btlbl, sizeof(btlbl), "{2563EB}[TELLER BANK ASIA AFRIKA]\n{FFFFFF}%s\n{FACC15}Tekan Y di marker untuk Rekening & Kartu", gBankTellerSpots[bt][btName]);
        Create3DTextLabel(btlbl, 0xFFFFFFFF, gBankTellerSpots[bt][btX], gBankTellerSpots[bt][btY], gBankTellerSpots[bt][btZ] + 0.75, 14.0, 0, false);
    }
    for (new f = 0; f < sizeof(gFactionSpots); f++)
    {
        CreateColorCircle(gFactionSpots[f][fdX], gFactionSpots[f][fdY], gFactionSpots[f][fdZ], MARKER_COLOR_GREEN);
        new flbl[128];
        format(flbl, sizeof(flbl), "{38BDF8}[%s]\n{FFFFFF}Tekan {FACC15}Y{FFFFFF} Masuk", gFactionSpots[f][fdName]);
        Create3DTextLabel(flbl, 0xFFFFFFFF, gFactionSpots[f][fdX], gFactionSpots[f][fdY], gFactionSpots[f][fdZ] + 0.75, 18.0, 0, false);
        // Dedicated On-Duty green non-rotating circle marker right beside the faction spot
        CreateColorCircle(gFactionSpots[f][fdX] + 2.5, gFactionSpots[f][fdY], gFactionSpots[f][fdZ], MARKER_COLOR_GREEN);
        new dlbl[128];
        format(dlbl, sizeof(dlbl), "{22C55E}[ON / OFF DUTY]\n{FFFFFF}%s\n{FACC15}Tekan Y di lingkaran", gFactionSpots[f][fdName]);
        Create3DTextLabel(dlbl, 0xFFFFFFFF, gFactionSpots[f][fdX] + 2.5, gFactionSpots[f][fdY], gFactionSpots[f][fdZ] + 0.75, 16.0, 0, false);
    }
    if (gDB != MYSQL_INVALID_HANDLE && mysql_errno(gDB) == 0)
    {
        mysql_tquery(gDB, "SELECT `id`,`x`,`y`,`z`,`rz` FROM `dynamic_atms` ORDER BY `id` ASC LIMIT 30", "OnAtmsLoaded");
    }
    else
    {
        SeedDefaultAtms();
    }
    gHudTimer = SetTimer("SyncAllPlayersHud", 3000, true);
    gNeedsTimer = SetTimer("DecayAllPlayersNeeds", 60000, true);
    gDataSaveTimer = SetTimer("SaveDirtyDataQuota", 30000, true);
    gCallTimer = SetTimer("ProcessActiveCalls", 1000, true);
    gSalaryTimer = SetTimer("PayFactionSalaries", 900000, true);
    InitVehicleFuelDefaults();
    InitGarkotSystem();
    InitInsuranceSpots();
    LoadDynamicGarkot();
    gWorldTimer = SetTimer("OnDynamicWorldTick", 60000, true);
    gAcTimer = SetTimer("OnServerAntiCheatTick", 3000, true);
    gBackupTimer = SetTimer("OnAutoBackupTick", 900000, true);
    SetTimer("OnPlayerRpSecondTick", 1000, true);
    SetTimer("AurionSecondTick", 1000, true);
    SetWorldTime(GetWibHour());
    SetWeather(gCurrentWeatherId);
    return 1;
}

public OnGameModeExit()
{
    if (gHudTimer != -1) KillTimer(gHudTimer);
    if (gNeedsTimer != -1) KillTimer(gNeedsTimer);
    if (gDataSaveTimer != -1) KillTimer(gDataSaveTimer);
    if (gCallTimer != -1) KillTimer(gCallTimer);
    if (gSalaryTimer != -1) KillTimer(gSalaryTimer);
    if (gWorldTimer != -1) KillTimer(gWorldTimer);
    if (gAcTimer != -1) KillTimer(gAcTimer);
    if (gBackupTimer != -1) KillTimer(gBackupTimer);
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (IsPlayerConnected(i) && PlayerData[i][pLoggedIn]) SaveAccount(i);
    }
    if (gDB != MYSQL_INVALID_HANDLE)
    {
        mysql_close(gDB);
        gDB = MYSQL_INVALID_HANDLE;
    }
    return 1;
}

public SyncAllPlayersHud()
{
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (IsPlayerConnected(i) && PlayerData[i][pLoggedIn])
        {
            SyncPlayerHud(i);
        }
    }
    return 1;
}

public DecayAllPlayersNeeds()
{
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (!IsPlayerConnected(i) || !PlayerData[i][pLoggedIn]) continue;
        if (PlayerData[i][pHunger] > 0) PlayerData[i][pHunger] -= 1;
        if (PlayerData[i][pThirst] > 0) PlayerData[i][pThirst] -= 2;
        if (PlayerData[i][pSleep] > 0)  PlayerData[i][pSleep] -= 1;
        ApplyRealNeedsEffects(i);
        if (PlayerData[i][pHunger] <= 10 || PlayerData[i][pThirst] <= 10)
        {
            SendClientMessage(i, 0xF59E0BFF, "[STATUS] Kamu lapar/haus! Gunakan /comer atau /beber.");
        }
    }
    return 1;
}

public OnPlayerConnect(playerid)
{
    pEditType[playerid] = EDIT_TYPE_NONE;
    pEditSlot[playerid] = -1;
    pEditTimer[playerid] = 0;
    pMutedSec[playerid] = 0;
    RemoveCopyGmBuildingsForPlayer(playerid);
    ResetPlayerData(playerid);
    pUcpName[playerid][0] = EOS; pIcName[playerid][0] = EOS;
    pDob[playerid][0] = EOS; pBirthplace[playerid][0] = EOS;
    pGender[playerid] = 0; pApkVer[playerid] = 1; pAuthCefSent[playerid] = false;
    pDowned[playerid] = false; pDownedSec[playerid] = 0;
    ResetPlayerWounds(playerid);
    ResetAurionPlayerState(playerid);
    pCuffed[playerid] = false; pJailSec[playerid] = 0;
    pFrozen[playerid] = false; pSpecTarget[playerid] = INVALID_PLAYER_ID;
    pHasSim[playerid] = false; pSimExpireTs[playerid] = 0; pHasIllegalItem[playerid] = false;
    pRobSpotIdx[playerid] = -1; pRobSecLeft[playerid] = 0;
    pOwnedVehHandle[playerid] = INVALID_VEHICLE_ID; pOwnedVehDbId[playerid] = 0; pOwnedVehModel[playerid] = 0;
    pHasBankCard[playerid] = false; pBankPin[playerid][0] = EOS; pBankCardTier[playerid] = 0;
    pBankCardNum[playerid][0] = EOS; pBankDailyUsed[playerid] = 0; pBankDailyDay[playerid] = 0;
    pAtmPinOk[playerid] = false; pBankTellerSession[playerid] = false;
    pCefRateCount[playerid] = 0; pCefRateSec[playerid] = 0; pAcWarnCount[playerid] = 0; pLastAcTick[playerid] = 0;

    new name[MAX_PLAYER_NAME], q[160];
    GetPlayerName(playerid, name, sizeof(name));

    SetSpawnInfo(playerid, 0, PlayerData[playerid][pSkin],
                 PlayerData[playerid][pPosX], PlayerData[playerid][pPosY], PlayerData[playerid][pPosZ],
                 PlayerData[playerid][pPosA], WEAPON_FIST, 0, WEAPON_FIST, 0, WEAPON_FIST, 0);
    TogglePlayerSpectating(playerid, true);
    SetLoginCamera(playerid);
    SetTimerEx("OnLoginCameraTimer", 250, false, "i", playerid);

    SendClientMessage(playerid, 0x38BDF8FF, "==========================================");
    SendClientMessage(playerid, 0xFFFFFFFF, "Selamat datang di {FBBF24}" SERVER_NAME "{FFFFFF}!");
    SendClientMessage(playerid, 0x94A3B8FF, "Ketik /help untuk daftar semua fitur & perintah.");
    SendClientMessage(playerid, 0x38BDF8FF, "==========================================");

    if (gDB != MYSQL_INVALID_HANDLE && mysql_errno(gDB) == 0)
    {
        mysql_format(gDB, q, sizeof(q),
            "SELECT `reason`,`admin_name`,`expires_at` FROM `bans` WHERE `username`='%e' ORDER BY `id` DESC LIMIT 1", name);
        mysql_tquery(gDB, q, "OnBanCheck", "i", playerid);
        mysql_format(gDB, q, sizeof(q),
            "SELECT `id`,`password`,`salt` FROM `accounts` WHERE `username`='%e' LIMIT 1", name);
        mysql_tquery(gDB, q, "OnAccountCheck", "i", playerid);
    }
    else
    {
        SendClientMessage(playerid, 0xEF4444FF, "[MYSQL] Database belum terhubung! Periksa mysql.ini di server.");
        new dlgMsg[400];
        dlgMsg[0] = EOS;
        strcat(dlgMsg, "{FBBF24}Database MySQL belum terhubung!{FFFFFF}\n\n");
        strcat(dlgMsg, "1. Isi host/user/password/database Lemehost di {38BDF8}mysql.ini{FFFFFF}.\n");
        strcat(dlgMsg, "2. Import {38BDF8}database/xyron_rp.sql{FFFFFF} ke phpMyAdmin Lemehost.\n");
        strcat(dlgMsg, "3. Restart server agar dialog Daftar/Login otomatis muncul.\n\n");
        strcat(dlgMsg, "Klik {22C55E}Masuk Tamu{FFFFFF} untuk langsung spawn di Bandara Los Santos.");
        ShowPlayerDialog(playerid, DLG_MYSQL_GUEST, DIALOG_STYLE_MSGBOX,
            "MySQL Belum Terhubung — Xyron RP", dlgMsg, "Masuk Tamu", "Keluar");
    }
    return 1;
}

public OnPlayerRequestClass(playerid, classid)
{
    SetPlayerPos(playerid, DEFAULT_SPAWN_X, DEFAULT_SPAWN_Y, DEFAULT_SPAWN_Z);
    SetPlayerFacingAngle(playerid, DEFAULT_SPAWN_A);
    SetLoginCamera(playerid);
    return 1;
}

public OnPlayerDisconnect(playerid, reason)
{
    if (pEditTimer[playerid] != 0)
    {
        KillTimer(pEditTimer[playerid]);
        pEditTimer[playerid] = 0;
    }
    pEditType[playerid] = EDIT_TYPE_NONE;
    pEditSlot[playerid] = -1;
    if (PlayerData[playerid][pLoggedIn])
    {
        SaveAccount(playerid);
    }
    if (pTaxiOrdering[playerid] && pTaxiDriver[playerid] != -1)
    {
        new drv = pTaxiDriver[playerid];
        if (IsPlayerConnected(drv))
        {
            pTaxiTargetPassenger[drv] = -1;
            DisablePlayerCheckpoint(drv);
            SendClientMessage(drv, 0xF59E0BFF, "[GOJEK] Penumpang keluar dari server.");
        }
    }
    pTaxiOrdering[playerid] = false;
    pTaxiDuty[playerid] = false;
    pTaxiDriver[playerid] = -1;
    pTaxiTargetPassenger[playerid] = -1;
    pBankTellerSession[playerid] = false;
    pAtmPinOk[playerid] = false;
    DespawnAndSavePlayerVehicles(playerid);
    if (PlayerData[playerid][pPersonalVeh] != INVALID_VEHICLE_ID)
    {
        DestroyVehicle(PlayerData[playerid][pPersonalVeh]);
        PlayerData[playerid][pPersonalVeh] = INVALID_VEHICLE_ID;
    }
    CleanupAurionPlayer(playerid);
    return 1;
}

public OnPlayerRequestSpawn(playerid)
{
    if (!PlayerData[playerid][pLoggedIn])
    {
        new rname[MAX_PLAYER_NAME];
        GetPlayerName(playerid, rname, sizeof(rname));
        SendAuthCefOpen(playerid, PlayerData[playerid][pRegistered], rname, "");
        SendClientMessage(playerid, 0xF59E0BFF, "[AKUN] Selesaikan login / pembuatan karakter UCP terlebih dahulu!");
        return 0;
    }
    return 1;
}

public OnPlayerSpawn(playerid)
{
    if (!PlayerData[playerid][pLoggedIn])
    {
        TogglePlayerSpectating(playerid, true);
        SetLoginCamera(playerid);
        return 1;
    }
    SetPlayerInterior(playerid, 0);
    SetPlayerVirtualWorld(playerid, 0);
    if (GetPlayerSkin(playerid) != PlayerData[playerid][pSkin])
    {
        SetPlayerSkin(playerid, PlayerData[playerid][pSkin]);
    }
    ResetPlayerMoney(playerid);
    GivePlayerMoney(playerid, PlayerData[playerid][pMoney]);
    SetPlayerScore(playerid, PlayerData[playerid][pScore]);
    ClearAnimations(playerid);
    TogglePlayerControllable(playerid, !PlayerData[playerid][pHandcuffed]);
    SetCameraBehindPlayer(playerid);
    SetTimerEx("OnPostSpawnUnfreeze", 450, false, "ii", playerid, 1);
    SetTimerEx("OnPostSpawnUnfreeze", 1200, false, "ii", playerid, 0);
    SyncPlayerHud(playerid);
    SyncPlayerInventoryCef(playerid);
    return 1;
}

public OnPlayerEnterCheckpoint(playerid)
{
    if (PlayerData[playerid][pGpsActive])
    {
        PlayerData[playerid][pGpsActive] = false;
        DisablePlayerCheckpoint(playerid);
        SyncPlayerGpsCef(playerid, false, 0.0, 0.0, 0.0, "");
        SendClientMessage(playerid, 0x22C55EFF, "[GPS] Kamu telah sampai di tujuan!");
    }
    return 1;
}

// ======================== CEF HANDLERS ========================
public OnCefBrowserInit(playerid, is_init, error_code)
{
    if (is_init)
    {
        CefShowBrowser(playerid);
        SyncPlayerHud(playerid);
    }
    return 1;
}

public OnCefClientAction(playerid, const event_data[])
{
    new Node:node;
    if (JSON_Parse(event_data, node) != 0) return 1;

    new cmd[64];
    if (JSON_GetString(node, "cmd", cmd) == 0 && cmd[0] == '/')
    {
        OnPlayerCommandText(playerid, cmd);
    }
    JSON_Cleanup(node);
    return 1;
}

public OnIncomingPacket(playerid, packetid, BitStream:bs)
{
    if (packetid == PKT_CUSTOM_CEF)
    {
        new evId = 0, jsonLen = 0, json[768];
        BS_IgnoreBits(bs, 8);
        BS_ReadValue(bs, PR_INT32, evId, PR_UINT16, jsonLen);
        if (jsonLen > 0 && jsonLen < sizeof(json))
        {
            BS_ReadValue(bs, PR_STRING, json, jsonLen);
            json[jsonLen] = EOS;

            switch (evId)
            {
                case EV_AUTH_SUBMIT: { HandleAuthSubmitPacket(playerid, json); return 1; }
                case EV_GROUP_CHAT: { if (!CheckCefRateLimit(playerid)) return 1; HandleGroupChatPacket(playerid, json); return 1; }
                case EV_HUD_SYNC: { if (!CheckCefRateLimit(playerid)) return 1; SyncPlayerHud(playerid); }
                case EV_INV_SYNC: SyncPlayerInventoryCef(playerid);
                case EV_NEARBY_PLAYERS: SyncNearbyPlayersCef(playerid);
                case EV_GPS_SET:
                {
                    new Node:node, act = 1;
                    new Float:gx = 0.0, Float:gy = 0.0, Float:gz = 13.5, glbl[48];
                    glbl[0] = EOS;
                    if (JSON_Parse(json, node) == 0)
                    {
                        new bool:bAct = true;
                        if (JSON_GetBool(node, "active", bAct) == 0) act = bAct ? 1 : 0;
                        JSON_GetFloat(node, "x", gx);
                        JSON_GetFloat(node, "y", gy);
                        JSON_GetFloat(node, "z", gz);
                        JSON_GetString(node, "label", glbl, sizeof(glbl));
                        JSON_Cleanup(node);
                    }
                    if (!act)
                    {
                        PlayerData[playerid][pGpsActive] = false;
                        DisablePlayerCheckpoint(playerid);
                        SyncPlayerGpsCef(playerid, false, 0.0, 0.0, 0.0, "");
                        SendClientMessage(playerid, 0x94A3B8FF, "[GPS] Rute GPS dihapus.");
                    }
                    else if (gx != 0.0 || gy != 0.0)
                    {
                        if (!UseData(playerid, gDataCost[COST_GPS_OPEN], "gps")) return 1;
                        PlayerData[playerid][pGpsActive] = true;
                        SetPlayerCheckpoint(playerid, gx, gy, gz, 5.0);
                        SyncPlayerGpsCef(playerid, true, gx, gy, gz, glbl);
                        new msg[96];
                        format(msg, sizeof(msg), "[GPS] Rute diarahkan ke: %s", glbl[0] ? glbl : "Titik Peta");
                        SendClientMessage(playerid, 0xFACC15FF, msg);
                    }
                }
                case EV_BANK_DATA:
                {
                    if (pBankTellerSession[playerid] || FindNearestAtm(playerid, 4.5) != -1)
                        SyncPlayerBankCef(playerid);
                    else if (UseData(playerid, gDataCost[COST_BANK_OPEN], "bank"))
                        SyncPlayerBankCef(playerid);
                }
                case EV_ADMIN_TPW:
                {
                    if (PlayerData[playerid][pAdminLevel] < STAFF_ADMIN)
                    {
                        SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] Teleport ke Waypoint khusus Admin!");
                        return 1;
                    }
                    new Node:node, Float:tx = 0.0, Float:ty = 0.0, Float:tz = 15.0;
                    if (JSON_Parse(json, node) == 0)
                    {
                        JSON_GetFloat(node, "x", tx);
                        JSON_GetFloat(node, "y", ty);
                        JSON_GetFloat(node, "z", tz);
                        JSON_Cleanup(node);
                    }
                    if (tx != 0.0 || ty != 0.0)
                    {
                        SetPlayerInterior(playerid, 0);
                        SetPlayerVirtualWorld(playerid, 0);
                        if (GetPlayerState(playerid) == PLAYER_STATE_DRIVER)
                        {
                            new vid = GetPlayerVehicleID(playerid);
                            SetVehiclePos(vid, tx, ty, tz + 1.5);
                        }
                        else
                        {
                            SetPlayerPosFindZ(playerid, tx, ty, tz);
                        }
                        new msg[96];
                        format(msg, sizeof(msg), "[ADMIN] Teleport ke waypoint (%.1f, %.1f).", tx, ty);
                        SendClientMessage(playerid, 0x38BDF8FF, msg);
                    }
                    return 1;
                }
                case EV_BANK_ACTION:
                {
                    new Node:node, act[20], amt = 0, target = INVALID_PLAYER_ID, pin[16], newPin[16], tier = 1, src[16];
                    act[0] = EOS; pin[0] = EOS; newPin[0] = EOS; src[0] = EOS;
                    if (JSON_Parse(json, node) == 0)
                    {
                        JSON_GetString(node, "act", act, sizeof(act));
                        JSON_GetInt(node, "amt", amt);
                        JSON_GetInt(node, "to", target);
                        JSON_GetString(node, "pin", pin, sizeof(pin));
                        JSON_GetString(node, "newPin", newPin, sizeof(newPin));
                        JSON_GetInt(node, "tier", tier);
                        JSON_GetString(node, "source", src, sizeof(src));
                        JSON_Cleanup(node);
                    }
                    new today = gettime() / 86400;
                    if (pBankDailyDay[playerid] != today) { pBankDailyDay[playerid] = today; pBankDailyUsed[playerid] = 0; }
                    if (!strcmp(act, "close_session", true))
                    {
                        pBankTellerSession[playerid] = false;
                        pAtmPinOk[playerid] = false;
                        return 1;
                    }
                    if (!strcmp(src, "phone", true) && !UseData(playerid, gDataCost[COST_BANK_ACTION], "bank")) return 1;
                    new refCode[24];
                    format(refCode, sizeof(refCode), "BAA%07d", 1000000 + random(8999999));

                    if (!strcmp(act, "create_card", true))
                    {
                        if (!pBankTellerSession[playerid])
                            return SendBankResultCef(playerid, false, "Buat Kartu", 0, refCode, "Kunjungi Teller Bank Asia Afrika untuk membuat kartu!");
                        if (strlen(pin) != 6)
                            return SendBankResultCef(playerid, false, "Buat Kartu", 0, refCode, "PIN ATM wajib 6 digit angka!");
                        if (tier < 1 || tier > 3) tier = 1;
                        new fee = (tier == 1) ? 0 : ((tier == 2) ? 150000 : 300000);
                        if (fee > 0 && PlayerData[playerid][pMoney] < fee && PlayerData[playerid][pBank] < fee)
                            return SendBankResultCef(playerid, false, "Buat Kartu", fee, refCode, "Saldo/Tunai kurang untuk biaya penerbitan kartu.");
                        if (fee > 0)
                        {
                            if (PlayerData[playerid][pBank] >= fee) PlayerData[playerid][pBank] -= fee;
                            else GivePlayerCash(playerid, -fee);
                        }
                        pHasBankCard[playerid] = true;
                        pBankCardTier[playerid] = tier;
                        format(pBankPin[playerid], 16, "%s", pin);
                        format(pBankCardNum[playerid], 24, "6032 1523 %04d %04d", 1000 + random(8999), 1000 + random(8999));
                        SaveExtendedAccountFields(playerid);
                        AddBankHistory(playerid, "Penerbitan Kartu Debit BAA", -fee);
                        SyncPlayerHud(playerid);
                        SyncPlayerBankCef(playerid);
                        SendBankResultCef(playerid, true, "Kartu Terbit", fee, refCode, "Kartu Debit BAA aktif & siap dipakai di ATM dan Mobile Banking!");
                    }
                    else if (!strcmp(act, "verify_pin", true))
                    {
                        if (!pHasBankCard[playerid])
                            return SendBankResultCef(playerid, false, "Verifikasi PIN", 0, refCode, "Kamu belum memiliki Kartu Debit BAA.");
                        if (!strcmp(pin, pBankPin[playerid], false) && strlen(pin) == 6)
                        {
                            pAtmPinOk[playerid] = true;
                            SendBankResultCef(playerid, true, "PIN Valid", 0, refCode, "PIN terverifikasi.");
                        }
                        else
                        {
                            SendBankResultCef(playerid, false, "PIN Salah", 0, refCode, "PIN 6 digit yang kamu masukkan salah!");
                        }
                    }
                    else if (!strcmp(act, "reset_pin", true))
                    {
                        if (!pBankTellerSession[playerid] || !pHasBankCard[playerid])
                            return SendBankResultCef(playerid, false, "Reset PIN", 0, refCode, "Hanya tersedia di Teller untuk pemilik kartu.");
                        if (strlen(newPin) != 6)
                            return SendBankResultCef(playerid, false, "Reset PIN", 0, refCode, "PIN baru wajib 6 digit angka!");
                        format(pBankPin[playerid], 16, "%s", newPin);
                        SaveExtendedAccountFields(playerid);
                        SyncPlayerBankCef(playerid);
                        SendBankResultCef(playerid, true, "Reset PIN", 0, refCode, "PIN ATM baru berhasil disimpan!");
                    }
                    else if (!strcmp(act, "replace_card", true))
                    {
                        if (!pBankTellerSession[playerid])
                            return SendBankResultCef(playerid, false, "Upgrade Kartu", 0, refCode, "Kunjungi Teller Bank untuk ganti kartu.");
                        if (tier < 1 || tier > 3) tier = 1;
                        new fee = (tier == 1) ? 25000 : ((tier == 2) ? 150000 : 300000);
                        if (PlayerData[playerid][pBank] < fee)
                            return SendBankResultCef(playerid, false, "Upgrade Kartu", fee, refCode, "Saldo rekening tidak cukup untuk biaya kartu.");
                        PlayerData[playerid][pBank] -= fee;
                        pHasBankCard[playerid] = true;
                        pBankCardTier[playerid] = tier;
                        format(pBankCardNum[playerid], 24, "6032 1523 %04d %04d", 1000 + random(8999), 1000 + random(8999));
                        SaveExtendedAccountFields(playerid);
                        AddBankHistory(playerid, "Ganti/Upgrade Kartu BAA", -fee);
                        SyncPlayerBankCef(playerid);
                        SendBankResultCef(playerid, true, "Ganti Kartu", fee, refCode, "Kartu baru berhasil diterbitkan!");
                    }
                    else if (amt <= 0)
                    {
                        SendBankResultCef(playerid, false, "Transaksi", 0, refCode, "Nominal harus lebih dari 0.");
                    }
                    else if (!strcmp(act, "deposit", true))
                    {
                        if (!pBankTellerSession[playerid] && (!pHasBankCard[playerid] || !pAtmPinOk[playerid]))
                            return SendBankResultCef(playerid, false, "Setor Tunai", amt, refCode, "Masukkan kartu & verifikasi PIN ATM terlebih dahulu.");
                        if (amt > PlayerData[playerid][pMoney])
                            SendBankResultCef(playerid, false, "Setor Tunai", amt, refCode, "Uang tunai tidak cukup.");
                        else
                        {
                            GivePlayerCash(playerid, -amt);
                            PlayerData[playerid][pBank] += amt;
                            AddBankHistory(playerid, "Setor Tunai", amt);
                            LogTransaction(playerid, "bank_deposit", "bank", amt, PlayerData[playerid][pBank], "Setor tunai BAA");
                            SyncPlayerHud(playerid);
                            SyncPlayerInventoryCef(playerid);
                            SendBankResultCef(playerid, true, "Setor Tunai", amt, refCode, "Setor tunai berhasil");
                        }
                    }
                    else if (!strcmp(act, "withdraw", true))
                    {
                        if (!pHasBankCard[playerid] && !pBankTellerSession[playerid])
                            return SendBankResultCef(playerid, false, "Tarik Tunai", amt, refCode, "Buat Kartu Debit terlebih dahulu di Teller.");
                        if (!pBankTellerSession[playerid] && !pAtmPinOk[playerid])
                            return SendBankResultCef(playerid, false, "Tarik Tunai", amt, refCode, "Verifikasi PIN ATM terlebih dahulu.");
                        new dLimit = GetBankCardDailyLimit(pBankCardTier[playerid]);
                        if (!pBankTellerSession[playerid] && dLimit > 0 && pBankDailyUsed[playerid] + amt > dLimit)
                            return SendBankResultCef(playerid, false, "Tarik Tunai", amt, refCode, "Melebihi limit harian kartu ATM.");
                        if (amt > PlayerData[playerid][pBank])
                            SendBankResultCef(playerid, false, "Tarik Tunai", amt, refCode, "Saldo bank tidak cukup.");
                        else
                        {
                            PlayerData[playerid][pBank] -= amt;
                            if (!pBankTellerSession[playerid]) pBankDailyUsed[playerid] += amt;
                            GivePlayerCash(playerid, amt);
                            AddBankHistory(playerid, "Tarik Tunai", -amt);
                            LogTransaction(playerid, "bank_withdraw", "bank", -amt, PlayerData[playerid][pBank], "Tarik tunai BAA");
                            SaveExtendedAccountFields(playerid);
                            SyncPlayerHud(playerid);
                            SyncPlayerInventoryCef(playerid);
                            SendBankResultCef(playerid, true, "Tarik Tunai", amt, refCode, "Tarik tunai berhasil");
                        }
                    }
                    else if (!strcmp(act, "transfer", true))
                    {
                        if (!pHasBankCard[playerid])
                            return SendBankResultCef(playerid, false, "Transfer", amt, refCode, "Buat Kartu Debit di Teller Bank terlebih dahulu!");
                        if (!strcmp(src, "phone", true))
                        {
                            if (pBankDailyUsed[playerid] + amt > 2500000)
                                return SendBankResultCef(playerid, false, "Transfer HP", amt, refCode, "Melebihi limit Transfer HP Rp 2.500.000/hari (pakai ATM untuk limit lebih tinggi).");
                        }
                        else if (!pBankTellerSession[playerid] && !pAtmPinOk[playerid])
                        {
                            return SendBankResultCef(playerid, false, "Transfer ATM", amt, refCode, "Verifikasi PIN ATM terlebih dahulu.");
                        }
                        // Support both playerid AND account number (270000 + pDbId)
                        new realTarget = target;
                        if (target >= 270000)
                        {
                            realTarget = INVALID_PLAYER_ID;
                            for (new k = 0; k < MAX_PLAYERS; k++)
                            {
                                if (IsPlayerConnected(k) && PlayerData[k][pLoggedIn] && (270000 + PlayerData[k][pDbId]) == target)
                                {
                                    realTarget = k;
                                    break;
                                }
                            }
                        }
                        if (realTarget == playerid || realTarget < 0 || realTarget >= MAX_PLAYERS || !IsPlayerConnected(realTarget) || !PlayerData[realTarget][pLoggedIn])
                            SendBankResultCef(playerid, false, "Transfer", amt, refCode, "ID/No. Rekening penerima tidak ditemukan / offline.");
                        else if (amt > PlayerData[playerid][pBank])
                            SendBankResultCef(playerid, false, "Transfer", amt, refCode, "Saldo bank tidak cukup.");
                        else
                        {
                            new dLimit = GetBankCardDailyLimit(pBankCardTier[playerid]);
                            if (!pBankTellerSession[playerid] && dLimit > 0 && pBankDailyUsed[playerid] + amt > dLimit)
                                return SendBankResultCef(playerid, false, "Transfer", amt, refCode, "Melebihi limit transaksi harian kartu.");
                            new senderName[MAX_PLAYER_NAME], tName[MAX_PLAYER_NAME], hTxt[40], msg[128];
                            GetPlayerName(playerid, senderName, sizeof(senderName));
                            GetPlayerName(realTarget, tName, sizeof(tName));
                            PlayerData[playerid][pBank] -= amt;
                            pBankDailyUsed[playerid] += amt;
                            PlayerData[realTarget][pBank] += amt;
                            format(hTxt, sizeof(hTxt), "Ke %s", tName);
                            AddBankHistory(playerid, hTxt, -amt);
                            format(hTxt, sizeof(hTxt), "Dari %s", senderName);
                            AddBankHistory(realTarget, hTxt, amt);
                            LogTransaction(playerid, "bank_transfer_out", "bank", -amt, PlayerData[playerid][pBank], tName);
                            LogTransaction(realTarget, "bank_transfer_in", "bank", amt, PlayerData[realTarget][pBank], senderName);
                            SaveExtendedAccountFields(playerid);
                            format(msg, sizeof(msg), "[BANK] Transfer Rp %d ke %s (ID %d) berhasil!", amt, tName, realTarget);
                            SendClientMessage(playerid, 0x22C55EFF, msg);
                            format(msg, sizeof(msg), "[BANK] Menerima transfer Rp %d dari %s (ID %d).", amt, senderName, playerid);
                            SendClientMessage(realTarget, 0x22C55EFF, msg);
                            SyncPlayerBankCef(realTarget);
                            SendBankResultCef(playerid, true, "Transfer", amt, refCode, "Transfer dana berhasil dikirim!");
                        }
                    }
                    SyncPlayerBankCef(playerid);
                }
                case EV_TAXI_LIST: SyncTaxiStateCef(playerid);
                case EV_TAXI_DUTY:
                {
                    new Node:node, bool:on = false;
                    if (JSON_Parse(json, node) == 0)
                    {
                        JSON_GetBool(node, "on", on);
                        JSON_Cleanup(node);
                    }
                    if (PlayerData[playerid][pFaction] != FACTION_GOJEK)
                    {
                        pTaxiDuty[playerid] = false;
                        SendClientMessage(playerid, 0xEF4444FF, "[GOJEK] Hanya anggota Fraksi Gojek yang bisa ON-DUTY sebagai Driver!");
                        SyncTaxiStateCef(playerid);
                        return 1;
                    }
                    pTaxiDuty[playerid] = on;
                    PlayerData[playerid][pFactionDuty] = on;
                    if (!on && pTaxiTargetPassenger[playerid] != -1)
                    {
                        new pax = pTaxiTargetPassenger[playerid];
                        if (IsPlayerConnected(pax)) pTaxiDriver[pax] = -1;
                        pTaxiTargetPassenger[playerid] = -1;
                        DisablePlayerCheckpoint(playerid);
                    }
                    if (on) SendClientMessage(playerid, 0x22C55EFF, "[GOJEK] Mode Driver ON-DUTY! Siap menerima orderan.");
                    else SendClientMessage(playerid, 0xFACC15FF, "[GOJEK] Mode Driver OFF-DUTY.");
                    BroadcastTaxiDrivers();
                    SyncTaxiStateCef(playerid);
                }
                case EV_TAXI_ORDER:
                {
                    new Node:node, mode[12], note[64];
                    mode[0] = EOS;
                    note[0] = EOS;
                    if (JSON_Parse(json, node) == 0)
                    {
                        JSON_GetString(node, "mode", mode, sizeof(mode));
                        JSON_GetString(node, "note", note, sizeof(note));
                        JSON_Cleanup(node);
                    }
                    if (!UseData(playerid, gDataCost[COST_GOJEK_ORDER], "gojek")) return 1;
                    if (!strcmp(mode, "gofood", true)) format(pTaxiMode[playerid], 12, "gofood");
                    else if (!strcmp(mode, "gosend", true)) format(pTaxiMode[playerid], 12, "gosend");
                    else format(pTaxiMode[playerid], 12, "goride");
                    new Float:px, Float:py, Float:pz;
                    GetPlayerPos(playerid, px, py, pz);
                    pTaxiOrdering[playerid] = true;
                    pTaxiDriver[playerid] = -1;
                    pTaxiOrderX[playerid] = px;
                    pTaxiOrderY[playerid] = py;
                    pTaxiOrderZ[playerid] = pz;
                    if (note[0]) format(pTaxiNote[playerid], 64, "%s", note);
                    else format(pTaxiNote[playerid], 64, "Lokasi saat ini");
                    for (new d = 0; d < MAX_PLAYERS; d++) pTaxiRejected[d][playerid] = false;

                    new name[MAX_PLAYER_NAME], msg[144], modeTag[12];
                    if (!strcmp(pTaxiMode[playerid], "gofood", true)) format(modeTag, sizeof(modeTag), "GOFOOD");
                    else if (!strcmp(pTaxiMode[playerid], "gosend", true)) format(modeTag, sizeof(modeTag), "GOSEND");
                    else format(modeTag, sizeof(modeTag), "GORIDE");
                    GetPlayerName(playerid, name, sizeof(name));
                    format(msg, sizeof(msg), "[GOJEK | %s] Order baru dari %s (ID %d): %s", modeTag, name, playerid, pTaxiNote[playerid]);
                    new onlineDrivers = 0;
                    for (new d = 0; d < MAX_PLAYERS; d++)
                    {
                        if (IsPlayerConnected(d) && pTaxiDuty[d] && d != playerid)
                        {
                            SendClientMessage(d, 0xFACC15FF, msg);
                            onlineDrivers++;
                        }
                    }
                    format(msg, sizeof(msg), "[GOJEK] Pesanan dikirim! Driver online: %d", onlineDrivers);
                    SendClientMessage(playerid, 0x22C55EFF, msg);
                    BroadcastTaxiDrivers();
                    SyncTaxiStateCef(playerid);
                }
                case EV_TAXI_ACTION:
                {
                    new Node:node, act[16], pid = -1;
                    if (JSON_Parse(json, node) == 0)
                    {
                        JSON_GetString(node, "act", act, sizeof(act));
                        JSON_GetInt(node, "pid", pid);
                        JSON_Cleanup(node);
                    }
                    if (!strcmp(act, "cancel", true))
                    {
                        if (pTaxiDriver[playerid] != -1 && IsPlayerConnected(pTaxiDriver[playerid]))
                        {
                            new drv = pTaxiDriver[playerid];
                            pTaxiTargetPassenger[drv] = -1;
                            DisablePlayerCheckpoint(drv);
                            SendClientMessage(drv, 0xF59E0BFF, "[GOJEK] Penumpang membatalkan pesanan.");
                            SyncTaxiStateCef(drv);
                        }
                        pTaxiOrdering[playerid] = false;
                        pTaxiDriver[playerid] = -1;
                        SendClientMessage(playerid, 0x94A3B8FF, "[GOJEK] Pesanan dibatalkan.");
                    }
                    else if (!strcmp(act, "reject", true))
                    {
                        if (pid >= 0 && pid < MAX_PLAYERS) pTaxiRejected[playerid][pid] = true;
                        SendClientMessage(playerid, 0x94A3B8FF, "[GOJEK] Orderan dilewati/ditolak.");
                    }
                    else if (!strcmp(act, "accept", true))
                    {
                        if (pid >= 0 && pid < MAX_PLAYERS && IsPlayerConnected(pid) && pTaxiOrdering[pid] && pTaxiDriver[pid] == -1)
                        {
                            pTaxiDriver[pid] = playerid;
                            pTaxiTargetPassenger[playerid] = pid;
                            new Float:tx, Float:ty, Float:tz;
                            GetPlayerPos(pid, tx, ty, tz);
                            pTaxiOrderX[pid] = tx; pTaxiOrderY[pid] = ty; pTaxiOrderZ[pid] = tz;
                            PlayerData[playerid][pGpsActive] = true;
                            SetPlayerCheckpoint(playerid, tx, ty, tz, 6.0);
                            new pName[MAX_PLAYER_NAME], dName[MAX_PLAYER_NAME], msg[128];
                            GetPlayerName(pid, pName, sizeof(pName));
                            GetPlayerName(playerid, dName, sizeof(dName));
                            format(msg, sizeof(msg), "Jemput %s", pName);
                            SyncPlayerGpsCef(playerid, true, tx, ty, tz, msg);
                            format(msg, sizeof(msg), "[GOJEK] Order diterima! ShareLoc %s (ID %d) aktif di GPS.", pName, pid);
                            SendClientMessage(playerid, 0x22C55EFF, msg);
                            format(msg, sizeof(msg), "[GOJEK] Driver %s (ID %d) mengonfirmasi pesananmu!", dName, playerid);
                            SendClientMessage(pid, 0x22C55EFF, msg);
                            SyncTaxiStateCef(pid);
                        }
                        else
                        {
                            SendClientMessage(playerid, 0xEF4444FF, "[GOJEK] Pesanan sudah diambil / dibatalkan.");
                        }
                    }
                    else if (!strcmp(act, "complete", true))
                    {
                        new pax = pTaxiTargetPassenger[playerid];
                        if (pax != -1 && IsPlayerConnected(pax))
                        {
                            pTaxiOrdering[pax] = false;
                            pTaxiDriver[pax] = -1;
                            SendClientMessage(pax, 0x22C55EFF, "[GOJEK] Driver sudah sampai! Terima kasih.");
                            SyncTaxiStateCef(pax);
                        }
                        pTaxiTargetPassenger[playerid] = -1;
                        DisablePlayerCheckpoint(playerid);
                        PlayerData[playerid][pGpsActive] = false;
                        SyncPlayerGpsCef(playerid, false, 0.0, 0.0, 0.0, "");
                        SendClientMessage(playerid, 0x22C55EFF, "[GOJEK] Pesanan selesai!");
                    }
                    BroadcastTaxiDrivers();
                    SyncTaxiStateCef(playerid);
                }
                case EV_TWT_FEED: { if (UseData(playerid, gDataCost[COST_X_REFRESH], "x")) SyncTwitFeedCef(playerid); }
                case EV_TWT_POST:
                {
                    new Node:node, act[16], twtTxt[120], tid = -1;
                    act[0] = EOS; twtTxt[0] = EOS;
                    if (JSON_Parse(json, node) == 0)
                    {
                        JSON_GetString(node, "act", act, sizeof(act));
                        JSON_GetString(node, "text", twtTxt, sizeof(twtTxt));
                        JSON_GetInt(node, "id", tid);
                        JSON_Cleanup(node);
                    }
                    if (!strcmp(act, "like", true))
                    {
                        for (new i = 0; i < gTwitCount; i++)
                        {
                            if (gTwitId[i] == tid) { gTwitLikes[i]++; break; }
                        }
                        BroadcastTwitFeed();
                    }
                    else if (strlen(twtTxt) > 0)
                    {
                        new bool:hasPhoto = (strfind(json, "\"photo\":true") != -1);
                        new costX = hasPhoto ? gDataCost[COST_X_PHOTO] : gDataCost[COST_X_POST];
                        if (!UseData(playerid, costX, "x")) return 1;
                        new name[MAX_PLAYER_NAME], msg[160];
                        GetPlayerName(playerid, name, sizeof(name));
                        if (gTwitCount >= MAX_TWT_POSTS)
                        {
                            for (new i = 0; i < MAX_TWT_POSTS - 1; i++)
                            {
                                gTwitId[i] = gTwitId[i + 1];
                                format(gTwitAuthor[i], MAX_PLAYER_NAME, "%s", gTwitAuthor[i + 1]);
                                format(gTwitText[i], 120, "%s", gTwitText[i + 1]);
                                gTwitLikes[i] = gTwitLikes[i + 1];
                            }
                            gTwitCount = MAX_TWT_POSTS - 1;
                        }
                        gTwitId[gTwitCount] = gTwitNextId++;
                        format(gTwitAuthor[gTwitCount], MAX_PLAYER_NAME, "%s", name);
                        format(gTwitText[gTwitCount], 120, "%s", twtTxt);
                        gTwitLikes[gTwitCount] = 0;
                        gTwitCount++;
                        format(msg, sizeof(msg), "[X] @%s: %s", name, twtTxt);
                        SendClientMessageToAll(0x38BDF8FF, msg);
                        LogPhoneMessage(name, PlayerData[playerid][pPhoneNumber], "ALL", "twt", twtTxt);
                        BroadcastTwitFeed();
                    }
                }
                case EV_AIRDROP:
                {
                    new Node:node, target = -1, kind[24], label[64];
                    kind[0] = EOS; label[0] = EOS;
                    if (JSON_Parse(json, node) == 0)
                    {
                        JSON_GetInt(node, "to", target);
                        JSON_GetString(node, "kind", kind, sizeof(kind));
                        JSON_GetString(node, "label", label, sizeof(label));
                        JSON_Cleanup(node);
                    }
                    if (target == playerid || target < 0 || target >= MAX_PLAYERS || !IsPlayerConnected(target))
                    {
                        SendClientMessage(playerid, 0xEF4444FF, "[AIRDROP] Perangkat tujuan tidak ditemukan.");
                    }
                    else
                    {
                        new Float:px, Float:py, Float:pz, Float:ox, Float:oy, Float:oz;
                        GetPlayerPos(playerid, px, py, pz);
                        GetPlayerPos(target, ox, oy, oz);
                        if (VectorSize(px - ox, py - oy, pz - oz) > MAX_AIRDROP_DIST)
                        {
                            SendClientMessage(playerid, 0xEF4444FF, "[AIRDROP] Perangkat terlalu jauh (maks 10m).");
                        }
                        else
                        {
                            new senderName[MAX_PLAYER_NAME], escLbl[96], outJson[220];
                            GetPlayerName(playerid, senderName, sizeof(senderName));
                            EscapeJsonSafe(label, escLbl, sizeof(escLbl));
                            format(outJson, sizeof(outJson),
                                   "{\"fromId\":%d,\"fromName\":\"%s\",\"fromPhone\":\"%s\",\"kind\":\"%s\",\"label\":\"%s\"}",
                                   playerid, senderName, PlayerData[playerid][pPhoneNumber], kind[0] ? kind : "contact", escLbl);
                            SendApkCefPacket(target, EV_AIRDROP, outJson);
                            SendClientMessage(playerid, 0x38BDF8FF, "[AIRDROP] Berhasil dikirim ke perangkat terdekat!");
                        }
                    }
                }
                case EV_SHOP_OPEN:
                {
                    new Node:node, mode[16];
                    mode[0] = EOS;
                    if (JSON_Parse(json, node) == 0)
                    {
                        JSON_GetString(node, "mode", mode, sizeof(mode));
                        JSON_Cleanup(node);
                    }
                    OpenShopUi(playerid, !strcmp(mode, "elektronik", true));
                }
                case EV_SHOP_BUY:
                {
                    new Node:node, itemType = 0, qty = 1, mode[16], kind[16], packId[24];
                    mode[0] = EOS; kind[0] = EOS; packId[0] = EOS;
                    if (JSON_Parse(json, node) == 0)
                    {
                        JSON_GetInt(node, "t", itemType);
                        JSON_GetInt(node, "q", qty);
                        JSON_GetString(node, "mode", mode, sizeof(mode));
                        JSON_GetString(node, "kind", kind, sizeof(kind));
                        JSON_GetString(node, "packId", packId, sizeof(packId));
                        JSON_Cleanup(node);
                    }
                    if (!strcmp(kind, "data", true))
                    {
                        if (!IsPlayerNearElecShop(playerid))
                        {
                            SendClientMessage(playerid, 0xEF4444FF, "[TOKO] Kamu harus berada di Tech Zone (Toko Elektronik) untuk membeli paket data!");
                            return 1;
                        }
                        new found = -1;
                        for (new p = 0; p < sizeof(gDataPacks); p++)
                        {
                            if (!strcmp(gDataPacks[p][dpId], packId, true)) { found = p; break; }
                        }
                        if (found == -1)
                        {
                            SendClientMessage(playerid, 0xEF4444FF, "[TOKO] Paket data tidak valid.");
                        }
                        else if (PlayerData[playerid][pMoney] < gDataPacks[found][dpPrice])
                        {
                            SendClientMessage(playerid, 0xEF4444FF, "[TOKO] Uang tunai tidak cukup untuk membeli paket data!");
                        }
                        else
                        {
                            GivePlayerCash(playerid, -gDataPacks[found][dpPrice]);
                            PlayerData[playerid][pDataKB] += gDataPacks[found][dpKb];
                            if (PlayerData[playerid][pDataKB] > PlayerData[playerid][pDataMaxKB])
                                PlayerData[playerid][pDataMaxKB] = PlayerData[playerid][pDataKB];
                            PlayerData[playerid][pWarnedLowData] = false;
                            PlayerData[playerid][pDataDirty] = true;
                            AddBankHistory(playerid, gDataPacks[found][dpName], -gDataPacks[found][dpPrice]);
                            new msg[128];
                            format(msg, sizeof(msg), "[TOKO] Berhasil membeli %s seharga Rp %d!", gDataPacks[found][dpName], gDataPacks[found][dpPrice]);
                            SendClientMessage(playerid, 0x22C55EFF, msg);
                            SyncPlayerHud(playerid);
                            SyncPlayerDataCef(playerid);
                        }
                        OpenShopUi(playerid, true);
                        return 1;
                    }
                    if (qty <= 0) qty = 1;
                    if (qty > 20) qty = 20;
                    if (itemType <= ITEM_NONE || itemType >= sizeof(gItemMeta) || gItemMeta[itemType][imPrice] <= 0)
                    {
                        SendClientMessage(playerid, 0xEF4444FF, "[TOKO] Barang tidak valid.");
                    }
                    else
                    {
                        new total = gItemMeta[itemType][imPrice] * qty;
                        if (PlayerData[playerid][pMoney] < total)
                        {
                            SendClientMessage(playerid, 0xEF4444FF, "[TOKO] Uang tunai tidak cukup!");
                        }
                        else if (!AddPlayerItem(playerid, itemType, qty))
                        {
                            SendClientMessage(playerid, 0xEF4444FF, "[TOKO] Tas kamu penuh / terlalu berat!");
                        }
                        else
                        {
                            GivePlayerCash(playerid, -total);
                            new msg[128];
                            format(msg, sizeof(msg), "[TOKO] Membeli %dx %s seharga Rp %d.", qty, gItemMeta[itemType][imName], total);
                            SendClientMessage(playerid, 0x22C55EFF, msg);
                            SyncPlayerHud(playerid);
                            SyncPlayerInventoryCef(playerid);
                        }
                    }
                    OpenShopUi(playerid, !strcmp(mode, "elektronik", true));
                }
                case EV_UI_OPEN:
                {
                    if (strfind(json, "phone") != -1 || strfind(json, "bank") != -1 || strfind(json, "taxi") != -1 || strfind(json, "uber") != -1 || strfind(json, "twt") != -1 || strfind(json, "airdrop") != -1)
                    {
                        SyncPlayerPhoneCef(playerid);
                        SyncPlayerBankCef(playerid);
                        SyncTwitFeedCef(playerid);
                        SyncTaxiStateCef(playerid);
                        SyncNearbyPlayersCef(playerid);
                    }
                    if (strfind(json, "inventory") != -1)
                    {
                        SyncPlayerInventoryCef(playerid);
                        SyncNearbyPlayersCef(playerid);
                    }
                    SyncPlayerDataCef(playerid);
                    SyncPlayerFactionCef(playerid);
                }
                case EV_DATA_SYNC: SyncPlayerDataCef(playerid);
                case EV_DATA_WIFI:
                {
                    new Node:node, bool:en = false;
                    if (JSON_Parse(json, node) == 0)
                    {
                        JSON_GetBool(node, "enabled", en);
                        JSON_Cleanup(node);
                    }
                    PlayerData[playerid][pWifiEnabled] = en;
                    SyncPlayerDataCef(playerid);
                    SendClientMessage(playerid, 0x38BDF8FF, IsPlayerOnValidWifi(playerid) ? "[WIFI] Terhubung ke WiFi (kuota gratis)." : (en ? "[WIFI] Di luar jangkauan WiFi properti." : "[WIFI] WiFi dimatikan."));
                }
                case EV_DATA_TICK:
                {
                    new Node:node, app[16], qual[16];
                    app[0] = EOS; qual[0] = EOS;
                    if (JSON_Parse(json, node) == 0)
                    {
                        JSON_GetString(node, "app", app, sizeof(app));
                        JSON_GetString(node, "quality", qual, sizeof(qual));
                        JSON_Cleanup(node);
                    }
                    new nowT = gettime();
                    new elapsed = nowT - PlayerData[playerid][pDataLastTick];
                    if (PlayerData[playerid][pDataLastTick] == 0) elapsed = 15;
                    if (elapsed < 5) return 1; // Anti-cheat: abaikan spam tick terlalu cepat
                    if (elapsed > 30) elapsed = 30;
                    PlayerData[playerid][pDataLastTick] = nowT;
                    new kbCost = 0;
                    if (!strcmp(app, "yt", true) || !strcmp(app, "youtube", true))
                    {
                        new perMin = gDataCost[COST_YT_360_MIN];
                        if (!strcmp(qual, "tiny", true) || !strcmp(qual, "144p", true)) perMin = gDataCost[COST_YT_144_MIN];
                        else if (!strcmp(qual, "small", true) || !strcmp(qual, "240p", true) || !strcmp(qual, "medium", true) || !strcmp(qual, "360p", true)) perMin = gDataCost[COST_YT_360_MIN];
                        else if (!strcmp(qual, "hd720", true) || !strcmp(qual, "large", true) || !strcmp(qual, "720p", true)) perMin = gDataCost[COST_YT_720_MIN];
                        else if (!strcmp(qual, "hd1080", true) || !strcmp(qual, "1080p", true)) perMin = gDataCost[COST_YT_1080_MIN];
                        kbCost = (perMin * elapsed) / 60;
                    }
                    else if (!strcmp(app, "gps", true))
                    {
                        kbCost = (gDataCost[COST_GPS_NAV_MIN] * elapsed) / 60;
                    }
                    else if (!strcmp(app, "gojek", true))
                    {
                        kbCost = (gDataCost[COST_GOJEK_TRACK_MIN] * elapsed) / 60;
                    }
                    if (kbCost > 0) UseData(playerid, kbCost, app);
                }
                case EV_CALL_ACTION:
                {
                    new Node:node, act[16], tid = -1;
                    act[0] = EOS;
                    if (JSON_Parse(json, node) == 0)
                    {
                        JSON_GetString(node, "action", act, sizeof(act));
                        JSON_GetInt(node, "targetId", tid);
                        JSON_Cleanup(node);
                    }
                    if (!strcmp(act, "end", true))
                    {
                        new peer = PlayerData[playerid][pCallTarget];
                        PlayerData[playerid][pCallTarget] = INVALID_PLAYER_ID;
                        PlayerData[playerid][pCallIsVideo] = false;
                        PlayerData[playerid][pActiveCallSec] = 0;
                        if (peer >= 0 && peer < MAX_PLAYERS && IsPlayerConnected(peer))
                        {
                            PlayerData[peer][pCallTarget] = INVALID_PLAYER_ID;
                            PlayerData[peer][pCallIsVideo] = false;
                            PlayerData[peer][pActiveCallSec] = 0;
                            SendApkCefPacket(peer, EV_CALL_ACTION, "{\"action\":\"ended\"}");
                        }
                    }
                    else if (!strcmp(act, "start", true) || !strcmp(act, "video", true))
                    {
                        new bool:isVc = !strcmp(act, "video", true);
                        new initCost = isVc ? gDataCost[COST_VC_SEC] : gDataCost[COST_CALL_SEC];
                        if (!UseData(playerid, initCost, isVc ? "vc" : "call")) return 1;
                        PlayerData[playerid][pCallIsVideo] = isVc;
                        PlayerData[playerid][pActiveCallSec] = 1;
                        if (tid >= 0 && tid < MAX_PLAYERS && tid != playerid && IsPlayerConnected(tid))
                        {
                            PlayerData[playerid][pCallTarget] = tid;
                            PlayerData[tid][pCallTarget] = playerid;
                        }
                    }
                }
                case EV_CHAT_SEND:
                {
                    new Node:node, app[12], bool:photo = false, bool:ytLoad = false, bool:gpsSearch = false, vnSec = 0;
                    app[0] = EOS;
                    if (JSON_Parse(json, node) == 0)
                    {
                        JSON_GetString(node, "app", app, sizeof(app));
                        JSON_GetBool(node, "photo", photo);
                        JSON_GetBool(node, "ytLoad", ytLoad);
                        JSON_GetBool(node, "gpsSearch", gpsSearch);
                        JSON_GetInt(node, "vnSec", vnSec);
                        JSON_Cleanup(node);
                    }
                    if (ytLoad) { UseData(playerid, gDataCost[COST_YT_LOAD], "yt"); return 1; }
                    if (gpsSearch) { UseData(playerid, gDataCost[COST_GPS_SEARCH], "gps"); return 1; }
                    if (vnSec > 0) { if (vnSec > 60) vnSec = 60; UseData(playerid, vnSec * gDataCost[COST_VOICENOTE_SEC], app[0] ? app : "wa"); return 1; }
                    UseData(playerid, photo ? gDataCost[COST_SEND_PHOTO] : gDataCost[COST_CHAT_TEXT], app[0] ? app : "wa");
                }
                case EV_GOJEK_ACTION:
                {
                    new Node:node, mode[12], note[64], item[40];
                    mode[0] = EOS; note[0] = EOS; item[0] = EOS;
                    if (JSON_Parse(json, node) == 0)
                    {
                        JSON_GetString(node, "mode", mode, sizeof(mode));
                        JSON_GetString(node, "note", note, sizeof(note));
                        JSON_GetString(node, "item", item, sizeof(item));
                        JSON_Cleanup(node);
                    }
                    if (!UseData(playerid, gDataCost[COST_GOJEK_ORDER], "gojek")) return 1;
                    new Float:px, Float:py, Float:pz;
                    GetPlayerPos(playerid, px, py, pz);
                    pTaxiOrdering[playerid] = true;
                    pTaxiDriver[playerid] = -1;
                    pTaxiOrderX[playerid] = px; pTaxiOrderY[playerid] = py; pTaxiOrderZ[playerid] = pz;
                    format(pTaxiMode[playerid], 12, "%s", mode[0] ? mode : "goride");
                    format(pTaxiItem[playerid], 40, "%s", item);
                    format(pTaxiNote[playerid], 64, "[%s] %s%s%s", pTaxiMode[playerid], item, item[0] ? " - " : "", note[0] ? note : "Lokasi saat ini");
                    for (new d = 0; d < MAX_PLAYERS; d++) pTaxiRejected[d][playerid] = false;
                    BroadcastTaxiDrivers();
                    SyncTaxiStateCef(playerid);
                    SendClientMessage(playerid, 0x22C55EFF, "[GOJEK] Pesanan dikirim! Menunggu driver menerima...");
                }
                case EV_INV_USE:
                {
                    new Node:node, slot = -1;
                    if (JSON_Parse(json, node) == 0)
                    {
                        JSON_GetInt(node, "s", slot);
                        JSON_Cleanup(node);
                    }
                    if (slot >= 0 && slot < MAX_INV_SLOTS)
                    {
                        new t = PlayerData[playerid][pInvType][slot];
                        if (t > ITEM_NONE && PlayerData[playerid][pInvQty][slot] > 0)
                        {
                            UsePlayerItemByType(playerid, t);
                        }
                    }
                    SyncPlayerInventoryCef(playerid);
                }
                case EV_INV_DROP:
                {
                    new Node:node, slot = -1, qty = 1, itemType = 0;
                    if (JSON_Parse(json, node) == 0)
                    {
                        JSON_GetInt(node, "s", slot);
                        JSON_GetInt(node, "q", qty);
                        JSON_GetInt(node, "t", itemType);
                        JSON_Cleanup(node);
                    }
                    if (qty <= 0) qty = 1;
                    new Float:px, Float:py, Float:pz, Float:pa;
                    GetPlayerPos(playerid, px, py, pz);
                    GetPlayerFacingAngle(playerid, pa);
                    new Float:dx = px - floatsin(pa, degrees) * 0.9;
                    new Float:dy = py + floatcos(pa, degrees) * 0.9;
                    new Float:dz = pz - 0.8;

                    if (slot == -1 || itemType == ITEM_MONEY)
                    {
                        if (qty > PlayerData[playerid][pMoney]) qty = PlayerData[playerid][pMoney];
                        if (qty > 0 && CreateGroundDrop(ITEM_MONEY, qty, dx, dy, dz) != -1)
                        {
                            GivePlayerCash(playerid, -qty);
                            new msg[96];
                            format(msg, sizeof(msg), "[DROP] Kamu menjatuhkan uang Rp %d ke tanah.", qty);
                            SendClientMessage(playerid, 0xF59E0BFF, msg);
                            SyncPlayerHud(playerid);
                            SyncInventoryNearPos(dx, dy, dz, 5.0);
                        }
                    }
                    else if (slot >= 0 && slot < MAX_INV_SLOTS)
                    {
                        new t = PlayerData[playerid][pInvType][slot];
                        new have = PlayerData[playerid][pInvQty][slot];
                        if (t > ITEM_NONE && have > 0)
                        {
                            if (qty > have) qty = have;
                            if (CreateGroundDrop(t, qty, dx, dy, dz) != -1)
                            {
                                PlayerData[playerid][pInvQty][slot] -= qty;
                                if (PlayerData[playerid][pInvQty][slot] <= 0)
                                {
                                    PlayerData[playerid][pInvType][slot] = ITEM_NONE;
                                    PlayerData[playerid][pInvQty][slot] = 0;
                                }
                                new msg[96];
                                format(msg, sizeof(msg), "[DROP] Kamu menjatuhkan %dx %s ke tanah.", qty, gItemMeta[t][imName]);
                                SendClientMessage(playerid, 0xF59E0BFF, msg);
                                SyncInventoryNearPos(dx, dy, dz, 5.0);
                            }
                            else
                            {
                                SendClientMessage(playerid, 0xEF4444FF, "[DROP] Batas item di tanah penuh.");
                            }
                        }
                    }
                    SyncPlayerInventoryCef(playerid);
                }
                case EV_INV_PICKUP:
                {
                    new Node:node, dropIdx = -1, qty = 0;
                    if (JSON_Parse(json, node) == 0)
                    {
                        JSON_GetInt(node, "id", dropIdx);
                        JSON_GetInt(node, "q", qty);
                        JSON_Cleanup(node);
                    }
                    if (dropIdx >= 0 && dropIdx < MAX_GROUND_DROPS && GroundDrops[dropIdx][gdActive])
                    {
                        new Float:px, Float:py, Float:pz;
                        GetPlayerPos(playerid, px, py, pz);
                        new Float:gx = GroundDrops[dropIdx][gdX];
                        new Float:gy = GroundDrops[dropIdx][gdY];
                        new Float:gz = GroundDrops[dropIdx][gdZ];
                        if (VectorSize(px - gx, py - gy, pz - gz) <= MAX_DROP_DIST)
                        {
                            new t = GroundDrops[dropIdx][gdItemType];
                            new have = GroundDrops[dropIdx][gdQty];
                            if (qty <= 0 || qty > have) qty = have;
                            if (t == ITEM_MONEY)
                            {
                                GivePlayerCash(playerid, qty);
                                GroundDrops[dropIdx][gdQty] -= qty;
                                if (GroundDrops[dropIdx][gdQty] <= 0) DestroyGroundDrop(dropIdx);
                                else UpdateGroundDropLabel(dropIdx);
                                new msg[96];
                                format(msg, sizeof(msg), "[GROUND] Kamu mengambil uang Rp %d.", qty);
                                SendClientMessage(playerid, 0x22C55EFF, msg);
                                SyncPlayerHud(playerid);
                                SyncInventoryNearPos(gx, gy, gz, 5.0);
                            }
                            else if (AddPlayerItem(playerid, t, qty))
                            {
                                GroundDrops[dropIdx][gdQty] -= qty;
                                if (GroundDrops[dropIdx][gdQty] <= 0) DestroyGroundDrop(dropIdx);
                                else UpdateGroundDropLabel(dropIdx);
                                new msg[96];
                                format(msg, sizeof(msg), "[GROUND] Kamu mengambil %dx %s.", qty, gItemMeta[t][imName]);
                                SendClientMessage(playerid, 0x22C55EFF, msg);
                                SyncInventoryNearPos(gx, gy, gz, 5.0);
                            }
                            else
                            {
                                SendClientMessage(playerid, 0xEF4444FF, "[INV] Tas kamu penuh atau terlalu berat!");
                            }
                        }
                        else
                        {
                            SendClientMessage(playerid, 0xEF4444FF, "[GROUND] Kamu terlalu jauh dari item tersebut!");
                        }
                    }
                    SyncPlayerInventoryCef(playerid);
                }
                case EV_INV_GIVE:
                {
                    new Node:node, slot = -1, target = INVALID_PLAYER_ID, qty = 1, itemType = 0;
                    if (JSON_Parse(json, node) == 0)
                    {
                        JSON_GetInt(node, "s", slot);
                        JSON_GetInt(node, "to", target);
                        JSON_GetInt(node, "q", qty);
                        JSON_GetInt(node, "t", itemType);
                        JSON_Cleanup(node);
                    }
                    if (qty <= 0) qty = 1;
                    if (target == playerid || target < 0 || target >= MAX_PLAYERS || !IsPlayerConnected(target) || !PlayerData[target][pLoggedIn])
                    {
                        SendClientMessage(playerid, 0xEF4444FF, "[GIVE] Pemain tujuan tidak valid / offline.");
                        return 1;
                    }
                    new Float:px, Float:py, Float:pz, Float:ox, Float:oy, Float:oz;
                    GetPlayerPos(playerid, px, py, pz);
                    GetPlayerPos(target, ox, oy, oz);
                    if (VectorSize(px - ox, py - oy, pz - oz) > MAX_GIVE_DIST)
                    {
                        SendClientMessage(playerid, 0xEF4444FF, "[GIVE] Pemain terlalu jauh (maks 4.0 meter)!");
                        return 1;
                    }
                    new senderName[MAX_PLAYER_NAME], tName[MAX_PLAYER_NAME], msg[128];
                    GetPlayerName(playerid, senderName, sizeof(senderName));
                    GetPlayerName(target, tName, sizeof(tName));

                    if (slot == -1 || itemType == ITEM_MONEY)
                    {
                        if (qty > PlayerData[playerid][pMoney]) qty = PlayerData[playerid][pMoney];
                        if (qty > 0)
                        {
                            GivePlayerCash(playerid, -qty);
                            GivePlayerCash(target, qty);
                            format(msg, sizeof(msg), "[GIVE] Kamu memberi Rp %d ke %s (ID %d).", qty, tName, target);
                            SendClientMessage(playerid, 0x22C55EFF, msg);
                            format(msg, sizeof(msg), "[GIVE] %s (ID %d) memberimu uang Rp %d.", senderName, playerid, qty);
                            SendClientMessage(target, 0x22C55EFF, msg);
                            SyncPlayerHud(playerid);
                            SyncPlayerHud(target);
                        }
                    }
                    else if (slot >= 0 && slot < MAX_INV_SLOTS)
                    {
                        new t = PlayerData[playerid][pInvType][slot];
                        new have = PlayerData[playerid][pInvQty][slot];
                        if (t > ITEM_NONE && have > 0)
                        {
                            if (qty > have) qty = have;
                            if (AddPlayerItem(target, t, qty))
                            {
                                PlayerData[playerid][pInvQty][slot] -= qty;
                                if (PlayerData[playerid][pInvQty][slot] <= 0)
                                {
                                    PlayerData[playerid][pInvType][slot] = ITEM_NONE;
                                    PlayerData[playerid][pInvQty][slot] = 0;
                                }
                                format(msg, sizeof(msg), "[GIVE] Kamu memberi %dx %s ke %s (ID %d).", qty, gItemMeta[t][imName], tName, target);
                                SendClientMessage(playerid, 0x22C55EFF, msg);
                                format(msg, sizeof(msg), "[GIVE] %s (ID %d) memberimu %dx %s.", senderName, playerid, qty, gItemMeta[t][imName]);
                                SendClientMessage(target, 0x22C55EFF, msg);
                            }
                            else
                            {
                                SendClientMessage(playerid, 0xEF4444FF, "[GIVE] Tas pemain tujuan penuh!");
                            }
                        }
                    }
                    SyncPlayerInventoryCef(playerid);
                    SyncPlayerInventoryCef(target);
                }
                case EV_AURION_ACTION:   HandleAurionActionPacket(playerid, json);
                case EV_GARAGE_SYNC:     HandlePhoneGaragePacket(playerid, json);
                case EV_CRYPTO_ACTION:   HandlePhoneCryptoPacket(playerid, json);
                case EV_INVOICE_ACTION:  HandlePhoneInvoicePacket(playerid, json);
                case EV_DARKCHAT_ACTION: HandlePhoneDarkChatPacket(playerid, json);
            }
        }
        return 1;
    }
    return 1;
}

// ======================== DIALOG HANDLER ========================
public OnDialogResponse(playerid, dialogid, response, listitem, inputtext[])
{
    if (HandleVehicleDialogs(playerid, dialogid, response, listitem, inputtext)) return 1;
    switch (dialogid)
    {
        case DLG_MYSQL_GUEST:
        {
            if (!response) return Kick(playerid);
            PlayerData[playerid][pDbId] = 0;
            PlayerData[playerid][pLoggedIn] = true;
            FinishPlayerSpawn(playerid);
            SendClientMessage(playerid, 0xFBBF24FF, "[MODE TAMU] Kamu spawn di Bandara Los Santos! (Progres tidak disimpan sebelum MySQL disetting).");
            SendClientMessage(playerid, 0x38BDF8FF, "[INFO] Ketik /help atau /veh 560 untuk memunculkan mobil di dekatmu.");
            return 1;
        }
        case DLG_REGISTER:
        {
            if (!response) return Kick(playerid);
            if (strlen(inputtext) < 4)
            {
                return ShowPlayerDialog(playerid, DLG_REGISTER, DIALOG_STYLE_PASSWORD,
                    "Daftar — Xyron RP", "{EF4444}Password minimal 4 karakter!\nMasukkan password baru:", "Daftar", "Keluar");
            }
            new name[MAX_PLAYER_NAME], q[320];
            GetPlayerName(playerid, name, sizeof(name));
            GenerateSalt(PlayerData[playerid][pSalt], 17);
            SHA256_PassHash(inputtext, PlayerData[playerid][pSalt], PlayerData[playerid][pPassHash], 65);
            mysql_format(gDB, q, sizeof(q),
                "INSERT INTO `accounts` (`username`,`password`,`salt`,`phone_number`) VALUES ('%e','%e','%e','%e')",
                name, PlayerData[playerid][pPassHash], PlayerData[playerid][pSalt], PlayerData[playerid][pPhoneNumber]);
            mysql_tquery(gDB, q, "OnAccountCreated", "i", playerid);
            return 1;
        }
        case DLG_LOGIN:
        {
            if (!response) return Kick(playerid);
            new hash[65];
            SHA256_PassHash(inputtext, PlayerData[playerid][pSalt], hash, sizeof(hash));
            if (strcmp(hash, PlayerData[playerid][pPassHash], false) != 0)
            {
                return ShowPlayerDialog(playerid, DLG_LOGIN, DIALOG_STYLE_PASSWORD,
                    "Login — Xyron RP", "{EF4444}Password salah!\nMasukkan password akunmu:", "Masuk", "Keluar");
            }
            new q[256];
            mysql_format(gDB, q, sizeof(q),
                "SELECT * FROM `accounts` WHERE `id`=%d LIMIT 1", PlayerData[playerid][pDbId]);
            mysql_tquery(gDB, q, "OnAccountLoaded", "i", playerid);
            return 1;
        }
        case DLG_INVENTORY:
        {
            if (!response) return 1;
            new seen = 0, foundSlot = -1;
            for (new i = 0; i < MAX_INV_SLOTS; i++)
            {
                if (PlayerData[playerid][pInvType][i] <= ITEM_NONE || PlayerData[playerid][pInvQty][i] <= 0) continue;
                if (seen == listitem) { foundSlot = i; break; }
                seen++;
            }
            if (foundSlot == -1) return 1;
            PlayerData[playerid][pSelectedInvSlot] = foundSlot;
            new title[64];
            format(title, sizeof(title), "Item: %s (%dx)",
                   gItemMeta[PlayerData[playerid][pInvType][foundSlot]][imName],
                   PlayerData[playerid][pInvQty][foundSlot]);
            ShowPlayerDialog(playerid, DLG_INV_ACTION, DIALOG_STYLE_LIST, title,
                             "Gunakan Item\nBuang ke Tanah (Ground)\nBerikan ke Pemain Terdekat", "OK", "Kembali");
            return 1;
        }
        case DLG_INV_ACTION:
        {
            if (!response) return ShowInventoryDialog(playerid);
            new slot = PlayerData[playerid][pSelectedInvSlot];
            if (slot < 0 || slot >= MAX_INV_SLOTS) return 1;
            new t = PlayerData[playerid][pInvType][slot];
            if (t <= ITEM_NONE || PlayerData[playerid][pInvQty][slot] <= 0) return 1;

            if (listitem == 0)
            {
                UsePlayerItemByType(playerid, t);
            }
            else if (listitem == 1)
            {
                new Float:px, Float:py, Float:pz;
                GetPlayerPos(playerid, px, py, pz);
                if (CreateGroundDrop(t, 1, px + 0.8, py, pz - 0.8) != -1)
                {
                    RemovePlayerItem(playerid, t, 1);
                    SendClientMessage(playerid, 0xF59E0BFF, "[INV] 1 item dijatuhkan ke tanah.");
                }
            }
            else if (listitem == 2)
            {
                new target = GetNearestPlayer(playerid, 4.0);
                if (target == INVALID_PLAYER_ID)
                    return SendClientMessage(playerid, 0xEF4444FF, "[INV] Tidak ada pemain di dekatmu.");
                if (AddPlayerItem(target, t, 1) && RemovePlayerItem(playerid, t, 1))
                {
                    SendClientMessage(playerid, 0x22C55EFF, "[INV] Item berhasil diberikan.");
                    SendClientMessage(target, 0x22C55EFF, "[INV] Kamu menerima 1 item dari pemain di dekatmu.");
                }
            }
            SyncPlayerInventoryCef(playerid);
            return 1;
        }
        case DLG_PHONE_MENU:
        {
            if (!response) return 1;
            switch (listitem)
            {
                case 0:
                {
                    SyncPlayerBankCef(playerid);
                    SendOpenUi(playerid, "bank");
                }
                case 1: ShowGpsDialog(playerid);
                case 2: ShowPlayerDialog(playerid, DLG_WA_MENU, DIALOG_STYLE_LIST, "WhatsApp",
                                         "Kirim Status WhatsApp\nKirim Pesan Grup RP\nKirim SMS Pribadi", "Pilih", "Kembali");
                case 3:
                {
                    new body[512], line[64];
                    body[0] = EOS;
                    for (new i = 0; i < PlayerData[playerid][pContactCount]; i++)
                    {
                        format(line, sizeof(line), "%s — %s\n", pContactName[playerid][i], pContactNum[playerid][i]);
                        strcat(body, line);
                    }
                    strcat(body, "{22C55E}+ Tambah Kontak Baru");
                    ShowPlayerDialog(playerid, DLG_CONTACTS_MENU, DIALOG_STYLE_LIST, "Kontak HP", body, "Pilih", "Kembali");
                }
                case 4:
                {
                    ShowPlayerDialog(playerid, DLG_SHOP_MENU, DIALOG_STYLE_TABLIST_HEADERS, "Marketplace RP",
                        "Item\tHarga\nRoti Lapis\tRp 25\nAir Mineral\tRp 15\nRadio\tRp 150\nRepair Kit\tRp 250\nLockpick\tRp 120",
                        "Beli", "Tutup");
                }
                case 5: { new cMv[8] = "/mv"; OnPlayerCommandText(playerid, cMv); }
                case 6: { SyncTaxiStateCef(playerid); SendOpenUi(playerid, "uber"); }
                case 7: SendClientMessage(playerid, 0xFACC15FF, "[IKLAN] Gunakan /iklan [pesan] untuk memasang iklan.");
                case 8:
                {
                    new msg[96];
                    format(msg, sizeof(msg), "[HP] Nomor HP kamu: {38BDF8}%s", PlayerData[playerid][pPhoneNumber]);
                    SendClientMessage(playerid, 0xFFFFFFFF, msg);
                }
            }
            return 1;
        }
        case DLG_BANK_MENU:
        {
            if (!response) return ShowPhoneDialog(playerid);
            if (listitem == 0)
                ShowPlayerDialog(playerid, DLG_BANK_DEPOSIT, DIALOG_STYLE_INPUT, "Setor Tunai", "Masukkan jumlah Rp untuk disetor:", "Setor", "Kembali");
            else if (listitem == 1)
                ShowPlayerDialog(playerid, DLG_BANK_WITHDRAW, DIALOG_STYLE_INPUT, "Tarik Tunai", "Masukkan jumlah Rp untuk ditarik:", "Tarik", "Kembali");
            else if (listitem == 2)
                ShowPlayerDialog(playerid, DLG_BANK_TRANSFER, DIALOG_STYLE_INPUT, "Transfer Bank", "Format: [playerid] [jumlah]\nContoh: 0 5000", "Kirim", "Kembali");
            return 1;
        }
        case DLG_BANK_DEPOSIT:
        {
            if (!response) return 1;
            new amt = strval(inputtext);
            if (amt <= 0 || amt > PlayerData[playerid][pMoney])
                return SendClientMessage(playerid, 0xEF4444FF, "[BANK] Jumlah tidak valid atau uang tunai kurang.");
            GivePlayerCash(playerid, -amt);
            PlayerData[playerid][pBank] += amt;
            SyncPlayerHud(playerid);
            SendClientMessage(playerid, 0x22C55EFF, "[BANK] Setor tunai berhasil!");
            return 1;
        }
        case DLG_BANK_WITHDRAW:
        {
            if (!response) return 1;
            new amt = strval(inputtext);
            if (amt <= 0 || amt > PlayerData[playerid][pBank])
                return SendClientMessage(playerid, 0xEF4444FF, "[BANK] Jumlah tidak valid atau saldo bank kurang.");
            PlayerData[playerid][pBank] -= amt;
            GivePlayerCash(playerid, amt);
            SyncPlayerHud(playerid);
            SendClientMessage(playerid, 0x22C55EFF, "[BANK] Tarik tunai berhasil!");
            return 1;
        }
        case DLG_BANK_TRANSFER:
        {
            if (!response) return 1;
            new sp = strfind(inputtext, " ");
            if (sp <= 0) return SendClientMessage(playerid, 0xEF4444FF, "[BANK] Gunakan format: [playerid] [jumlah]");
            new sId[8], sAmt[16];
            strmid(sId, inputtext, 0, sp, sizeof(sId));
            strmid(sAmt, inputtext, sp + 1, strlen(inputtext), sizeof(sAmt));
            new tid = strval(sId), amt = strval(sAmt);
            if (!IsPlayerConnected(tid) || amt <= 0 || amt > PlayerData[playerid][pBank])
                return SendClientMessage(playerid, 0xEF4444FF, "[BANK] Pemain tidak ditemukan atau saldo kurang.");
            PlayerData[playerid][pBank] -= amt;
            PlayerData[tid][pBank] += amt;
            SyncPlayerHud(playerid);
            SyncPlayerHud(tid);
            SendClientMessage(playerid, 0x22C55EFF, "[BANK] Transfer berhasil dikirim.");
            SendClientMessage(tid, 0x22C55EFF, "[BANK] Kamu menerima transfer masuk ke rekening!");
            return 1;
        }
        case DLG_GPS_MENU:
        {
            if (!response) return 1;
            if (listitem == sizeof(gGpsPlaces))
            {
                PlayerData[playerid][pGpsActive] = false;
                DisablePlayerCheckpoint(playerid);
                SyncPlayerGpsCef(playerid, false, 0.0, 0.0, 0.0, "");
                SendClientMessage(playerid, 0x94A3B8FF, "[GPS] Rute GPS dihapus.");
                return 1;
            }
            if (listitem >= 0 && listitem < sizeof(gGpsPlaces))
            {
                PlayerData[playerid][pGpsActive] = true;
                PlayerData[playerid][pGpsX] = gGpsPlaces[listitem][gX];
                PlayerData[playerid][pGpsY] = gGpsPlaces[listitem][gY];
                PlayerData[playerid][pGpsZ] = gGpsPlaces[listitem][gZ];
                SetPlayerCheckpoint(playerid, gGpsPlaces[listitem][gX], gGpsPlaces[listitem][gY], gGpsPlaces[listitem][gZ], 6.0);
                SyncPlayerGpsCef(playerid, true, gGpsPlaces[listitem][gX], gGpsPlaces[listitem][gY], gGpsPlaces[listitem][gZ], gGpsPlaces[listitem][gName]);
                new msg[96];
                format(msg, sizeof(msg), "[GPS] Rute diarahkan ke: {A855F7}%s", gGpsPlaces[listitem][gName]);
                SendClientMessage(playerid, 0xFFFFFFFF, msg);
            }
            return 1;
        }
        case DLG_SHOP_MENU:
        {
            if (!response) return 1;
            static const shopItems[] = {ITEM_SANDWICH, ITEM_WATER, ITEM_RADIO, ITEM_REPAIRKIT, ITEM_LOCKPICK};
            if (listitem < 0 || listitem >= sizeof(shopItems)) return 1;
            new itemType = shopItems[listitem];
            new price = gItemMeta[itemType][imPrice];
            if (PlayerData[playerid][pMoney] < price)
                return SendClientMessage(playerid, 0xEF4444FF, "[SHOP] Uang tunai tidak cukup.");
            if (!AddPlayerItem(playerid, itemType, 1))
                return SendClientMessage(playerid, 0xEF4444FF, "[SHOP] Inventory penuh!");
            GivePlayerCash(playerid, -price);
            SyncPlayerHud(playerid);
            SyncPlayerInventoryCef(playerid);
            new msg[96];
            format(msg, sizeof(msg), "[SHOP] Membeli 1x %s seharga Rp %d.", gItemMeta[itemType][imName], price);
            SendClientMessage(playerid, 0x22C55EFF, msg);
            return 1;
        }
        case DLG_FASHION_MENU:
        {
            if (!response) return 1;
            switch (listitem)
            {
                case 0: SetPlayerAttachedObject(playerid, 1, 19036, 2, 0.08, 0.03, 0.0, 90.0, 90.0, 0.0); // Topi
                case 1: SetPlayerAttachedObject(playerid, 1, 19006, 2, 0.09, 0.03, 0.0, 90.0, 90.0, 0.0); // Kacamata
                case 2: SetPlayerAttachedObject(playerid, 1, 19077, 1, 0.12, -0.10, 0.0, 0.0, 0.0, 0.0);  // Tas
                case 3: RemovePlayerAttachedObject(playerid, 1);
            }
            SendClientMessage(playerid, 0x38BDF8FF, "[FASHION] Aksesoris karakter diperbarui.");
            return 1;
        }
        case DLG_INVOICE_MENU:
        {
            if (!response) return 1;
            if (listitem < 0 || listitem >= PlayerData[playerid][pInvoiceCount]) return 1;
            new amt = PlayerData[playerid][pInvoiceAmount][listitem];
            if (amt <= 0) return 1;
            if (PlayerData[playerid][pBank] < amt)
                return SendClientMessage(playerid, 0xEF4444FF, "[INVOICE] Saldo bank tidak cukup untuk membayar tagihan.");
            PlayerData[playerid][pBank] -= amt;
            PlayerData[playerid][pInvoiceAmount][listitem] = 0;
            if (gDB != MYSQL_INVALID_HANDLE && pInvoiceDbId[playerid][listitem] > 0)
            {
                new q[128];
                mysql_format(gDB, q, sizeof(q), "UPDATE `player_invoices` SET `paid`=1 WHERE `id`=%d", pInvoiceDbId[playerid][listitem]);
                mysql_tquery(gDB, q);
            }
            SendClientMessage(playerid, 0x22C55EFF, "[INVOICE] Tagihan berhasil dibayar!");
            SyncPlayerHud(playerid);
            return 1;
        }
        case DLG_MY_VEHICLE:
        {
            if (!response) return 1;
            switch (listitem)
            {
                case 0:
                {
                    if (PlayerData[playerid][pPersonalVeh] != INVALID_VEHICLE_ID)
                        DestroyVehicle(PlayerData[playerid][pPersonalVeh]);
                    new Float:px, Float:py, Float:pz, Float:pa;
                    GetPlayerPos(playerid, px, py, pz);
                    GetPlayerFacingAngle(playerid, pa);
                    PlayerData[playerid][pPersonalVeh] = CreateVehicle(PlayerData[playerid][pPersonalVehModel], px + 3.0, py, pz, pa, 3, 1, -1);
                    SendClientMessage(playerid, 0x22C55EFF, "[MV] Kendaraan pribadi berhasil dipanggil.");
                }
                case 1: ToggleVehicleParam(playerid, 2); // lock
                case 2: ToggleVehicleParam(playerid, 1); // lights
                case 3: ToggleVehicleParam(playerid, 3); // hood
                case 4: ToggleVehicleParam(playerid, 4); // trunk
                case 5: ToggleVehicleParam(playerid, 0); // engine
            }
            return 1;
        }
        case DLG_CONTACTS_MENU:
        {
            if (!response) return ShowPhoneDialog(playerid);
            if (listitem == PlayerData[playerid][pContactCount])
            {
                ShowPlayerDialog(playerid, DLG_CONTACT_ADD, DIALOG_STYLE_INPUT, "Tambah Kontak",
                                 "Format: Nama Nomor\nContoh: Budi 08123456", "Simpan", "Batal");
            }
            return 1;
        }
        case DLG_CONTACT_ADD:
        {
            if (!response) return 1;
            if (PlayerData[playerid][pContactCount] >= MAX_CONTACTS)
                return SendClientMessage(playerid, 0xEF4444FF, "[KONTAK] Buku kontak penuh.");
            new sp = strfind(inputtext, " ");
            if (sp <= 0) return SendClientMessage(playerid, 0xEF4444FF, "[KONTAK] Gunakan format: Nama Nomor");
            new idx = PlayerData[playerid][pContactCount]++;
            strmid(pContactName[playerid][idx], inputtext, 0, sp, 24);
            strmid(pContactNum[playerid][idx], inputtext, sp + 1, strlen(inputtext), 16);
            if (gDB != MYSQL_INVALID_HANDLE && PlayerData[playerid][pDbId] > 0)
            {
                new q[192];
                mysql_format(gDB, q, sizeof(q),
                    "INSERT INTO `player_contacts` (`account_id`,`name`,`phone_number`) VALUES (%d,'%e','%e')",
                    PlayerData[playerid][pDbId], pContactName[playerid][idx], pContactNum[playerid][idx]);
                mysql_tquery(gDB, q);
            }
            SendClientMessage(playerid, 0x22C55EFF, "[KONTAK] Kontak baru disimpan!");
            return 1;
        }
        case DLG_WA_MENU:
        {
            if (!response) return ShowPhoneDialog(playerid);
            ShowPlayerDialog(playerid, DLG_WA_BROADCAST, DIALOG_STYLE_INPUT, "WhatsApp",
                             "Tulis status / pesan grup:", "Kirim", "Batal");
            return 1;
        }
        case DLG_WA_BROADCAST:
        {
            if (!response || strlen(inputtext) == 0) return 1;
            new name[MAX_PLAYER_NAME], msg[160];
            GetPlayerName(playerid, name, sizeof(name));
            format(msg, sizeof(msg), "[WA] %s: %s", name, inputtext);
            SendClientMessageToAll(0x22C55EFF, msg);
            LogPhoneMessage(name, PlayerData[playerid][pPhoneNumber], "GROUP", "wa", inputtext);
            return 1;
        }
    }
    return 0;
}

// ======================== COMMAND PARSER ========================
public OnPlayerCommandText(playerid, cmdtext[])
{
    if (!PlayerData[playerid][pLoggedIn])
    {
        if (!strcmp(cmdtext, "/login", true) || !strcmp(cmdtext, "/ucp", true))
        {
            new lname[MAX_PLAYER_NAME];
            GetPlayerName(playerid, lname, sizeof(lname));
            if (pAuthCefSent[playerid])
            {
                SendAuthCefOpen(playerid, PlayerData[playerid][pRegistered], lname, "");
            }
            else if (gDB != MYSQL_INVALID_HANDLE && mysql_errno(gDB) == 0)
            {
                new lq[160];
                mysql_format(gDB, lq, sizeof(lq),
                    "SELECT `id`,`password`,`salt` FROM `accounts` WHERE `username`='%e' LIMIT 1", lname);
                mysql_tquery(gDB, lq, "OnAccountCheck", "i", playerid);
            }
            SendClientMessage(playerid, 0x38BDF8FF, "[AKUN] Membuka ulang layar login UCP...");
            return 1;
        }
        SendClientMessage(playerid, 0xEF4444FF, "[AKUN] Silakan login terlebih dahulu. Ketik /login untuk membuka ulang form UCP.");
        return 1;
    }

    new cmd[32], params[128];
    new sp = strfind(cmdtext, " ");
    if (sp == -1)
    {
        strmid(cmd, cmdtext, 0, strlen(cmdtext), sizeof(cmd));
        params[0] = EOS;
    }
    else
    {
        strmid(cmd, cmdtext, 0, sp, sizeof(cmd));
        strmid(params, cmdtext, sp + 1, strlen(cmdtext), sizeof(params));
    }

    // ---- Bantuan & Statistik ----
    if (HandleAdminModCommands(playerid, cmd, params)) return 1;
    if (HandleAurionCommands(playerid, cmd, params)) return 1;
    if (HandleEmsPoliceCrimeCommands(playerid, cmd, params)) return 1;
    if (HandleVehicleRpCommands(playerid, cmd, params)) return 1;
    if (!strcmp(cmd, "/help", true))
    {
        SendClientMessage(playerid, 0xFBBF24FF, "=== Panduan Bermain Xyron RP ===");
        SendClientMessage(playerid, 0xFFFFFFFF, "Antarmuka: Gunakan ikon HP, Tas (Inventory), Peta, dan Menu Radial di layar.");
        SendClientMessage(playerid, 0xFFFFFFFF, "Lokasi Interaktif: Tekan tombol Y di dekat Toko 24/7, Tech Zone, Bank/ATM & Fraksi.");
        SendClientMessage(playerid, 0xFFFFFFFF, "Roleplay & Umum: /me, /do, /b, /pay, /stats, /kuota, /stuck, /save");
        SendClientMessage(playerid, 0xFFFFFFFF, "Kendaraan & Garasi: /dealership, /myveh, /parkveh, /garkot, /storeveh, /takeveh, /asuransi, /refuel, /bengkel");
        SendClientMessage(playerid, 0xFFFFFFFF, "Fraksi: /duty, /f, /polisi, /ems");
        return 1;
    }
    // ---- Router Internal Tombol UI / HUD / Radial / Inventory (bukan diketik manual player) ----
    if (!strcmp(cmd, "/app", true))
    {
        if (!strcmp(params, "lock", true))     { ToggleVehicleParam(playerid, 2); return 1; }
        if (!strcmp(params, "engine", true))   { ToggleVehicleParam(playerid, 0); return 1; }
        if (!strcmp(params, "lights", true))   { ToggleVehicleParam(playerid, 1); return 1; }
        if (!strcmp(params, "hood", true))     { ToggleVehicleParam(playerid, 3); return 1; }
        if (!strcmp(params, "trunk", true) || !strcmp(params, "bagasi", true)) { ToggleVehicleParam(playerid, 4); return 1; }
        if (!strcmp(params, "mv", true))
        {
            ShowPlayerDialog(playerid, DLG_MY_VEHICLE, DIALOG_STYLE_LIST, "Kendaraan Saya",
                             "Panggil Kendaraan Pribadi\nKunci / Buka Kunci\nLampu\nKap Mesin (Hood)\nBagasi (Trunk)\nMesin On/Off",
                             "Pilih", "Tutup");
            return 1;
        }
        if (!strcmp(params, "inv", true))      { SyncPlayerInventoryCef(playerid); SyncNearbyPlayersCef(playerid); SendOpenUi(playerid, "inventory"); return 1; }
        if (!strcmp(params, "phone", true))    { SyncPlayerPhoneCef(playerid); SyncPlayerBankCef(playerid); SyncTwitFeedCef(playerid); SyncTaxiStateCef(playerid); SyncNearbyPlayersCef(playerid); SyncPhoneGarageCef(playerid); SyncPhoneCryptoCef(playerid); SyncPhoneInvoiceCef(playerid); SyncPhoneDarkChatCef(playerid); SendOpenUi(playerid, "phone"); return 1; }
        if (!strcmp(params, "fashion", true))  { ShowPlayerDialog(playerid, DLG_FASHION_MENU, DIALOG_STYLE_LIST, "Fashion & Aksesoris", "Topi Keren\nKacamata Hitam\nTas Ransel\nLepas Aksesoris", "Pakai", "Tutup"); return 1; }
        if (!strcmp(params, "doc", true))      { ShowDocumentCard(playerid, playerid, 0); return 1; }
        if (!strcmp(params, "kta_see", true))  { ShowDocumentCard(playerid, playerid, 1); return 1; }
        if (!strcmp(params, "bpjs_see", true)) { ShowDocumentCard(playerid, playerid, 2); return 1; }
        if (!strcmp(params, "sks_see", true))  { ShowDocumentCard(playerid, playerid, 3); return 1; }
        if (!strcmp(params, "kta_show", true)) { new t = GetNearestPlayer(playerid, 4.0); if (t == INVALID_PLAYER_ID) t = playerid; ShowDocumentCard(playerid, t, 1); return 1; }
        if (!strcmp(params, "bpjs_show", true)){ new t = GetNearestPlayer(playerid, 4.0); if (t == INVALID_PLAYER_ID) t = playerid; ShowDocumentCard(playerid, t, 2); return 1; }
        if (!strcmp(params, "sks_show", true)) { new t = GetNearestPlayer(playerid, 4.0); if (t == INVALID_PLAYER_ID) t = playerid; ShowDocumentCard(playerid, t, 3); return 1; }
        if (!strcmp(params, "invoice", true))
        {
            new body[256], line[64]; body[0] = EOS;
            for (new i = 0; i < PlayerData[playerid][pInvoiceCount]; i++)
            {
                format(line, sizeof(line), "%s — Rp %d %s\n", pInvoiceReason[playerid][i], PlayerData[playerid][pInvoiceAmount][i],
                       (PlayerData[playerid][pInvoiceAmount][i] > 0) ? "{EF4444}(Belum Lunas)" : "{22C55E}(Lunas)");
                strcat(body, line);
            }
            ShowPlayerDialog(playerid, DLG_INVOICE_MENU, DIALOG_STYLE_LIST, "Daftar Invoice", body, "Bayar", "Tutup");
            return 1;
        }
        if (!strcmp(params, "eat", true))      { UsePlayerItemByType(playerid, ITEM_SANDWICH); return 1; }
        if (!strcmp(params, "drink", true))    { UsePlayerItemByType(playerid, ITEM_WATER); return 1; }
        if (!strcmp(params, "radio", true))    { UsePlayerItemByType(playerid, ITEM_RADIO); return 1; }
        if (!strcmp(params, "cuff", true))     { UsePlayerItemByType(playerid, ITEM_HANDCUFFS); return 1; }
        if (!strcmp(params, "repair", true))   { UsePlayerItemByType(playerid, ITEM_REPAIRKIT); return 1; }
        if (!strcmp(params, "lockpick", true)) { UsePlayerItemByType(playerid, ITEM_LOCKPICK); return 1; }
        return 1;
    }
    // ---- Blokir /cmd untuk semua fitur berbasis UI/tombol/HP/Y ----
    if (!strcmp(cmd, "/shop", true) || !strcmp(cmd, "/toko", true) || !strcmp(cmd, "/elektronik", true) || !strcmp(cmd, "/tech", true)
        || !strcmp(cmd, "/bank", true) || !strcmp(cmd, "/atm", true) || !strcmp(cmd, "/wa", true) || !strcmp(cmd, "/gps", true)
        || !strcmp(cmd, "/cleargps", true) || !strcmp(cmd, "/taxi", true) || !strcmp(cmd, "/gojek", true) || !strcmp(cmd, "/kerjataxi", true)
        || !strcmp(cmd, "/iklan", true) || !strcmp(cmd, "/twt", true) || !strcmp(cmd, "/call", true) || !strcmp(cmd, "/sms", true)
        || !strcmp(cmd, "/airdrop", true) || !strcmp(cmd, "/cam", true) || !strcmp(cmd, "/contacts", true)
        || !strcmp(cmd, "/m", true) || !strcmp(cmd, "/inv", true) || !strcmp(cmd, "/inventory", true) || !strcmp(cmd, "/fashion", true)
        || !strcmp(cmd, "/c", true) || !strcmp(cmd, "/hp", true) || !strcmp(cmd, "/phone", true)
        || !strcmp(cmd, "/doc", true) || !strcmp(cmd, "/id", true) || !strcmp(cmd, "/invoice", true)
        || !strcmp(cmd, "/lihatkta", true) || !strcmp(cmd, "/lihatbpjs", true) || !strcmp(cmd, "/lihatsks", true)
        || !strcmp(cmd, "/showkta", true) || !strcmp(cmd, "/showbpjs", true) || !strcmp(cmd, "/showsks", true)
        || !strcmp(cmd, "/comer", true) || !strcmp(cmd, "/makan", true) || !strcmp(cmd, "/beber", true) || !strcmp(cmd, "/minum", true)
        || !strcmp(cmd, "/radio", true) || !strcmp(cmd, "/algemar", true) || !strcmp(cmd, "/borgol", true)
        || !strcmp(cmd, "/repair", true) || !strcmp(cmd, "/lockpick", true)
        || !strcmp(cmd, "/mv", true) || !strcmp(cmd, "/lock", true) || !strcmp(cmd, "/engine", true)
        || !strcmp(cmd, "/lights", true) || !strcmp(cmd, "/hood", true) || !strcmp(cmd, "/trunk", true) || !strcmp(cmd, "/bagasi", true))
    {
        SendClientMessage(playerid, 0xF59E0BFF, "[INFO] Fitur ini diakses lewat UI (ikon HP, Tas, Menu Radial, atau tekan Y di lokasi), bukan lewat /cmd.");
        return 1;
    }
    if (!strcmp(cmd, "/stats", true))
    {
        new name[MAX_PLAYER_NAME], cashStr[28], bankStr[28], dlg[1024], vehCnt = 0;
        GetPlayerName(playerid, name, sizeof(name));
        FormatRupiah(PlayerData[playerid][pMoney], cashStr, sizeof(cashStr));
        FormatRupiah(PlayerData[playerid][pBank], bankStr, sizeof(bankStr));
        for (new s = 0; s < MAX_VEH_PER_PLAYER; s++) if (gPlayerVeh[playerid][s][pvExists]) vehCnt++;
        new fId = PlayerData[playerid][pFaction];
        if (fId < 0 || fId >= sizeof(gFactionNames)) fId = 0;
        new line[160], genderStr[12], cardStr[16], dutyStr[12], ktaStr[8], bpjsStr[8], sksStr[8], icDisp[32], dobDisp[16], bpDisp[32];
        if (pGender[playerid]) format(genderStr, sizeof(genderStr), "Wanita"); else format(genderStr, sizeof(genderStr), "Pria");
        if (pHasBankCard[playerid]) format(cardStr, sizeof(cardStr), "AKTIF"); else format(cardStr, sizeof(cardStr), "Belum Ada");
        if (PlayerData[playerid][pFactionDuty]) format(dutyStr, sizeof(dutyStr), "ON DUTY"); else format(dutyStr, sizeof(dutyStr), "OFF DUTY");
        if (PlayerData[playerid][pHasKTA]) format(ktaStr, sizeof(ktaStr), "YA"); else format(ktaStr, sizeof(ktaStr), "TIDAK");
        if (PlayerData[playerid][pHasBPJS]) format(bpjsStr, sizeof(bpjsStr), "YA"); else format(bpjsStr, sizeof(bpjsStr), "TIDAK");
        if (PlayerData[playerid][pHasSKS]) format(sksStr, sizeof(sksStr), "YA"); else format(sksStr, sizeof(sksStr), "TIDAK");
        if (pIcName[playerid][0]) format(icDisp, sizeof(icDisp), "%s", pIcName[playerid]); else format(icDisp, sizeof(icDisp), "%s", name);
        if (pDob[playerid][0]) format(dobDisp, sizeof(dobDisp), "%s", pDob[playerid]); else format(dobDisp, sizeof(dobDisp), "-");
        if (pBirthplace[playerid][0]) format(bpDisp, sizeof(bpDisp), "%s", pBirthplace[playerid]); else format(bpDisp, sizeof(bpDisp), "-");
        dlg[0] = EOS;
        format(line, sizeof(line), "{38BDF8}=== STATISTIK KARAKTER ==={FFFFFF}\nUCP\t\t: %s\nNama IC\t\t: %s (ID: %d)\n", pUcpName[playerid], icDisp, playerid);
        strcat(dlg, line);
        format(line, sizeof(line), "Gender\t\t: %s\nTgl Lahir\t\t: %s\nAsal Kota\t\t: %s\nNo. HP\t\t: %s\n\n", genderStr, dobDisp, bpDisp, PlayerData[playerid][pPhoneNumber]);
        strcat(dlg, line);
        format(line, sizeof(line), "{22C55E}=== KEUANGAN & BANK ==={FFFFFF}\nUang Tunai\t: %s\nSaldo Bank\t: %s\nNo. Rekening\t: %d\nKartu ATM\t: %s\n\n", cashStr, bankStr, PlayerData[playerid][pDbId] > 0 ? (270000 + PlayerData[playerid][pDbId]) : 0, cardStr);
        strcat(dlg, line);
        format(line, sizeof(line), "{FACC15}=== KONDISI & ROLEPLAY ==={FFFFFF}\nFraksi\t\t: %s (Rank %d | %s)\nAdmin Level\t: %d\n", gFactionNames[fId], PlayerData[playerid][pFactionRank], dutyStr, PlayerData[playerid][pAdminLevel]);
        strcat(dlg, line);
        format(line, sizeof(line), "Lapar/Haus\t: %d%% / %d%%\nTidur/Stres\t: %d%% / %d%%\nKendaraan\t: %d / %d unit\n", PlayerData[playerid][pHunger], PlayerData[playerid][pThirst], PlayerData[playerid][pSleep], PlayerData[playerid][pStress], vehCnt, MAX_VEH_PER_PLAYER);
        strcat(dlg, line);
        format(line, sizeof(line), "Dokumen\t\t: KTA [%s] | BPJS [%s] | SKS [%s]\nWarn / Jail\t: %d / %d dtk", ktaStr, bpjsStr, sksStr, pWarnCount[playerid], pJailSec[playerid]);
        strcat(dlg, line);
        ShowPlayerDialog(playerid, 9850, DIALOG_STYLE_MSGBOX, "Statistik Karakter", dlg, "Tutup", "");
        return 1;
    }
    if (!strcmp(cmd, "/unfreeze", true) || !strcmp(cmd, "/stuck", true))
    {
        new Float:ux, Float:uy, Float:uz;
        GetPlayerPos(playerid, ux, uy, uz);
        if (IsBadAirportRoofPos(ux, uy, uz))
        {
            SetPlayerInterior(playerid, 0);
            SetPlayerVirtualWorld(playerid, 0);
            SetPlayerPos(playerid, DEFAULT_SPAWN_X, DEFAULT_SPAWN_Y, DEFAULT_SPAWN_Z);
            SetPlayerFacingAngle(playerid, DEFAULT_SPAWN_A);
        }
        ClearAnimations(playerid);
        TogglePlayerControllable(playerid, !PlayerData[playerid][pHandcuffed]);
        SetCameraBehindPlayer(playerid);
        SendClientMessage(playerid, 0x22C55EFF, "[AKUN] Kontrol pemain di-refresh.");
        return 1;
    }
    if (!strcmp(cmd, "/save", true))
    {
        if (PlayerData[playerid][pDbId] <= 0)
        {
            SendClientMessage(playerid, 0xFBBF24FF, "[MODE TAMU] Atur mysql.ini & import database/xyron_rp.sql agar progres bisa disimpan.");
            return 1;
        }
        SaveAccount(playerid);
        SendClientMessage(playerid, 0x22C55EFF, "[AKUN] Progres akun berhasil disimpan.");
        return 1;
    }

    // ---- Menu Radial / Inventory / Phone ----
    if (!strcmp(cmd, "/c", true) || !strcmp(cmd, "/hp", true) || !strcmp(cmd, "/phone", true))
    {
        SyncPlayerPhoneCef(playerid);
        SyncPlayerBankCef(playerid);
        SyncTwitFeedCef(playerid);
        SyncTaxiStateCef(playerid);
        SyncNearbyPlayersCef(playerid);
        SendOpenUi(playerid, "phone");
        return 1;
    }
    if (!strcmp(cmd, "/m", true) || !strcmp(cmd, "/inv", true) || !strcmp(cmd, "/inventory", true))
    {
        SyncPlayerInventoryCef(playerid);
        SyncNearbyPlayersCef(playerid);
        SendOpenUi(playerid, "inventory");
        return 1;
    }
    if (!strcmp(cmd, "/fashion", true))
    {
        ShowPlayerDialog(playerid, DLG_FASHION_MENU, DIALOG_STYLE_LIST, "Fashion & Aksesoris",
                         "Topi Keren\nKacamata Hitam\nTas Ransel\nLepas Aksesoris", "Pakai", "Tutup");
        return 1;
    }
    if (!strcmp(cmd, "/doc", true) || !strcmp(cmd, "/id", true))
    {
        ShowDocumentCard(playerid, playerid, 0);
        return 1;
    }
    if (!strcmp(cmd, "/invoice", true))
    {
        new body[256], line[64];
        body[0] = EOS;
        for (new i = 0; i < PlayerData[playerid][pInvoiceCount]; i++)
        {
            format(line, sizeof(line), "%s — Rp %d %s\n",
                   pInvoiceReason[playerid][i], PlayerData[playerid][pInvoiceAmount][i],
                   (PlayerData[playerid][pInvoiceAmount][i] > 0) ? "{EF4444}(Belum Lunas)" : "{22C55E}(Lunas)");
            strcat(body, line);
        }
        ShowPlayerDialog(playerid, DLG_INVOICE_MENU, DIALOG_STYLE_LIST, "Daftar Invoice", body, "Bayar", "Tutup");
        return 1;
    }
    if (!strcmp(cmd, "/lihatkta", true))  { ShowDocumentCard(playerid, playerid, 1); return 1; }
    if (!strcmp(cmd, "/lihatbpjs", true)) { ShowDocumentCard(playerid, playerid, 2); return 1; }
    if (!strcmp(cmd, "/lihatsks", true))  { ShowDocumentCard(playerid, playerid, 3); return 1; }
    if (!strcmp(cmd, "/showkta", true) || !strcmp(cmd, "/showbpjs", true) || !strcmp(cmd, "/showsks", true))
    {
        new target = GetNearestPlayer(playerid, 4.0);
        if (target == INVALID_PLAYER_ID) target = playerid;
        new docType = (!strcmp(cmd, "/showkta", true)) ? 1 : ((!strcmp(cmd, "/showbpjs", true)) ? 2 : 3);
        ShowDocumentCard(playerid, target, docType);
        SendClientMessage(playerid, 0x22C55EFF, "[DOC] Dokumen berhasil diperlihatkan.");
        return 1;
    }

    // ---- Kendaraan ----
    if (!strcmp(cmd, "/engine", true)) { ToggleVehicleParam(playerid, 0); return 1; }
    if (!strcmp(cmd, "/lights", true)) { ToggleVehicleParam(playerid, 1); return 1; }
    if (!strcmp(cmd, "/lock", true))   { ToggleVehicleParam(playerid, 2); return 1; }
    if (!strcmp(cmd, "/hood", true))   { ToggleVehicleParam(playerid, 3); return 1; }
    if (!strcmp(cmd, "/trunk", true) || !strcmp(cmd, "/bagasi", true)) { ToggleVehicleParam(playerid, 4); return 1; }
    if (!strcmp(cmd, "/mv", true))
    {
        ShowPlayerDialog(playerid, DLG_MY_VEHICLE, DIALOG_STYLE_LIST, "Kendaraan Saya",
                         "Panggil Kendaraan Pribadi\nKunci / Buka Kunci\nLampu\nKap Mesin (Hood)\nBagasi (Trunk)\nMesin On/Off",
                         "Pilih", "Tutup");
        return 1;
    }
    if (!strcmp(cmd, "/veh", true))
    {
        if (PlayerData[playerid][pAdminLevel] < STAFF_ADMIN)
            return SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] Perintah /veh hanya untuk Admin!");
        new model = (strlen(params) > 0) ? strval(params) : 560;
        if (model < 400 || model > 611) model = 560;
        new Float:px, Float:py, Float:pz, Float:pa;
        GetPlayerPos(playerid, px, py, pz);
        GetPlayerFacingAngle(playerid, pa);
        CreateVehicle(model, px + 3.0, py, pz, pa, -1, -1, -1);
        SendClientMessage(playerid, 0x22C55EFF, "[VEH] Kendaraan berhasil di-spawn.");
        return 1;
    }

    // ---- Item Actions (dipanggil dari inventario/index.html) ----
    if (!strcmp(cmd, "/comer", true) || !strcmp(cmd, "/makan", true)) { UsePlayerItemByType(playerid, ITEM_SANDWICH); return 1; }
    if (!strcmp(cmd, "/beber", true) || !strcmp(cmd, "/minum", true)) { UsePlayerItemByType(playerid, ITEM_WATER); return 1; }
    if (!strcmp(cmd, "/radio", true))   { UsePlayerItemByType(playerid, ITEM_RADIO); return 1; }
    if (!strcmp(cmd, "/algemar", true) || !strcmp(cmd, "/borgol", true)) { UsePlayerItemByType(playerid, ITEM_HANDCUFFS); return 1; }
    if (!strcmp(cmd, "/repair", true))  { UsePlayerItemByType(playerid, ITEM_REPAIRKIT); return 1; }
    if (!strcmp(cmd, "/lockpick", true)){ UsePlayerItemByType(playerid, ITEM_LOCKPICK); return 1; }
    if (!strcmp(cmd, "/pickupitem", true))
    {
        new Float:px, Float:py, Float:pz;
        GetPlayerPos(playerid, px, py, pz);
        for (new i = 0; i < MAX_GROUND_DROPS; i++)
        {
            if (!GroundDrops[i][gdActive]) continue;
            new Float:gx = GroundDrops[i][gdX];
            new Float:gy = GroundDrops[i][gdY];
            new Float:gz = GroundDrops[i][gdZ];
            if (VectorSize(px - gx, py - gy, pz - gz) <= MAX_DROP_DIST)
            {
                new t = GroundDrops[i][gdItemType];
                new q = GroundDrops[i][gdQty];
                if (t == ITEM_MONEY)
                {
                    GivePlayerCash(playerid, q);
                    DestroyGroundDrop(i);
                    SyncPlayerHud(playerid);
                    SyncInventoryNearPos(gx, gy, gz, 5.0);
                    SendClientMessage(playerid, 0x22C55EFF, "[GROUND] Uang berhasil diambil!");
                }
                else if (AddPlayerItem(playerid, t, q))
                {
                    DestroyGroundDrop(i);
                    SyncInventoryNearPos(gx, gy, gz, 5.0);
                    SendClientMessage(playerid, 0x22C55EFF, "[GROUND] Item berhasil diambil!");
                }
                else
                {
                    SendClientMessage(playerid, 0xEF4444FF, "[INV] Inventory penuh!");
                }
                return 1;
            }
        }
        SendClientMessage(playerid, 0x94A3B8FF, "[GROUND] Tidak ada item di tanah dekatmu.");
        return 1;
    }

    // ---- Phone Apps (dipanggil dari celular/index.html) ----
    if (!strcmp(cmd, "/gps", true))     { SendOpenUi(playerid, "gps"); return 1; }
    if (!strcmp(cmd, "/cleargps", true))
    {
        PlayerData[playerid][pGpsActive] = false;
        DisablePlayerCheckpoint(playerid);
        SyncPlayerGpsCef(playerid, false, 0.0, 0.0, 0.0, "");
        SendClientMessage(playerid, 0x94A3B8FF, "[GPS] Rute GPS dihapus.");
        return 1;
    }
    if (!strcmp(cmd, "/bank", true))    { SyncPlayerBankCef(playerid); SendOpenUi(playerid, "bank"); return 1; }
    if (!strcmp(cmd, "/contacts", true)){ SyncPlayerPhoneCef(playerid); SendOpenUi(playerid, "contacts"); return 1; }
    if (!strcmp(cmd, "/shop", true) || !strcmp(cmd, "/toko", true)) { OpenShopUi(playerid, false); return 1; }
    if (!strcmp(cmd, "/elektronik", true) || !strcmp(cmd, "/tech", true)) { OpenShopUi(playerid, true); return 1; }
    if (!strcmp(cmd, "/wa", true))      { SyncPlayerPhoneCef(playerid); SendOpenUi(playerid, "wa"); return 1; }
    if (!strcmp(cmd, "/taxi", true) || !strcmp(cmd, "/gojek", true))
    {
        SyncTaxiStateCef(playerid);
        SendOpenUi(playerid, "uber");
        return 1;
    }
    if (!strcmp(cmd, "/kerjataxi", true))
    {
        if (PlayerData[playerid][pFaction] != FACTION_GOJEK)
            return SendClientMessage(playerid, 0xEF4444FF, "[GOJEK] Hanya anggota Fraksi Gojek yang bisa ON-DUTY sebagai Driver!");
        pTaxiDuty[playerid] = !pTaxiDuty[playerid];
        PlayerData[playerid][pFactionDuty] = pTaxiDuty[playerid];
        if (pTaxiDuty[playerid]) SendClientMessage(playerid, 0x22C55EFF, "[GOJEK] Kamu sekarang ON-DUTY sebagai Driver!");
        else SendClientMessage(playerid, 0xFACC15FF, "[GOJEK] Kamu sekarang OFF-DUTY.");
        BroadcastTaxiDrivers();
        SyncTaxiStateCef(playerid);
        return 1;
    }
    if (!strcmp(cmd, "/iklan", true))
    {
        if (!strlen(params)) return SendClientMessage(playerid, 0xFACC15FF, "[IKLAN] Gunakan: /iklan [pesan]");
        new name[MAX_PLAYER_NAME], msg[160];
        GetPlayerName(playerid, name, sizeof(name));
        format(msg, sizeof(msg), "[YELLOW PAGES] %s (%s): %s", name, PlayerData[playerid][pPhoneNumber], params);
        SendClientMessageToAll(0xFACC15FF, msg);
        LogPhoneMessage(name, PlayerData[playerid][pPhoneNumber], "ALL", "iklan", params);
        return 1;
    }
    if (!strcmp(cmd, "/twt", true))
    {
        if (!strlen(params)) { SyncTwitFeedCef(playerid); SendOpenUi(playerid, "x"); return 1; }
        new name[MAX_PLAYER_NAME], msg[160];
        GetPlayerName(playerid, name, sizeof(name));
        if (gTwitCount >= MAX_TWT_POSTS)
        {
            for (new i = 0; i < MAX_TWT_POSTS - 1; i++)
            {
                gTwitId[i] = gTwitId[i + 1];
                format(gTwitAuthor[i], MAX_PLAYER_NAME, "%s", gTwitAuthor[i + 1]);
                format(gTwitText[i], 120, "%s", gTwitText[i + 1]);
                gTwitLikes[i] = gTwitLikes[i + 1];
            }
            gTwitCount = MAX_TWT_POSTS - 1;
        }
        gTwitId[gTwitCount] = gTwitNextId++;
        format(gTwitAuthor[gTwitCount], MAX_PLAYER_NAME, "%s", name);
        format(gTwitText[gTwitCount], 120, "%s", params);
        gTwitLikes[gTwitCount] = 0;
        gTwitCount++;
        format(msg, sizeof(msg), "[X] @%s: %s", name, params);
        SendClientMessageToAll(0x38BDF8FF, msg);
        LogPhoneMessage(name, PlayerData[playerid][pPhoneNumber], "ALL", "twt", params);
        BroadcastTwitFeed();
        return 1;
    }
    if (!strcmp(cmd, "/call", true))
    {
        if (!strlen(params)) return SendClientMessage(playerid, 0x22C55EFF, "[CALL] Gunakan: /call [nomor/id]");
        new msg[128];
        format(msg, sizeof(msg), "[CALL] Menghubungi %s...", params);
        SendClientMessage(playerid, 0x22C55EFF, msg);
        return 1;
    }
    if (!strcmp(cmd, "/sms", true))
    {
        if (!strlen(params)) return SendClientMessage(playerid, 0x22C55EFF, "[SMS] Gunakan: /sms [id] [pesan]");
        new sp2 = strfind(params, " ");
        if (sp2 <= 0) return SendClientMessage(playerid, 0xEF4444FF, "[SMS] Gunakan: /sms [id] [pesan]");
        new sId[8], txt[100];
        strmid(sId, params, 0, sp2, sizeof(sId));
        strmid(txt, params, sp2 + 1, strlen(params), sizeof(txt));
        new tid = strval(sId);
        if (!IsPlayerConnected(tid)) return SendClientMessage(playerid, 0xEF4444FF, "[SMS] Pemain tidak online.");
        new name[MAX_PLAYER_NAME], msg[160];
        GetPlayerName(playerid, name, sizeof(name));
        format(msg, sizeof(msg), "[SMS dari %s] %s", name, txt);
        SendClientMessage(tid, 0xFBBF24FF, msg);
        LogPhoneMessage(name, PlayerData[playerid][pPhoneNumber], PlayerData[tid][pPhoneNumber], "sms", txt);
        SendClientMessage(playerid, 0x22C55EFF, "[SMS] Pesan terkirim.");
        return 1;
    }
    if (!strcmp(cmd, "/airdrop", true))
    {
        SyncNearbyPlayersCef(playerid);
        SendOpenUi(playerid, "airdrop");
        return 1;
    }
    if (!strcmp(cmd, "/cam", true))
    {
        SendClientMessage(playerid, 0x38BDF8FF, "[KAMERA] Foto tersimpan di galeri HP RP kamu.");
        return 1;
    }

    // ---- Roleplay / Chat / Pay ----
    if (!strcmp(cmd, "/me", true))
    {
        if (!strlen(params)) return 1;
        new name[MAX_PLAYER_NAME], msg[160];
        GetPlayerName(playerid, name, sizeof(name));
        format(msg, sizeof(msg), "* %s %s", name, params);
        BroadcastProximity(playerid, 20.0, 0xC2A2DAFF, msg);
        return 1;
    }
    if (!strcmp(cmd, "/do", true))
    {
        if (!strlen(params)) return 1;
        new name[MAX_PLAYER_NAME], msg[160];
        GetPlayerName(playerid, name, sizeof(name));
        format(msg, sizeof(msg), "* %s (( %s ))", params, name);
        BroadcastProximity(playerid, 20.0, 0xC2A2DAFF, msg);
        return 1;
    }
    if (!strcmp(cmd, "/b", true))
    {
        if (!strlen(params)) return 1;
        new name[MAX_PLAYER_NAME], msg[160];
        GetPlayerName(playerid, name, sizeof(name));
        format(msg, sizeof(msg), "(( [OOC] %s: %s ))", name, params);
        BroadcastProximity(playerid, 20.0, 0x94A3B8FF, msg);
        return 1;
    }
    if (!strcmp(cmd, "/pay", true))
    {
        new sp2 = strfind(params, " ");
        if (sp2 <= 0) return SendClientMessage(playerid, 0xEF4444FF, "[PAY] Gunakan: /pay [id] [jumlah]");
        new sId[8], sAmt[16];
        strmid(sId, params, 0, sp2, sizeof(sId));
        strmid(sAmt, params, sp2 + 1, strlen(params), sizeof(sAmt));
        new tid = strval(sId), amt = strval(sAmt);
        if (tid == playerid || !IsPlayerConnected(tid) || !PlayerData[tid][pLoggedIn] || amt <= 0 || amt > PlayerData[playerid][pMoney])
            return SendClientMessage(playerid, 0xEF4444FF, "[PAY] Pemain tidak valid atau uang tunai kurang.");
        new Float:px, Float:py, Float:pz, Float:ox, Float:oy, Float:oz;
        GetPlayerPos(playerid, px, py, pz);
        GetPlayerPos(tid, ox, oy, oz);
        if (VectorSize(px - ox, py - oy, pz - oz) > MAX_GIVE_DIST)
            return SendClientMessage(playerid, 0xEF4444FF, "[PAY] Pemain terlalu jauh (maks 4.0 meter)!");
        GivePlayerCash(playerid, -amt);
        GivePlayerCash(tid, amt);
        SyncPlayerHud(playerid);
        SyncPlayerHud(tid);
        SyncPlayerInventoryCef(playerid);
        SyncPlayerInventoryCef(tid);
        SendClientMessage(playerid, 0x22C55EFF, "[PAY] Uang tunai berhasil diberikan.");
        SendClientMessage(tid, 0x22C55EFF, "[PAY] Kamu menerima uang tunai!");
        return 1;
    }
    if (!strcmp(cmd, "/heal", true))
    {
        SetPlayerHealth(playerid, 100.0);
        PlayerData[playerid][pHunger] = 100;
        PlayerData[playerid][pThirst] = 100;
        PlayerData[playerid][pSleep] = 100;
        PlayerData[playerid][pStress] = 0;
        SyncPlayerHud(playerid);
        SendClientMessage(playerid, 0x22C55EFF, "[HEAL] Kesehatan & kebutuhan dipulihkan 100%.");
        return 1;
    }
    if (!strcmp(cmd, "/setskin", true))
    {
        new skin = strval(params);
        if (skin < 0 || skin > 311) return SendClientMessage(playerid, 0xEF4444FF, "[SKIN] ID skin valid: 0 - 311.");
        PlayerData[playerid][pSkin] = skin;
        SetPlayerSkin(playerid, skin);
        return 1;
    }
    if (!strcmp(cmd, "/kuota", true))
    {
        new msg[128];
        format(msg, sizeof(msg), "[KUOTA] Sisa: %d KB (%.1f MB) | WiFi: %s", PlayerData[playerid][pDataKB], float(PlayerData[playerid][pDataKB]) / 1024.0, IsPlayerOnValidWifi(playerid) ? "Aktif" : "Nonaktif");
        SendClientMessage(playerid, 0x38BDF8FF, msg);
        SyncPlayerDataCef(playerid);
        return 1;
    }
    if (!strcmp(cmd, "/atm", true))
    {
        new atmId = FindNearestAtm(playerid, 4.0);
        if (atmId == -1) return SendClientMessage(playerid, 0xEF4444FF, "[ATM] Kamu harus berada di dekat mesin ATM!");
        if (!UseData(playerid, gDataCost[COST_BANK_OPEN], "bank")) return 1;
        SyncPlayerBankCef(playerid);
        SendOpenUi(playerid, "bank");
        return 1;
    }
    if (!strcmp(cmd, "/duty", true))
    {
        if (PlayerData[playerid][pFaction] == FACTION_NONE) return SendClientMessage(playerid, 0xEF4444FF, "[FRAKSI] Kamu belum tergabung di fraksi manapun.");
        PlayerData[playerid][pFactionDuty] = !PlayerData[playerid][pFactionDuty];
        if (PlayerData[playerid][pFaction] == FACTION_GOJEK) pTaxiDuty[playerid] = PlayerData[playerid][pFactionDuty];
        SyncPlayerFactionCef(playerid);
        new msg[112];
        format(msg, sizeof(msg), "[FRAKSI] %s sekarang %s.", gFactionNames[PlayerData[playerid][pFaction]], PlayerData[playerid][pFactionDuty] ? "ON-DUTY" : "OFF-DUTY");
        SendClientMessage(playerid, PlayerData[playerid][pFactionDuty] ? 0x22C55EFF : 0xF59E0BFF, msg);
        return 1;
    }
    if (!strcmp(cmd, "/f", true))
    {
        if (PlayerData[playerid][pFaction] == FACTION_NONE) return SendClientMessage(playerid, 0xEF4444FF, "[FRAKSI] Kamu belum punya fraksi.");
        if (!strlen(params)) return SendClientMessage(playerid, 0xEF4444FF, "[FRAKSI] Gunakan: /f [pesan]");
        new name[MAX_PLAYER_NAME], msg[160];
        GetPlayerName(playerid, name, sizeof(name));
        format(msg, sizeof(msg), "[%s | R%d] %s: %s", gFactionNames[PlayerData[playerid][pFaction]], PlayerData[playerid][pFactionRank], name, params);
        for (new i = 0; i < MAX_PLAYERS; i++)
        {
            if (IsPlayerConnected(i) && PlayerData[i][pFaction] == PlayerData[playerid][pFaction])
                SendClientMessage(i, 0x60A5FAFF, msg);
        }
        return 1;
    }
    if (!strcmp(cmd, "/gov", true))
    {
        if (PlayerData[playerid][pFaction] != FACTION_GOV && PlayerData[playerid][pAdminLevel] <= 0)
            return SendClientMessage(playerid, 0xEF4444FF, "[PEMKOT] Khusus Pemerintah / Admin.");
        if (!strlen(params)) return SendClientMessage(playerid, 0xEF4444FF, "[PEMKOT] Gunakan: /gov [pengumuman]");
        new msg[160];
        format(msg, sizeof(msg), "[PEMERINTAH] %s", params);
        SendClientMessageToAll(0xFACC15FF, msg);
        return 1;
    }
    if (!strcmp(cmd, "/tpw", true))
    {
        if (!RequireStaff(playerid, STAFF_ADMIN)) return 1;
        if (!strlen(params))
        {
            SendClientMessage(playerid, 0x38BDF8FF, "[ADMIN] Klik titik pada Peta Penuh lalu tekan 'Teleport Waypoint', atau /tpw [x] [y] [z].");
            return 1;
        }
        new Float:wx = 0.0, Float:wy = 0.0, Float:wz = 15.0;
        new spA = strfind(params, " ");
        if (spA <= 0) return SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] Gunakan: /tpw [x] [y] [z]");
        new sx[16], sy[16], sz[16], rest[48];
        strmid(sx, params, 0, spA, sizeof(sx));
        strmid(rest, params, spA + 1, strlen(params), sizeof(rest));
        new spB = strfind(rest, " ");
        if (spB > 0) { strmid(sy, rest, 0, spB, sizeof(sy)); strmid(sz, rest, spB + 1, strlen(rest), sizeof(sz)); wz = floatstr(sz); }
        else format(sy, sizeof(sy), "%s", rest);
        wx = floatstr(sx); wy = floatstr(sy);
        SetPlayerInterior(playerid, 0);
        SetPlayerVirtualWorld(playerid, 0);
        SetPlayerPosFindZ(playerid, wx, wy, wz);
        SendClientMessage(playerid, 0x22C55EFF, "[ADMIN] Berhasil teleport ke koordinat waypoint.");
        return 1;
    }
    if (!strcmp(cmd, "/aduty", true))
    {
        if (PlayerData[playerid][pAdminLevel] <= 0) return SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] Kamu bukan admin.");
        PlayerData[playerid][pAdminDuty] = !PlayerData[playerid][pAdminDuty];
        SetPlayerColor(playerid, PlayerData[playerid][pAdminDuty] ? 0xEF4444FF : 0xFFFFFFFF);
        SendClientMessage(playerid, PlayerData[playerid][pAdminDuty] ? 0x22C55EFF : 0x94A3B8FF, PlayerData[playerid][pAdminDuty] ? "[ADMIN] Admin Duty AKTIF." : "[ADMIN] Admin Duty NONAKTIF.");
        return 1;
    }
    if (!strcmp(cmd, "/a", true))
    {
        if (PlayerData[playerid][pAdminLevel] <= 0) return SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] Kamu bukan admin.");
        new name[MAX_PLAYER_NAME], msg[160];
        GetPlayerName(playerid, name, sizeof(name));
        format(msg, sizeof(msg), "[ADMIN Lv%d] %s: %s", PlayerData[playerid][pAdminLevel], name, params);
        for (new i = 0; i < MAX_PLAYERS; i++)
            if (IsPlayerConnected(i) && PlayerData[i][pAdminLevel] > 0) SendClientMessage(i, 0xFB7185FF, msg);
        return 1;
    }
    if (!strcmp(cmd, "/setfaction", true))
    {
        if (PlayerData[playerid][pAdminLevel] <= 0) return SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] Khusus Admin.");
        new tid = 0, fid = 0, rnk = 1;
        new spA = strfind(params, " ");
        if (spA <= 0) return SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] Gunakan: /setfaction [id] [0-6] [rank]");
        new s1[8], s2[8], s3[8];
        strmid(s1, params, 0, spA, sizeof(s1));
        new rest[32];
        strmid(rest, params, spA + 1, strlen(params), sizeof(rest));
        new spB = strfind(rest, " ");
        if (spB > 0) { strmid(s2, rest, 0, spB, sizeof(s2)); strmid(s3, rest, spB + 1, strlen(rest), sizeof(s3)); rnk = strval(s3); }
        else { format(s2, sizeof(s2), "%s", rest); }
        tid = strval(s1); fid = strval(s2);
        if (!IsPlayerConnected(tid) || fid < 0 || fid >= sizeof(gFactionNames)) return SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] ID/Fraksi tidak valid (0=Warga 1=Polisi 2=EMS 3=Gov 4=Pedagang 5=Gojek 6=Mekanik).");
        PlayerData[tid][pFaction] = fid;
        PlayerData[tid][pFactionRank] = rnk;
        SyncPlayerFactionCef(tid);
        SendClientMessage(playerid, 0x22C55EFF, "[ADMIN] Fraksi pemain diperbarui.");
        SendClientMessage(tid, 0x38BDF8FF, "[FRAKSI] Fraksi kamu telah diperbarui oleh Admin.");
        return 1;
    }
    if (!strcmp(cmd, "/setdata", true))
    {
        if (PlayerData[playerid][pAdminLevel] <= 0) return SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] Khusus Admin.");
        new spA = strfind(params, " ");
        if (spA <= 0) return SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] Gunakan: /setdata [id] [kb]");
        new s1[8], s2[16];
        strmid(s1, params, 0, spA, sizeof(s1));
        strmid(s2, params, spA + 1, strlen(params), sizeof(s2));
        new tid = strval(s1), kb = strval(s2);
        if (!IsPlayerConnected(tid) || kb < 0) return SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] ID atau KB tidak valid.");
        PlayerData[tid][pDataKB] = kb;
        if (kb > PlayerData[tid][pDataMaxKB]) PlayerData[tid][pDataMaxKB] = kb;
        PlayerData[tid][pDataDirty] = true;
        PlayerData[tid][pWarnedLowData] = false;
        SyncPlayerDataCef(tid);
        SendClientMessage(playerid, 0x22C55EFF, "[ADMIN] Kuota data pemain diperbarui.");
        return 1;
    }
    if (!strcmp(cmd, "/createatm", true))
    {
        if (PlayerData[playerid][pAdminLevel] <= 0) return SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] Khusus Admin.");
        new slot = -1;
        for (new i = 0; i < MAX_ATMS; i++) if (!gAtms[i][atmActive]) { slot = i; break; }
        if (slot == -1) return SendClientMessage(playerid, 0xEF4444FF, "[ATM] Slot ATM penuh.");
        new Float:ax, Float:ay, Float:az, Float:aa;
        GetPlayerPos(playerid, ax, ay, az);
        GetPlayerFacingAngle(playerid, aa);
        CreateAtmEntity(slot, ax, ay, az, aa);
        if (gDB != MYSQL_INVALID_HANDLE && mysql_errno(gDB) == 0)
        {
            new q[160];
            mysql_format(gDB, q, sizeof(q), "INSERT INTO `dynamic_atms` (`x`,`y`,`z`,`rz`) VALUES (%f,%f,%f,%f)", ax, ay, az, aa);
            mysql_tquery(gDB, q, "OnAtmCreated", "i", slot);
        }
        SendClientMessage(playerid, 0x22C55EFF, "[ATM] Dynamic ATM baru berhasil dibuat!");
        return 1;
    }
    if (!strcmp(cmd, "/listatm", true))
    {
        if (PlayerData[playerid][pAdminLevel] <= 0) return SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] Khusus Admin.");
        new dlg[1024], row[96], cnt = 0;
        format(dlg, sizeof(dlg), "ID\tKoordinat\n");
        for (new i = 0; i < MAX_ATMS; i++)
        {
            if (!gAtms[i][atmActive]) continue;
            format(row, sizeof(row), "#%d\t%.1f, %.1f, %.1f\n",
                gAtms[i][atmDbId] > 0 ? gAtms[i][atmDbId] : (i + 1),
                gAtms[i][atmX], gAtms[i][atmY], gAtms[i][atmZ]);
            if (strlen(dlg) + strlen(row) < sizeof(dlg) - 4) strcat(dlg, row);
            cnt++;
        }
        if (!cnt) return SendClientMessage(playerid, 0x94A3B8FF, "[ATM] Belum ada ATM aktif.");
        ShowPlayerDialog(playerid, 9852, DIALOG_STYLE_TABLIST_HEADERS, "Daftar Dynamic ATM", dlg, "Tutup", "");
        return 1;
    }
    if (!strcmp(cmd, "/editatm", true))
    {
        if (PlayerData[playerid][pAdminLevel] < STAFF_ADMIN) return SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] Khusus Admin.");
        new atmSlot = -1;
        if (strlen(params) > 0)
        {
            new id = strval(params);
            atmSlot = FindAtmSlotByDbId(id);
            if (atmSlot == -1 && id >= 1 && id <= MAX_ATMS && gAtms[id - 1][atmActive]) atmSlot = id - 1;
        }
        else atmSlot = FindNearestAtm(playerid, 8.0);
        if (atmSlot == -1) return SendClientMessage(playerid, 0xEF4444FF, "[ATM] Gunakan: /editatm [id] (lihat /listatm) atau berdiri dekat ATM.");
        StartPosEditor(playerid, EDIT_TYPE_ATM, atmSlot);
        return 1;
    }
    if (!strcmp(cmd, "/deleteatm", true))
    {
        if (PlayerData[playerid][pAdminLevel] <= 0) return SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] Khusus Admin.");
        new atmId = -1;
        if (strlen(params) > 0)
        {
            new id = strval(params);
            atmId = FindAtmSlotByDbId(id);
            if (atmId == -1 && id >= 1 && id <= MAX_ATMS && gAtms[id - 1][atmActive]) atmId = id - 1;
        }
        else atmId = FindNearestAtm(playerid, 5.0);
        if (atmId == -1) return SendClientMessage(playerid, 0xEF4444FF, "[ATM] Tidak ada ATM ditemukan (gunakan /deleteatm [id] atau /listatm).");
        if (gDB != MYSQL_INVALID_HANDLE && mysql_errno(gDB) == 0 && gAtms[atmId][atmDbId] > 0)
        {
            new q[96];
            mysql_format(gDB, q, sizeof(q), "DELETE FROM `dynamic_atms` WHERE `id`=%d", gAtms[atmId][atmDbId]);
            mysql_tquery(gDB, q);
        }
        gAtms[atmId][atmActive] = false;
        gAtms[atmId][atmDbId] = 0;
        if (gAtms[atmId][atmObjId] != INVALID_OBJECT_ID) DestroyObject(gAtms[atmId][atmObjId]);
        if (gAtms[atmId][atmPickupId] != INVALID_OBJECT_ID && gAtms[atmId][atmPickupId] != -1) DestroyObject(gAtms[atmId][atmPickupId]);
        if (gAtms[atmId][atmLabel] != Text3D:INVALID_3DTEXT_ID) Delete3DTextLabel(gAtms[atmId][atmLabel]);
        gAtms[atmId][atmObjId] = INVALID_OBJECT_ID;
        gAtms[atmId][atmPickupId] = -1;
        gAtms[atmId][atmLabel] = Text3D:INVALID_3DTEXT_ID;
        SendClientMessage(playerid, 0xF59E0BFF, "[ATM] Dynamic ATM berhasil dihapus.");
        return 1;
    }
    if (!strcmp(cmd, "/goto", true))
    {
        if (PlayerData[playerid][pAdminLevel] <= 0) return SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] Khusus Admin.");
        new tid = strval(params);
        if (!IsPlayerConnected(tid)) return SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] ID tidak valid.");
        new Float:tx, Float:ty, Float:tz;
        GetPlayerPos(tid, tx, ty, tz);
        SetPlayerPos(playerid, tx + 1.5, ty, tz);
        return 1;
    }
    if (!strcmp(cmd, "/gethere", true))
    {
        if (PlayerData[playerid][pAdminLevel] <= 0) return SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] Khusus Admin.");
        new tid = strval(params);
        if (!IsPlayerConnected(tid)) return SendClientMessage(playerid, 0xEF4444FF, "[ADMIN] ID tidak valid.");
        new Float:tx, Float:ty, Float:tz;
        GetPlayerPos(playerid, tx, ty, tz);
        SetPlayerPos(tid, tx + 1.5, ty, tz);
        return 1;
    }
    return 0;
}

public OnPlayerTakeDamage(playerid, issuerid, Float:amount, WEAPON:weaponid, bodypart)
{
    if (!IsPlayerConnected(playerid) || !PlayerData[playerid][pLoggedIn]) return 1;
    if (IsPlayerInSafeZone(playerid) && issuerid != INVALID_PLAYER_ID)
    {
        return 0;
    }
    if (pDowned[playerid]) return 0;
    RecordPlayerWound(playerid, issuerid, amount, _:weaponid, bodypart);
    return 1;
}

public OnPlayerDeath(playerid, killerid, WEAPON:reason)
{
    if (IsPlayerConnected(playerid) && PlayerData[playerid][pLoggedIn] && !pDowned[playerid])
    {
        PutPlayerInDownedState(playerid);
    }
    return 1;
}

public OnPlayerWeaponShot(playerid, WEAPON:weaponid, BULLET_HIT_TYPE:hittype, hitid, Float:fX, Float:fY, Float:fZ)
{
    if (IsPlayerInSafeZone(playerid) && PlayerData[playerid][pAdminLevel] < STAFF_MOD)
    {
        SendClientMessage(playerid, 0x22C55EFF, "[SAFE ZONE] Tidak boleh menembak atau melakukan kekerasan di area ini!");
        return 0;
    }
    return 1;
}

public OnPlayerClickMap(playerid, Float:fX, Float:fY, Float:fZ)
{
    if (PlayerData[playerid][pAdminLevel] >= STAFF_ADMIN)
    {
        SetPlayerInterior(playerid, 0);
        SetPlayerVirtualWorld(playerid, 0);
        if (GetPlayerState(playerid) == PLAYER_STATE_DRIVER)
        {
            SetVehiclePos(GetPlayerVehicleID(playerid), fX, fY, fZ + 1.5);
        }
        else
        {
            SetPlayerPosFindZ(playerid, fX, fY, fZ);
        }
        SendClientMessage(playerid, 0x38BDF8FF, "[ADMIN] Teleport ke waypoint peta berhasil!");
    }
    return 1;
}

public OnVehicleDeath(vehicleid, killerid)
{
    #pragma unused killerid
    HandleVehicleDestroyed(vehicleid);
    return 1;
}

// =====================================================================
// Live Arrow-Key Dynamic Position Editor (Atas/Bawah/Kiri/Kanan/Z/Y/N)
// =====================================================================
public StartPosEditor(playerid, editType, slot)
{
    if (pEditTimer[playerid] != 0)
    {
        KillTimer(pEditTimer[playerid]);
        pEditTimer[playerid] = 0;
    }
    pEditType[playerid] = editType;
    pEditSlot[playerid] = slot;
    if (editType == EDIT_TYPE_ATM)
    {
        pEditOrigX[playerid] = gAtms[slot][atmX];
        pEditOrigY[playerid] = gAtms[slot][atmY];
        pEditOrigZ[playerid] = gAtms[slot][atmZ];
    }
    else if (editType == EDIT_TYPE_GARKOT)
    {
        pEditOrigX[playerid] = gGarkots[slot][gkX];
        pEditOrigY[playerid] = gGarkots[slot][gkY];
        pEditOrigZ[playerid] = gGarkots[slot][gkZ];
    }
    pEditCurX[playerid] = pEditOrigX[playerid];
    pEditCurY[playerid] = pEditOrigY[playerid];
    pEditCurZ[playerid] = pEditOrigZ[playerid];
    TogglePlayerControllable(playerid, false);
    pEditTimer[playerid] = SetTimerEx("OnPosEditorTick", 120, true, "i", playerid);
    SendClientMessage(playerid, 0x38BDF8FF, "[EDITOR] Gunakan Panah Atas/Bawah/Kiri/Kanan untuk geser X/Y | Spasi/Jump = Z+ | Crouch/C = Z- | Y = SIMPAN | N = BATAL.");
    return 1;
}

public OnPosEditorTick(playerid)
{
    if (!IsPlayerConnected(playerid) || pEditType[playerid] == EDIT_TYPE_NONE)
    {
        if (pEditTimer[playerid] != 0) { KillTimer(pEditTimer[playerid]); pEditTimer[playerid] = 0; }
        return 1;
    }
    new KEY:keys, ud, lr;
    GetPlayerKeys(playerid, keys, ud, lr);
    new slot = pEditSlot[playerid];
    new bool:moved = false;
    new Float:step = 0.25;
    if (ud < 0) { pEditCurY[playerid] += step; moved = true; }
    else if (ud > 0) { pEditCurY[playerid] -= step; moved = true; }
    if (lr < 0) { pEditCurX[playerid] -= step; moved = true; }
    else if (lr > 0) { pEditCurX[playerid] += step; moved = true; }
    if (keys & KEY_JUMP) { pEditCurZ[playerid] += step; moved = true; }
    else if (keys & KEY_CROUCH) { pEditCurZ[playerid] -= step; moved = true; }

    if (moved)
    {
        if (pEditType[playerid] == EDIT_TYPE_ATM)
        {
            gAtms[slot][atmX] = pEditCurX[playerid];
            gAtms[slot][atmY] = pEditCurY[playerid];
            gAtms[slot][atmZ] = pEditCurZ[playerid];
            UpdateAtmVisual(slot);
        }
        else if (pEditType[playerid] == EDIT_TYPE_GARKOT)
        {
            gGarkots[slot][gkX] = pEditCurX[playerid];
            gGarkots[slot][gkY] = pEditCurY[playerid];
            gGarkots[slot][gkZ] = pEditCurZ[playerid];
            if (gGarkots[slot][gkPickupId] != INVALID_OBJECT_ID && gGarkots[slot][gkPickupId] != -1) DestroyObject(gGarkots[slot][gkPickupId]);
            gGarkots[slot][gkPickupId] = CreateColorCircle(pEditCurX[playerid], pEditCurY[playerid], pEditCurZ[playerid], MARKER_COLOR_GREEN);
            UpdateGarkotLabel(slot);
        }
    }

    new gt[128], dispId = 0, editLbl[12];
    if (pEditType[playerid] == EDIT_TYPE_ATM) { dispId = gAtms[slot][atmDbId] > 0 ? gAtms[slot][atmDbId] : (slot + 1); format(editLbl, sizeof(editLbl), "ATM"); }
    else { dispId = gGarkots[slot][gkDbId] > 0 ? gGarkots[slot][gkDbId] : (slot + 1); format(editLbl, sizeof(editLbl), "GARKOT"); }
    format(gt, sizeof(gt), "~b~EDIT %s #%d~n~~w~X: %.2f  Y: %.2f  Z: %.2f~n~~g~Y=SIMPAN  ~r~N=BATAL",
        editLbl, dispId, pEditCurX[playerid], pEditCurY[playerid], pEditCurZ[playerid]);
    GameTextForPlayer(playerid, gt, 350, 3);

    if (keys & KEY_YES)
    {
        if (pEditType[playerid] == EDIT_TYPE_ATM && gDB != MYSQL_INVALID_HANDLE && mysql_errno(gDB) == 0 && gAtms[slot][atmDbId] > 0)
        {
            new q[160];
            mysql_format(gDB, q, sizeof(q), "UPDATE `dynamic_atms` SET `x`=%f,`y`=%f,`z`=%f WHERE `id`=%d",
                pEditCurX[playerid], pEditCurY[playerid], pEditCurZ[playerid], gAtms[slot][atmDbId]);
            mysql_tquery(gDB, q);
        }
        else if (pEditType[playerid] == EDIT_TYPE_GARKOT && gDB != MYSQL_INVALID_HANDLE && mysql_errno(gDB) == 0 && gGarkots[slot][gkDbId] > 0)
        {
            new q[160];
            mysql_format(gDB, q, sizeof(q), "UPDATE `dynamic_garkot` SET `x`=%f,`y`=%f,`z`=%f WHERE `id`=%d",
                pEditCurX[playerid], pEditCurY[playerid], pEditCurZ[playerid], gGarkots[slot][gkDbId]);
            mysql_tquery(gDB, q);
        }
        KillTimer(pEditTimer[playerid]);
        pEditTimer[playerid] = 0;
        pEditType[playerid] = EDIT_TYPE_NONE;
        pEditSlot[playerid] = -1;
        TogglePlayerControllable(playerid, true);
        SendClientMessage(playerid, 0x22C55EFF, "[EDITOR] Posisi baru berhasil DISIMPAN ke database!");
    }
    else if (keys & KEY_NO)
    {
        if (pEditType[playerid] == EDIT_TYPE_ATM)
        {
            gAtms[slot][atmX] = pEditOrigX[playerid];
            gAtms[slot][atmY] = pEditOrigY[playerid];
            gAtms[slot][atmZ] = pEditOrigZ[playerid];
            UpdateAtmVisual(slot);
        }
        else if (pEditType[playerid] == EDIT_TYPE_GARKOT)
        {
            gGarkots[slot][gkX] = pEditOrigX[playerid];
            gGarkots[slot][gkY] = pEditOrigY[playerid];
            gGarkots[slot][gkZ] = pEditOrigZ[playerid];
            if (gGarkots[slot][gkPickupId] != INVALID_OBJECT_ID && gGarkots[slot][gkPickupId] != -1) DestroyObject(gGarkots[slot][gkPickupId]);
            gGarkots[slot][gkPickupId] = CreateColorCircle(pEditOrigX[playerid], pEditOrigY[playerid], pEditOrigZ[playerid], MARKER_COLOR_GREEN);
            UpdateGarkotLabel(slot);
        }
        KillTimer(pEditTimer[playerid]);
        pEditTimer[playerid] = 0;
        pEditType[playerid] = EDIT_TYPE_NONE;
        pEditSlot[playerid] = -1;
        TogglePlayerControllable(playerid, true);
        SendClientMessage(playerid, 0xF59E0BFF, "[EDITOR] Edit dibatalkan, posisi dikembalikan.");
    }
    return 1;
}
