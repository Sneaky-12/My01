#!/usr/bin/env python3
"""
DuelPoint :: tools/publish.py
Menerbitkan world DuelPoint ke Roblox lewat Open Cloud, TANPA Roblox Studio.

Yang dikirim: satu file place (.rbxlx) berisi:
  - Script  "DuelPointServer" di ServerScriptService  (bundle single-file)
  - LocalScript "DuelPointClient" di StarterPlayerScripts (bundle single-file)
  - SpawnLocation default + setelan Lighting dasar

Cara pakai (lokal):
    export ROBLOX_API_KEY="kunci-rahasia-kamu"
    export ROBLOX_UNIVERSE_ID="123456789"
    export ROBLOX_PLACE_ID="987654321"
    python3 tools/publish.py

Lewat GitHub Actions lihat .github/workflows/publish.yml — kamu hanya perlu
menekan "Run workflow" dari HP.

Membuat API key (dari HP, di browser):
  1. creator.roblox.com -> Open Cloud -> API Keys -> Create
  2. Scope: universe-places  (Read & Write), batasi ke experience kamu
  3. Simpan sebagai GitHub Secret: ROBLOX_API_KEY, ROBLOX_UNIVERSE_ID,
     ROBLOX_PLACE_ID
"""

from __future__ import annotations

import base64
import os
import sys
import urllib.error
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DIST = ROOT / "dist"
OUTPUT = DIST / "DuelPoint_Place.rbxlx"

API_URL = "https://apis.roblox.com/universes/v1/{universe}/places/{place}/versions?versionType={version_type}"


# ============================================================
# RBXLX BUILDER
# ============================================================

def esc(text: str) -> str:
    """Escape teks untuk disematkan di XML Rojo/Roblox."""
    return (
        text.replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
        .replace('"', "&quot;")
    )



# ============================================================
# PLACE BUILDER (implementasi langsung, tanpa class berbelit)
# ============================================================


