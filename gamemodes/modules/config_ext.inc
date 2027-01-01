// =====================================================================
// Xyron Roleplay — Extended Config, Events, Zones, Vehicles & State
// =====================================================================

#define EV_AUTH_OPEN            36
#define EV_AUTH_SUBMIT          37
#define EV_AUTH_RESULT          38
#define EV_PUSH_NOTIFY          39
#define EV_WORLD_SYNC           40
#define EV_GROUP_CHAT           41
#define EV_ROB_SYNC             42
#define EV_ADMIN_TPW            43
#define EV_BANK_RESULT          44
#define EV_AURION_OPEN          45
#define EV_AURION_ACTION        46
#define EV_GARAGE_SYNC          47
#define EV_CRYPTO_SYNC          48
#define EV_CRYPTO_ACTION        49
#define EV_INVOICE_SYNC         50
#define EV_INVOICE_ACTION       51
#define EV_DARKCHAT_SYNC        52
#define EV_DARKCHAT_ACTION      53

#define STAFF_PLAYER            0
#define STAFF_HELPER            1
#define STAFF_MOD               2
#define STAFF_ADMIN             3
#define STAFF_OWNER             4

#define WIB_OFFSET_SECONDS      25200 // UTC+7 (Waktu Indonesia Barat)
#define MIN_POLICE_FOR_ROB      1
#define ROB_DURATION_SEC        45
#define DOWNED_RESPAWN_SEC      90
#define HOSPITAL_BILL_AMOUNT    15000
#define CEF_RATE_MAX_PER_SEC    12
#define SCHEMA_VERSION_TARGET   8

#define MAX_PLAYER_VEHICLES     50
#define MAX_GROUP_MSGS          20
#define MAX_REPORTS             16
#define MAX_ROB_SPOTS           4

new bool:gMaintenanceMode = false;
new gMinApkVersion = 1; // naikkan dengan /setminapk [ver]

new gCurrentWeatherId = 2;
new gNextWeatherId = 10;
new gWeatherTickCount = 0;

new gWeatherCycle[] = { 1, 2, 3, 7, 8, 9, 10, 11, 14 };
new gWeatherNames[][] = {
    "Cerah Berawan",
    "Cerah Terik",
    "Mendung Tipis",
    "Berkabut",
    "Hujan Deras",
    "Berawan Tebal",
    "Cerah Hangat",
    "Panas Terik",
    "Berangin"
};

enum eZoneDef {
    zName[32],
    Float:zX,
    Float:zY,
    Float:zZ,
    Float:zRadius,
    bool:zIsSafe // true = Safe Zone, false = Red Zone
};

new const gZones[][eZoneDef] = {
    { "Rumah Sakit (EMS)",        1919.5,   602.4, 10.8, 55.0, true },
    { "Bank Asia Afrika Pusat",   1461.2, -1012.0, 26.8, 45.0, true },
    { "Bandara LSIA",             1642.6, -2241.2, 13.5, 75.0, true },
    { "Markas Polisi (SAPD)",      956.1,  2468.8, 10.9, 55.0, true },
    { "Balai Kota",               1122.8, -2037.0, 69.9, 55.0, true },
    { "Ganton Red Zone",          2225.0, -1722.0, 13.5, 65.0, false },
    { "Pasar Gelap East Beach",   2770.0, -1628.0, 12.1, 45.0, false },
    { "Gudang Gelap Ocean Docks", 2515.0, -2420.0, 13.6, 50.0, false }
};

enum eDealerCar {
    dcModel,
    dcName[24],
    dcPrice,
    dcFuelCap
};

new const gDealerCars[][eDealerCar] = {
    { 560, "Sultan RS",     35000000, 100 },
    { 411, "Infernus",      95000000, 100 },
    { 541, "Bullet",        85000000, 100 },
    { 522, "NRG-500",       42000000, 100 },
    { 468, "Sanchez Trail", 12000000, 100 },
    { 420, "Premier Taxi",  15000000, 100 },
    { 482, "Burrito Van",   18000000, 100 },
    { 400, "Landstalker",   22000000, 100 }
};

