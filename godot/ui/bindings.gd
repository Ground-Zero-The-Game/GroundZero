extends RefCounted
# Controls list shown in Settings > Controls: [action label, key text]. Display only for now: the player reads raw keys.
# When player input moves to InputMap actions, this table becomes the rebind list (action name + default event).
const LIST := [
	["Move", "W A S D"], ["Sprint", "Shift"], ["Walk slowly", "Alt"], ["Crouch", "Ctrl / C"], ["Jump", "Space"],
	["Fire", "Left mouse"], ["Aim", "Right mouse"], ["Reload", "R"], ["Weapons", "1 - 3"], ["Suppressor", "T"],
	["View (first / third person)", "V"], ["RTS view", "Tab"], ["Pause / settings", "Esc"], ["Mute", "M"],
	["Controls hint on / off", "F1"], ["Performance overlay", "F3"], ["Bug report", "F8"],
]
