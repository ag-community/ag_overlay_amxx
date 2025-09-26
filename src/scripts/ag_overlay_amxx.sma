#include <amxmodx>
#include <fakemeta>
#include <json>
#include <sockets>

#pragma semicolon 1
#pragma dynamic 32768

new g_cvarHostname;
new g_cvarPort;

new g_hSocket;

new g_iFrame;
new g_iTimelimit;
new g_iEffectiveTime;
new g_szServerHostname[64];

public plugin_init() {
    register_plugin("AG Stream Overlay", "1.1.0", "7mochi");

    g_cvarHostname = create_cvar("ag_overlay_hostname", "104.234.7.207");
    g_cvarPort = create_cvar("ag_overlay_port", "8000");

    register_message(get_user_msgid("Timer"), "fw_msg_timer");
    register_forward(FM_StartFrame, "fw_start_frame");

    get_user_name(0, g_szServerHostname, charsmax(g_szServerHostname));
}

public plugin_cfg() {
    new iError = 0;
    new szHostname[64], szPort[6];
    get_pcvar_string(g_cvarHostname, szHostname, charsmax(szHostname));
    get_pcvar_string(g_cvarPort, szPort, charsmax(szPort));
    g_hSocket = socket_open(szHostname, str_to_num(szPort), SOCKET_UDP, iError, SOCK_NON_BLOCKING | SOCK_LIBC_ERRORS);
}

public plugin_end() {
    socket_close(g_hSocket);
}

public fw_msg_timer(id, iDest, iEnt) {
    g_iTimelimit = get_msg_arg_int(1);
    g_iEffectiveTime = get_msg_arg_int(2);
}

public fw_start_frame() {
    g_iFrame++;

    if (g_iFrame > 30) g_iFrame = 0;
    else return;

    new JSON:jAllData = json_init_object();
    new JSON:jDataPlayers = json_init_array();

    new aiPlayers[MAX_PLAYERS], iNumPlayers;
    get_players(aiPlayers, iNumPlayers, "ch");

    new iPlayer, iHealth, iHev, szTeam[32], szName[128], szWeapon[32], iWeaponId, iClip, iAmmo, iFrags, iDeaths;
    for (new i; i < iNumPlayers; i++) {
        iPlayer = aiPlayers[i];

        iHealth = max(0, get_user_health(iPlayer));
        iHev = max(0, get_user_armor(iPlayer));
        get_user_team(iPlayer, szTeam, charsmax(szTeam));
        get_colorless_name(iPlayer, szName, charsmax(szName));
        iWeaponId = get_user_weapon(iPlayer, iClip, iAmmo);
        
        if (iWeaponId == 0) {
            szWeapon = "weapon_none";
        } else {
            get_weaponname(iWeaponId, szWeapon, charsmax(szWeapon));
        }
        
        iFrags = get_user_frags(aiPlayers[i]);
        iDeaths = get_user_deaths(aiPlayers[i]);

        new JSON:jDataPlayer;
        jDataPlayer = json_init_object();
        json_object_set_string(jDataPlayer, "team", szTeam);
        json_object_set_string(jDataPlayer, "name", szName);
        json_object_set_number(jDataPlayer, "health", iHealth);
        json_object_set_number(jDataPlayer, "hev", iHev);
        json_object_set_string(jDataPlayer, "weapon", szWeapon);
        json_object_set_number(jDataPlayer, "clip", iClip);
        json_object_set_number(jDataPlayer, "ammo", iAmmo);
        json_object_set_number(jDataPlayer, "frags", iFrags);
        json_object_set_number(jDataPlayer, "deaths", iDeaths);
        json_array_append_value(jDataPlayers, jDataPlayer);

        json_free(jDataPlayer);
    }

    json_object_set_string(jAllData, "hostname", g_szServerHostname);
    json_object_set_value(jAllData, "players", jDataPlayers);
    json_object_set_number(jAllData, "timelimit", g_iTimelimit);
    json_object_set_number(jAllData, "effectiveTime", g_iEffectiveTime);

    send_to_socket(jAllData);

    json_free(jAllData);
}

stock send_to_socket(JSON:jJson) {
    static szBuffer[5120];
    json_serial_to_string(jJson, szBuffer, charsmax(szBuffer));

    socket_send(g_hSocket, szBuffer, strlen(szBuffer));
}

stock get_colorless_name(id, szName[], iLen) {
    get_user_name(id, szName, iLen);

    new i, j;
    new const szHat[3] = "^^";
    while (szName[i]) {
        if (szName[i] == szHat[0] && szName[i + 1] >= '0' && szName[i + 1] <= '9') {
            i++;
        } else {
            if (j != i) {
                szName[j] = szName[i];
            }    
            j++;
        }
        i++;
    }
    szName[j] = 0;
}