def build_place(server_src: str, client_src: str, place_name: str = "DuelPoint") -> str:
    """Bangun XML .rbxlx lengkap dengan dua script tertanam."""

    def item(
        class_name: str,
        name: str,
        referent: int,
        properties: list[str],
        inner: str = "",
        parent: int | None = None,
    ) -> str:
        props = [f'      <string name="Name">{esc(name)}</string>']
        props.extend(properties)
        if parent is not None:
            props.append(f"      <Ref name=\"Parent\">{parent if parent != 0 else 'null'}</Ref>")
        return (
            f'  <Item class="{class_name}" referent="RBX{referent:08d}">\n'
            f"    <Properties>\n" + "".join(p + "\n" for p in props) + "    </Properties>\n"
            + inner +
            "  </Item>\n"
        )

    def script_item(class_name: str, name: str, referent: int, source: str, parent: int) -> str:
        encoded = base64.b64encode(source.encode("utf-8")).decode("ascii")
        # Script disimpan sebagai anak langsung dari service-nya, jadi tidak
        # perlu atribut Parent (justru bisa membuat instance ganda).
        _ = parent
        props = [
            f'      <string name="Name">{esc(name)}</string>',
            '      <bool name="Enabled">true</bool>',
            f'      <ProtectedString name="Source">{esc(source)}</ProtectedString>',
        ]
        # Rojo/Roblox menerima Source sebagai ProtectedString; base64 dipakai
        # hanya bila kamu memilih mode binary (tidak aktif di sini).
        _ = encoded
        return (
            f'  <Item class="{class_name}" referent="RBX{referent:08d}">\n'
            f"    <Properties>\n" + "".join(p + "\n" for p in props) + "    </Properties>\n"
            "  </Item>\n"
        )

    # referents tetap
    R_WORKSPACE = 1
    R_SSS = 2
    R_PLAYERS = 3
    R_LIGHTING = 4
    R_REPLICATED = 5
    R_STARTERPLAYER = 6
    R_STARTERSCRIPTS = 7
    R_SPAWN = 8
    R_SERVER_SCRIPT = 9
    R_CLIENT_SCRIPT = 10
    R_BASEPLATE = 11
    R_TERRAIN = 12
    R_TEAMS = 13
    R_SOUND = 14
    R_MATERIALS = 15
    R_STARTERGUI = 16
    R_CHAT = 17

    out: list[str] = [
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">\n'
    ]

    # ---- Workspace (berisi SpawnLocation & Baseplate sederhana) ----
    spawn_props = [
        '      <bool name="Anchored">true</bool>',
        '      <bool name="CanCollide">true</bool>',
        '      <bool name="Neutral">true</bool>',
        '      <bool name="AllowTeamChangeOnTouch">false</bool>',
        '      <int name="Duration">0</int>',
        '      <bool name="Enabled">true</bool>',
        '      <Vector3 name="size"><X>12</X><Y>1</Y><Z>12</Z></Vector3>',
        '      <CoordinateFrame name="CFrame">',
        "        <X>0</X><Y>0.5</Y><Z>0</Z>",
        "        <R00>1</R00><R01>0</R01><R02>0</R02>",
        "        <R10>0</R10><R11>1</R11><R12>0</R12>",
        "        <R20>0</R20><R21>0</R21><R22>1</R22>",
        "      </CoordinateFrame>",
        '      <Color3uint8 name="Color3uint8">4288914085</Color3uint8>',
    ]
    spawn_item = item("SpawnLocation", "SpawnLocation", R_SPAWN, spawn_props)
    baseplate = item(
        "Part",
        "Baseplate",
        R_BASEPLATE,
        [
            '      <bool name="Anchored">true</bool>',
            '      <Vector3 name="size"><X>512</X><Y>20</Y><Z>512</Z></Vector3>',
            '      <CoordinateFrame name="CFrame">',
            "        <X>0</X><Y>-10</Y><Z>0</Z>",
            "        <R00>1</R00><R01>0</R01><R02>0</R02>",
            "        <R10>0</R10><R11>1</R11><R12>0</R12>",
            "        <R20>0</R20><R21>0</R21><R22>1</R22>",
            "      </CoordinateFrame>",
            '      <Color3uint8 name="Color3uint8">4288914085</Color3uint8>',
        ],
    )
    terrain = item("Terrain", "Terrain", R_TERRAIN, [])
    workspace = item(
        "Workspace",
        "Workspace",
        R_WORKSPACE,
        [
            '      <bool name="FilteringEnabled">true</bool>',
            '      <float name="Gravity">196.2</float>',
            '      <bool name="StreamingEnabled">false</bool>',
        ],
        inner=spawn_item + baseplate + terrain,
    )

    # ---- ServerScriptService ----
    server_script = script_item(
        "Script", "DuelPointServer", R_SERVER_SCRIPT, server_src, R_SSS
    )
    server_service = item(
        "ServerScriptService", "ServerScriptService", R_SSS, [], inner=server_script
    )

    # ---- StarterPlayer > StarterPlayerScripts ----
    client_script = script_item(
        "LocalScript", "DuelPointClient", R_CLIENT_SCRIPT, client_src, R_STARTERSCRIPTS
    )
    starter_scripts = item(
        "StarterPlayerScripts", "StarterPlayerScripts", R_STARTERSCRIPTS, [], inner=client_script
    )
    starter_player = item(
        "StarterPlayer", "StarterPlayer", R_STARTERPLAYER,
        [
            '      <float name="CameraMaxZoomDistance">128</float>',
            '      <bool name="EnableMouseLockOption">true</bool>',
            '      <string name="CharacterWalkSpeed">16</string>',
        ],
        inner=starter_scripts,
    )

    # ---- Layanan lain ----
    lighting = item(
        "Lighting", "Lighting", R_LIGHTING,
        ['      <float name="Brightness">2</float>', '      <float name="ClockTime">14.5</float>'],
    )
    replicated = item("ReplicatedStorage", "ReplicatedStorage", R_REPLICATED, [])
    players = item("Players", "Players", R_PLAYERS, ['      <int name="RespawnTime">3</int>'])
    teams = item("Teams", "Teams", R_TEAMS, [])
    sound = item("SoundService", "SoundService", R_SOUND, [])
    starter_gui = item("StarterGui", "StarterGui", R_STARTERGUI, [])
    materials = item("MaterialService", "MaterialService", R_MATERIALS, [])

    out.extend(
        [
            workspace,
            server_service,
            starter_player,
            players,
            lighting,
            replicated,
            teams,
            sound,
            starter_gui,
            materials,
        ]
    )
    out.append("</roblox>\n")
    xml = "".join(out)

    # Validasi XML sebelum dikirim
    ET.fromstring(xml.encode("utf-8"))
    return xml