enum eRobSpot {
    rsName[32],
    Float:rsX,
    Float:rsY,
    Float:rsZ,
    rsMinReward,
    rsMaxReward,
    rsCooldownSec,
    bool:rsIsBank
};

new const gRobSpots[MAX_ROB_SPOTS][eRobSpot] = {
    { "Toko 24/7 Idlewood",   1928.6, -1776.3, 13.5,  80000,  180000, 600, false },
    { "Toko 24/7 Vinewood",   1315.4,  -898.6, 39.5,  90000,  200000, 600, false },
    { "Toko 24/7 Unity",      1833.4, -1842.5, 13.6,  80000,  175000, 600, false },
    { "Brankas Bank Pusat",   1462.2, -1011.9, 26.8, 350000,  750000, 900, true }
};

new gRobCooldownEnd[MAX_ROB_SPOTS];

enum eSpbuSpot {
    Float:spX,
    Float:spY,
    Float:spZ,
    spName[28]
};

new const gSpbuSpots[][eSpbuSpot] = {
    { 1941.5, -1772.9, 13.4, "SPBU Idlewood" },
    { 1004.0,  -939.3, 42.2, "SPBU Temple" },
    { 655.6,   -564.8, 16.3, "SPBU Dillimore" },
    { -1675.0,  413.0,  7.2, "SPBU San Fierro" },
    { 2115.2,   920.1, 10.8, "SPBU Las Venturas" }
};

// Extended per-player RP / Security / Auth state
new pUcpName[MAX_PLAYERS][24];
new pIcName[MAX_PLAYERS][32];
new pDob[MAX_PLAYERS][16];
new pBirthplace[MAX_PLAYERS][32];
new pGender[MAX_PLAYERS]; // 0=Pria, 1=Wanita
new pApkVer[MAX_PLAYERS];
new bool:pAuthCefSent[MAX_PLAYERS];

new bool:pDowned[MAX_PLAYERS];
new pDownedSec[MAX_PLAYERS];
new bool:pCuffed[MAX_PLAYERS];
new pJailSec[MAX_PLAYERS];
new bool:pFrozen[MAX_PLAYERS];
new pSpecTarget[MAX_PLAYERS];
new bool:pHasSim[MAX_PLAYERS];
new pSimExpireTs[MAX_PLAYERS];
new bool:pHasIllegalItem[MAX_PLAYERS]; // tracked via inventory / blackmarket

// Anti-cheat & CEF rate limiting
new pCefRateCount[MAX_PLAYERS];
new pCefRateSec[MAX_PLAYERS];
new Float:pLastAcX[MAX_PLAYERS];
new Float:pLastAcY[MAX_PLAYERS];
new Float:pLastAcZ[MAX_PLAYERS];
new pAcWarnCount[MAX_PLAYERS];
new pLastAcTick[MAX_PLAYERS];

// Robbery state
new pRobSpotIdx[MAX_PLAYERS];
new pRobSecLeft[MAX_PLAYERS];

// Fuel & Owned Vehicle state
new gVehFuel[MAX_VEHICLES];
new gVehOwnerDbId[MAX_VEHICLES];
new gVehDbId[MAX_VEHICLES];
new gVehColor1[MAX_VEHICLES];
new gVehColor2[MAX_VEHICLES];
new gVehInsured[MAX_VEHICLES];
new pOwnedVehHandle[MAX_PLAYERS];
new pOwnedVehDbId[MAX_PLAYERS];
new pOwnedVehModel[MAX_PLAYERS];

// Admin Reports queue
new gReportCount = 0;
new gReportFrom[MAX_REPORTS][MAX_PLAYER_NAME];
new gReportTarget[MAX_REPORTS];
new gReportText[MAX_REPORTS][96];

// Group chat history (faction/family)
new gGrpMsgCount = 0;
new gGrpMsgGroup[MAX_GROUP_MSGS];
new gGrpMsgSender[MAX_GROUP_MSGS][MAX_PLAYER_NAME];
new gGrpMsgText[MAX_GROUP_MSGS][128];
new bool:gGrpMsgVoice[MAX_GROUP_MSGS];

