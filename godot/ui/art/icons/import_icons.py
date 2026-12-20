#!/usr/bin/env python3
"""Copies ONLY the Synty UI icons the game uses into godot/ui/art/icons/<id>.png (128 px), from synty/ (private, licensed).
Re-run from the repo root after editing MAP:  python3 godot/ui/art/icons/import_icons.py
Item icons (Apocalypse HUD) are full-colour renders; glyph icons (Military Combat HUD, 'Clean') are white and meant to be tinted.
These PNGs are licensed art: they ship only in the full build, never in the public patch (the Patch preset excludes *.png)."""
import os
from PIL import Image
R = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(os.path.join(R, "../../../.."))
A = ROOT + "/synty/interface-apocalypse-hud/Source_Sprites/Sprites"; M = ROOT + "/synty/interface-military-combat-hud/SourceFiles/Sprites"
def a(folder, name): return f"{A}/{folder}/ICON_SM_{name}.png"
def m(folder, name): return f"{M}/{folder}/ICON_MilitaryCombat_{folder.split('_')[1]}_{name}_Clean.png"
MAP = {
 # items (coloured)
 "rifle": a("Icons_Weapons", "Wep_AssaultRifle_01"), "pistol": a("Icons_Weapons", "Wep_Pistol_01"), "shotgun": a("Icons_Weapons", "Wep_Shotgun_01_Apoc"),
 "bolt_rifle": a("Icons_Weapons", "Wep_HuntingRifle_01"), "revolver": a("Icons_Weapons", "Wep_Pistol_Revolver_01"), "sniper": a("Icons_Weapons", "Wep_SniperRifle_01"),
 "bat": a("Icons_Weapons", "Wep_Bat_Wood_01"), "axe": a("Icons_Weapons", "Wep_FireAxe_01"), "hammer": a("Icons_Weapons", "Wep_Hammer_01"), "crowbar": a("Icons_Weapons", "Wep_Pickaxe_01"),
 "ammo_762": a("Icons_Ammo", "Prop_Ammo_Box_01"), "ammo_pistol": a("Icons_Ammo", "Wep_Pistol_Ammo_Box_01"), "ammo_shotgun": a("Icons_Ammo", "Wep_Shotgun_Ammo_Box_01"),
 "water": a("Icons_Resources", "Item_Drink_Bottle_02"), "beans": a("Icons_Resources", "Item_Can_04"), "meat": a("Icons_Resources", "Item_Meat_Cooked_01"),
 "painkillers": a("Icons_Resources", "Item_Pills_01"), "medkit": a("Icons_Resources", "Item_HealthKit_01"), "bandage": a("Icons_Resources", "Item_HealthKit_01"),
 "scrap": a("Icons_Resources", "Prop_Scav_Scrap_13"), "metal": a("Icons_Resources", "Prop_MetalSheet_01"), "wood": a("Icons_Resources", "Prop_Wood_Stack_01"),
 "battery": a("Icons_Resources", "Item_Battery_01"), "fuel": a("Icons_Resources", "Prop_GasCan_01"), "boots": a("Icons_Resources", "Prop_Shoes_01"),
 "helmet": a("Icons_Armor", "Char_Attach_Helmet_01"), "gasmask": a("Icons_Armor", "Chr_Attach_GasMask_01"), "vest": a("Icons_Armor", "PickUp_Armor_01"),
 "backpack": a("Icons_Resources", "Chr_Attach_Backpack_01"),
 # glyphs (white, tint in code)
 "radio": m("Icons_Inventory", "Comms_01"), "unknown": m("Icons_Inventory", "Items_01"), "repair": m("Icons_Inventory", "Repair_01"), "smg": m("Icons_Inventory", "SMG_01"),
 "cls_pistol": m("Icons_Inventory", "Handguns_01"), "cls_rifle": m("Icons_Inventory", "Rifles_01"), "cls_shotgun": m("Icons_Inventory", "Shotguns_01"),
 "cls_sniper": m("Icons_Inventory", "SniperRifles_01"), "cls_melee": m("Icons_Inventory", "Melee_01"), "cls_smg": m("Icons_Inventory", "SMG_01"),
 "ammo": m("Icons_Inventory", "Ammo_Bullets_01"), "armor": m("Icons_Inventory", "Armor_01"),
 "stance_aggressive": m("Icons_Status", "Attack_01"), "stance_defensive": m("Icons_Status", "Defense_01"), "stance_hold_fire": m("Icons_Status", "Targeted_01"), "stance_stealth": m("Icons_Inventory", "Abilities_01"),
 "cmd_attack_move": m("Icons_Map", "Danger_01"), "cmd_patrol": m("Icons_Map", "Flag_01"), "cmd_hold": m("Icons_Inventory", "Shields_01"), "cmd_ambush": m("Icons_Status", "Targeted_01"),
 "status_bleeding": m("Icons_Status", "Bleeding_01"), "status_hunger": m("Icons_Status", "Hunger_01"), "status_thirst": m("Icons_Status", "Thirst_01"), "status_cold": m("Icons_Status", "Cold_01"),
 "status_infected": m("Icons_Status", "Poisoned_01"), "status_encumbered": m("Icons_Status", "Encumbered_01"), "status_health": m("Icons_Status", "Health_01"), "status_wet": m("Icons_Status", "Wet_01"),
 "status_burning": m("Icons_Status", "Burning_01"), "status_dead": m("Icons_Status", "Dead_01"), "status_time": m("Icons_Status", "Time_01"),
 "map_danger": m("Icons_Map", "Danger_01"), "map_flag": m("Icons_Map", "Flag_01"), "map_home": m("Icons_Map", "Home_01"), "map_heal": m("Icons_Map", "Healing_01"),
}
for k, src in MAP.items():
    if not os.path.exists(src): print("MISSING", k, src); continue
    im = Image.open(src).convert("RGBA"); im.thumbnail((128, 128), Image.LANCZOS); im.save(f"{R}/{k}.png", optimize=True)