# ============================================================
# PUBLISH
# ============================================================


def publish(api_key: str, universe_id: str, place_id: str, xml_bytes: bytes, version_type: str) -> None:
    url = API_URL.format(universe=universe_id, place=place_id, version_type=version_type)
    request = urllib.request.Request(url, data=xml_bytes, method="POST")
    request.add_header("x-api-key", api_key)
    request.add_header("Content-Type", "application/xml")
    try:
        with urllib.request.urlopen(request, timeout=120) as response:
            body = response.read().decode("utf-8", "replace")
            print(f"[publish] HTTP {response.status}: {body}")
    except urllib.error.HTTPError as error:
        body = error.read().decode("utf-8", "replace")
        print(f"[publish] GAGAL HTTP {error.code}: {body}")
        print("[publish] Periksa: API key aktif? scope 'universe-places' (write)?")
        print("[publish] Universe ID & Place ID benar? Place milik universe itu?")
        sys.exit(1)
    except urllib.error.URLError as error:
        print(f"[publish] Gagal terhubung: {error}")
        sys.exit(1)


def main() -> int:
    api_key = os.environ.get("ROBLOX_API_KEY", "").strip()
    universe_id = os.environ.get("ROBLOX_UNIVERSE_ID", "").strip()
    place_id = os.environ.get("ROBLOX_PLACE_ID", "").strip()
    version_type = os.environ.get("VERSION_TYPE", "Published").strip()

    if not api_key or not universe_id or not place_id:
        print("Variabel lingkungan belum lengkap:")
        print("  ROBLOX_API_KEY, ROBLOX_UNIVERSE_ID, ROBLOX_PLACE_ID")
        print("Lihat docs/PUBLISH-TANPA-STUDIO.md untuk cara membuat API key.")
        return 2

    server_path = DIST / "DuelPoint_Server.server.luau"
    client_path = DIST / "DuelPoint_Client.client.luau"
    if not server_path.exists() or not client_path.exists():
        print("[publish] Bundle belum ada. Jalankan dulu: python3 tools/build.py")
        return 2

    server_src = server_path.read_text(encoding="utf-8")
    client_src = client_path.read_text(encoding="utf-8")

    print(f"[publish] Server bundle : {len(server_src):,} karakter")
    print(f"[publish] Client bundle : {len(client_src):,} karakter")
    print("[publish] Membangun .rbxlx ...")

    xml = build_place(server_src, client_src)
    OUTPUT.write_text(xml, encoding="utf-8")
    print(f"[publish] Place file    : {OUTPUT.relative_to(ROOT)} ({len(xml):,} byte)")

    print(f"[publish] Mengunggah ke universe {universe_id} / place {place_id} ({version_type}) ...")
    publish(api_key, universe_id, place_id, xml.encode("utf-8"), version_type)
    print("[publish] Selesai. Buka game Roblox di HP dan mainkan!")
    return 0


if __name__ == "__main__":
    sys.exit(main())
