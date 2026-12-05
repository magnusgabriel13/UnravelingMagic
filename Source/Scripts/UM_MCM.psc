Scriptname UM_MCM extends SKI_ConfigBase
{Unraveling Magic - página no Mod Configuration Menu (SkyUI).
Fica na mesma quest do UM_Main (UM_MainQuest). Sem a SkyUI o script não carrega e o resto do mod
funciona igual (a hotkey continua vindo do Config.json).
A SkyUI chama OnGameReload pelo alias do jogador dela; aqui quem chama é o UM_InvTracker.OnPlayerLoadGame.}

int _oKey = -1

UM_Main Function Main()
	return (self as Quest) as UM_Main
EndFunction

Event OnConfigInit()
	ModName = "Unraveling Magic"
	Pages = new string[1]
	Pages[0] = "General"
EndEvent

Event OnPageReset(string a_page)
	SetCursorFillMode(TOP_TO_BOTTOM)
	AddHeaderOption("Controls")
	_oKey = AddKeyMapOption("Open menu", Main().GetHotkey(), OPTION_FLAG_WITH_UNMAP)
EndEvent

Event OnOptionKeyMapChange(int a_option, int a_keyCode, string a_conflictControl, string a_conflictName)
	if a_option != _oKey
		return
	endif
	if a_conflictControl != ""
		string used = a_conflictControl
		if a_conflictName != ""
			used = a_conflictControl + " (" + a_conflictName + ")"
		endif
		if !ShowMessage("This key is already used by " + used + ". Use it anyway?", true, "Yes", "No")
			return
		endif
	endif
	Main().SetHotkey(a_keyCode)
	SetKeyMapOptionValue(_oKey, Main().GetHotkey())
EndEvent

Event OnOptionDefault(int a_option)
	if a_option == _oKey
		Main().ResetHotkey()
		SetKeyMapOptionValue(_oKey, Main().GetHotkey())
	endif
EndEvent

Event OnOptionHighlight(int a_option)
	if a_option == _oKey
		SetInfoText("Opens and closes the Unraveling Magic menu. Default: K.")
	endif
EndEvent