print(len(MAP), "icons")

# HUD frames (white shapes, tinted in code): torn-edge grunge tile for panels, cut-corner shapes for HUD boxes
FR = os.path.join(R, "../frames"); os.makedirs(FR, exist_ok=True)
FRAMES = {"grunge_panel": A + "/HUD/SPR_Background_Square_Tile_Grunge_Med_01.png", "dogear": M + "/HUD/SPR_HUD_MilitaryCombat_Background_DogEar_01.png",
          "octagon": M + "/HUD/SPR_HUD_MilitaryCombat_Background_Octagon_01.png", "angled": M + "/HUD/SPR_HUD_MilitaryCombat_Background_Angled_01.png"}
for k, src in FRAMES.items():
    if not os.path.exists(src): print("MISSING", k, src); continue
    im = Image.open(src).convert("RGBA"); im.thumbnail((256, 256), Image.LANCZOS); im.save(f"{FR}/{k}.png", optimize=True)
print(len(FRAMES), "frames")

# Control shapes + reticles + compass (white masks, tinted in code). Button shape is the octagon scaled to 64 px so its nine-slice margin (14 px) fits a 38 px button.
MH = M + "/HUD/SPR_HUD_MilitaryCombat_"
CTRL = {"btn": (FRAMES["octagon"], 64), "arrow_down": (A + "/HUD/SPR_HUD_Arrow_Simple.png", 32),
        "reticle_cross": (MH + "Reticle_Crosshair_Small_01.png", 128), "reticle_dot": (MH + "Reticle_Dot_Small_01.png", 128),
        "reticle_ring": (MH + "Reticle_Ring_Small_01.png", 128), "reticle_bracket": (MH + "Reticle_Bracket_Small_01.png", 128),
        "compass_bar": (A + "/HUD/SPR_HUD_Compass_Bar.png", 512)}
for k, (src, px) in CTRL.items():
    if not os.path.exists(src): print("MISSING", k, src); continue
    im = Image.open(src).convert("RGBA"); im.thumbnail((px, px), Image.LANCZOS); im.save(f"{FR}/{k}.png", optimize=True)
print(len(CTRL), "control sprites")
# Fonts (OFL, shipped inside the Military HUD pack): Medium for text, Bold for buttons/titles
import shutil
FD = os.path.join(R, "../../fonts"); os.makedirs(FD, exist_ok=True)
for f in ("Oxanium-Medium.ttf", "Oxanium-Bold.ttf", "OFL.txt"):
    shutil.copy(ROOT + "/synty/interface-military-combat-hud/SourceFiles/Fonts/Oxanium/" + f, FD + "/" + (f if f != "OFL.txt" else "Oxanium-OFL.txt"))
print("fonts copied")

# Modern Menus pack (synty/interface-modern-menus): bevelled, tintable button slab used for every Button and Tab
MM = ROOT + "/synty/interface-modern-menus/Sprites/ModernMenus/SPR_ModernMenus_"
for k, (src, w, h) in {"mm_btn": (MM + "Button_07.png", 128, 64)}.items():
    if not os.path.exists(src): print("MISSING", k, src); continue
    Image.open(src).convert("RGBA").resize((w, h), Image.LANCZOS).save(f"{FR}/{k}.png", optimize=True)
print("modern menus sprites")

# Mouse cursor (Modern Menus pointer, 32 px)
cur = ROOT + "/synty/interface-modern-menus/Sprites/Cursors/SPR_ModernMenus_Cursor_Pointer_01.png"
if os.path.exists(cur): Image.open(cur).convert("RGBA").resize((32, 32), Image.LANCZOS).save(f"{FR}/cursor_pointer.png", optimize=True)
print("cursor")

# Key prompts (Modern Menus, Core/Icons_Input_MouseKeyboard): white glyphs shown next to rebindable keys in Settings > Controls
KP = ROOT + "/synty/interface-modern-menus/Core/Icons_Input_MouseKeyboard/ICON_Input_PC_"
for k, n in {"key_mouse_left": "Mouse_Left", "key_mouse_right": "Mouse_Right", "key_mouse_middle": "Mouse_Middle", "key_tab": "Tab", "key_space": "Space", "key_enter": "Enter"}.items():
    src = KP + n + "_Clean.png"
    if os.path.exists(src):
        im = Image.open(src).convert("RGBA"); im.thumbnail((64, 64), Image.LANCZOS); im.save(f"{R}/{k}.png", optimize=True)
    else: print("MISSING", k, src)
print("key prompts")
