# Copies the curated Masc clips out of the Synty Idles and Emotes zips (synty/_source-zips) into animation/src_synty/curated/ under the
# names the game uses (the raw FBX are git-ignored: 50 MB, private). Then run animation/intake.sh.
import os,shutil,glob
import tempfile,zipfile,sys
ROOT=os.path.dirname(os.path.abspath(__file__))
ZIPS=os.path.join(ROOT,'..','..','synty','_source-zips')
S=tempfile.mkdtemp(prefix='gzcurate_')
for name,z in (('sword','ANIMATION_Sword_Combat_SourceFiles_v5.zip'),('idles','ANIMATION_Idles_SourceFiles_v3.zip'),('emotes','ANIMATION_Emotes_And_Taunts_SourceFiles_v1.zip')):
    zipfile.ZipFile(os.path.join(ZIPS,z)).extractall(os.path.join(S,name))
M=[ # (target name, source stem w/o A_POLY_ and _Masc, pack)
("Relaxed_ArmsFolded_Casual_Loop","IDL_ArmsFolded_Casual_Loop","idles"),
("Bored_ArmsFolded_Grumpy_Loop","IDL_ArmsFolded_Grumpy_Loop","idles"),
("Relaxed_HandsOnHips_Loop","IDL_HandsOnHips_Base_Loop","idles"),
("Bored_HandsOnHips_Grumpy_Loop","IDL_HandsOnHips_Grumpy_Loop","idles"),
("Relaxed_Lean_L_Base_Loop","IDL_Lean_L_Base_Loop","idles"),
("Relaxed_Lean_R_Base_Loop","IDL_Lean_R_Base_Loop","idles"),
("Relaxed_Lean_B_ArmsFolded_Loop","IDL_Lean_B_ArmsFolded_Loop","idles"),
("Wounded_Posture_Slumped_Loop","IDL_Posture_Slumped_Loop","idles"),
("Afraid_Posture_Shy_Loop","IDL_Posture_Shy_Loop","idles"),
("Tired_Sway_Drunk_Loop","IDL_Sway_Drunk_Loop","idles"),
("Bored_FootTap","IDL_Bored_FootTap","idles"),
("Bored_KickGround","IDL_Bored_KickGround","idles"),
("Bored_SlumpBack","IDL_Bored_SlumpBack","idles"),
("Bored_SwingArms","IDL_Bored_SwingArms","idles"),
("Bored_CheckWatch","IDL_CheckWatch","idles"),
("Relaxed_WeightShift_L","IDL_WeightShift_L","idles"),
("Relaxed_WeightShift_R","IDL_WeightShift_R","idles"),
("Tired_Yawn","IDL_Yawn","idles"),
("Tired_Stretch_Arms","IDL_Stretch_Arms","idles"),
("Tired_Stretch_Shoulders","IDL_Stretch_Shoulders","idles"),
("Alert_Look_L","IDL_Look_L","idles"),
("Alert_Look_R","IDL_Look_R","idles"),
("Alert_Look_L_Behind","IDL_Look_L_Behind","idles"),
("Alert_Look_R_Behind","IDL_Look_R_Behind","idles"),
("Alert_Look_Up","IDL_Look_Up","idles"),
("Afraid_Look_L_Scared","IDL_Look_L_Scared","idles"),
("Afraid_Look_R_Scared","IDL_Look_R_Scared","idles"),
("Relaxed_Thoughtful_L_ChinScratch","IDL_Thoughtful_L_ChinScratch","idles"),
("Relaxed_Inspect_Hands","IDL_Inspect_Hands","idles"),
("Drink_Sip","IDL_Drink_Sip","idles"),
("Drink_Swig","IDL_Drink_Swig","idles"),
("Eat_Small","IDL_Eat_Small","idles"),
("Eat_Large","IDL_Eat_Large","idles"),
("Eat_Scoff","IDL_Eat_Scoff","idles"),
("Pray_Standing_Loop","IDL_Pray_Standing_Loop","idles"),
("Wave_Small","IDL_Wave_Small_Loop","idles"),
("Wave_Large","IDL_Wave_Large_Loop","idles"),
("Nod_Greet","IDL_HeadNod_Greet","idles"),
("Nod_Thanks","IDL_HeadNod_Thanks","idles"),
("Nod_Small","IDL_HeadNod_Small","idles"),
("Refuse_HeadShake_Small","IDL_HeadShake_Small","idles"),
("Refuse_HeadShake_Disappointed","IDL_HeadShake_Disappointed","idles"),
("Plead_F","IDL_Plead_F","idles"),
("Point_Index_F","IDL_PointHand_Index_F","idles"),
("Point_Index_L","IDL_PointHand_Index_L","idles"),
("Point_Index_R","IDL_PointHand_Index_R","idles"),
("Cheer_BeatChest","EMOT_Celebrate_BeatChest","emotes"),
("Cheer_Clapping_Polite","EMOT_Celebrate_Clapping_Polite","emotes"),
("Cheer_Happy_FistPump","EMOT_Happy_FistPump","emotes"),
("Cheer_Happy_ArmsRaised","EMOT_Happy_ArmsRaised","emotes"),
("Cheer_Happy_ThumbsUp","EMOT_Happy_ThumbsUp","emotes"),
("Dance_ChestPump","EMOT_Dance_ChestPump","emotes"),
("Dance_RunningStep","EMOT_Dance_RunningStep","emotes"),
("Dance_Twist","EMOT_Dance_Twist","emotes"),
("Dance_Spin_Slick","EMOT_Dance_Spin_Slick","emotes"),
("Cry_Sad_Crying","EMOT_Sad_Crying","emotes"),
("Afraid_Sad_Facepalm","EMOT_Sad_Facepalm","emotes"),
("Gesture_Shrug","EMOT_Sad_Shrug","emotes"),
("Gesture_Beckon_Finger","EMOT_Greet_Beckon_Finger","emotes"),
("Gesture_Salute","EMOT_Greet_Salute","emotes"),
("Gesture_Greet_Wave","EMOT_Greet_Wave","emotes"),
("Gesture_Greet_Bow","EMOT_Greet_Bow","emotes"),
("Gesture_CalmDown","EMOT_Reproach_CalmDown","emotes"),
("Refuse_WaveAway","EMOT_Reproach_WaveAway","emotes"),
("Angry_ShakeFist","EMOT_Angry_ShakeFist","emotes"),
("Angry_MenacingFists","EMOT_Aggressive_MenacingFists","emotes"),
("Roar_High","EMOT_Aggressive_Roar_High","emotes"),
("Roar_Low","EMOT_Aggressive_Roar_Low","emotes"),
]
SW=[ # melee body clips from the sword pack (plain, not RootMotion): (target name, exact source file)
("Melee_Swing_Light_A","A_Attack_LightCombo01A_Sword"),("Melee_Swing_Light_B","A_Attack_LightCombo01B_Sword"),("Melee_Swing_Light_C","A_Attack_LightCombo01C_Sword"),
("Melee_Swing_Heavy_A","A_Attack_HeavyCombo01A_Sword"),("Melee_Swing_Heavy_B","A_Attack_HeavyCombo01B_Sword"),("Melee_Swing_Heavy_C","A_Attack_HeavyCombo01C_Sword"),
("Melee_Stab_Heavy","A_Attack_HeavyStab01_Sword"),("Melee_Stab_Fencing","A_Attack_LightFencing01_Sword"),
("Pistol_Draw","A_Draw_Sword_Masc"),("Pistol_Holster","A_Sheathe_Sword_Masc"),      # a draw from the hip: the pistol on the thigh (a melee weapon hangs on the back and uses the over-the-shoulder clips)
]
dst=os.path.join(ROOT,'src_synty','curated')
os.makedirs(dst,exist_ok=True)
ok=0
for tgt,stem,pack in M:
    f=glob.glob('%s/%s/**/A_POLY_%s_Masc.fbx'%(S,pack,stem),recursive=True)
    if not f: print("MISSING",stem); continue
    shutil.copy(f[0],'%s/A_%s_Masc.fbx'%(dst,tgt)); ok+=1
print("copied",ok,"of",len(M))

for tgt,src in SW:
    f=glob.glob('%s/sword/**/%s.fbx'%(S,src),recursive=True)
    if not f: print("MISSING",src); continue
    shutil.copy(f[0],'%s/A_%s_Masc.fbx'%(dst,tgt)); ok+=1
print("sword clips done")