// Extended timers
new gWorldTimer = -1;
new gAcTimer = -1;
new gBackupTimer = -1;


// Bank Asia Afrika — Kartu Debit, PIN & Limit Harian
new bool:pHasBankCard[MAX_PLAYERS];
new pBankPin[MAX_PLAYERS][16];
new pBankCardTier[MAX_PLAYERS];
new pBankCardNum[MAX_PLAYERS][24];
new pBankDailyUsed[MAX_PLAYERS];
new pBankDailyDay[MAX_PLAYERS];
new bool:pAtmPinOk[MAX_PLAYERS];
new bool:pBankTellerSession[MAX_PLAYERS];

enum eBankTellerSpot {
    btName[40],
    Float:btX,
    Float:btY,
    Float:btZ
};
stock const gBankTellerSpots[][eBankTellerSpot] = {
    {"Teller Bank Asia Afrika Pusat", 1461.2, -1012.0, 26.8}
};

// Forward declarations for modular callbacks
forward OnBanCheck(playerid);
forward OnSchemaMigrationDone();
forward OnAutoBackupTick();
forward OnDynamicWorldTick();
forward OnServerAntiCheatTick();
forward OnPlayerRpSecondTick();
forward OnOwnedVehLoaded(playerid);
forward OnAuthAccountCheck(playerid);
forward OnAuthUcpCreated(playerid);
forward OnCriminalRecordsLoaded(playerid);

forward InitDatabaseMigrations(MySQL:handle);
forward SaveExtendedAccountFields(playerid);
forward SendAuthCefOpen(playerid, bool:exists, const ucpName[], const errMsg[]);
forward SendBankAutoSms(playerid, const text[]);
forward SyncWorldCef(playerid);

// =====================================================================
// Dynamic Garkot (Garasi Kota) & Sistem Asuransi Kendaraan
// =====================================================================
#define MAX_GARKOT              30
#define MAX_VEH_PER_PLAYER      5
#define VEHICLE_PLATE_LEN       16
#define INSURANCE_CLAIM_FEE     50000
#define INSURANCE_BUY_FEE       150000
#define INSURANCE_RECOVERY_FEE  150000
#define INSURANCE_MAX_CLAIMS    5
#define INSURANCE_COOLDOWN_SEC  30

enum eInsuranceSpot {
    inName[40],
    Float:inX,
    Float:inY,
    Float:inZ
};

stock const gInsuranceSpots[][eInsuranceSpot] = {
    { "Kantor Asuransi Pusat LS",  1449.5, -1011.2, 26.8 }
};

forward OnAuthResendTimer(playerid, attempt);
forward OnGarkotLoaded();
forward OnGarkotInserted(slot);
forward OnPlayerVehiclesLoaded(playerid);
forward OnDealerVehInserted(playerid, vid, slot);
forward InitGarkotSystem();
forward LoadDynamicGarkot();
forward InitInsuranceSpots();
forward OnPosEditorTick(playerid);
forward StartPosEditor(playerid, editType, slot);

#define EDIT_TYPE_NONE          0
#define EDIT_TYPE_ATM           1
#define EDIT_TYPE_GARKOT        2

new pEditType[MAX_PLAYERS];
new pEditSlot[MAX_PLAYERS];
new pEditTimer[MAX_PLAYERS];
new Float:pEditOrigX[MAX_PLAYERS];
new Float:pEditOrigY[MAX_PLAYERS];
new Float:pEditOrigZ[MAX_PLAYERS];
new Float:pEditCurX[MAX_PLAYERS];
new Float:pEditCurY[MAX_PLAYERS];
new Float:pEditCurZ[MAX_PLAYERS];
new pMutedSec[MAX_PLAYERS];
new pWarnCount[MAX_PLAYERS];
forward LoadPlayerVehicles(playerid);
forward DespawnAndSavePlayerVehicles(playerid);
forward bool:HandleVehicleKeyY(playerid);
forward bool:HandleVehicleStoreAtGarkot(playerid);
forward HandleVehicleDestroyed(vehicleid);
forward bool:HandleVehicleDialogs(playerid, dialogid, response, listitem, const inputtext[]);
forward OpenMyVehDialog(playerid);
