Scriptname UM_Main extends Quest
{Unraveling Magic - ponto de entrada.
Carrega os dados, registra a hotkey, garante a habilidade de acompanhamento de inventário
no jogador e abre o menu. A conversa com o menu (eventos UM_Action) fica no UM_Alchemy,
para as ações não passarem por mais um script (cada chamada entre scripts custa caro).
As propriedades são opcionais: se ficarem vazias, os forms são buscados pelos FormIDs
fixos do UnravelingMagic.esp (criado pelo script UM_BuildPlugin do xEdit).}

string Property PluginName = "UnravelingMagic.esp" AutoReadOnly
int Property FID_ResearchJournal = 0xE00 AutoReadOnly
int Property FID_TrackerAbility = 0xE31 AutoReadOnly
string Property MenuSwf = "unravelingmagic" AutoReadOnly

Actor Property PlayerRef Auto
MiscObject Property ResearchJournal Auto
Spell Property OpenMenuPower Auto
{Opcional: lesser power que abre o menu (efeito UM_OpenMenuEffect). Vazio = só hotkey.}

int _hotkey = 0
bool _busy = false
bool _swfOpen = false
bool _debug = true

Event OnInit()
	Reload()
EndEvent

; Recarrega JSON, resolve forms e registra a hotkey.
; Roda no início, quando os JSON mudam (detectado ao abrir o menu) ou pela opção "Reload data files".
Function Reload()
	UM_Registry r = Registry()
	r.Load()
	if !PlayerRef
		PlayerRef = Game.GetPlayer()
	endif
	if !ResearchJournal
		ResearchJournal = Game.GetFormFromFile(FID_ResearchJournal, PluginName) as MiscObject
	endif
	Magic().Load() ; antes do UM_Alchemy: os itens da aba MAGIC entram na lista do acompanhante
	UM_Alchemy alch = Alchemy()
	alch.ResolveForms(PluginName)
	alch.RefreshTrackerGates()
	r.AttachTo(alch)
	alch.InvalidateIngCache()
	UnregisterForAllModEvents() ; versões antigas registravam os eventos do menu aqui
	UnregisterForAllKeys()
	; a tecla escolhida no MCM (UM.Hotkey, por save; -1 = nenhuma) vale mais que a do Config.json
	_hotkey = StorageUtil.GetIntValue(None, "UM.Hotkey", 0)
	if _hotkey == 0
		_hotkey = r.CfgInt("hotkey", 0)
	endif
	_debug = r.CfgInt("debugLog", 1) != 0
	if _hotkey > 0
		RegisterForKey(_hotkey)
	endif
	if OpenMenuPower && !PlayerRef.HasSpell(OpenMenuPower)
		PlayerRef.AddSpell(OpenMenuPower, false)
	endif
	EnsureTracker()
EndFunction

; Habilidade invisível que acompanha o inventário (UM_InvTracker). Só existe se o ESP
; foi gerado com a versão nova do UM_BuildPlugin; sem ela o menu conta o inventário ao abrir.
Function EnsureTracker()
	if Alchemy().HasTracker()
		return
	endif
	Spell ab = Game.GetFormFromFile(FID_TrackerAbility, PluginName) as Spell
	if ab && !PlayerRef.HasSpell(ab)
		PlayerRef.AddSpell(ab, false)
	endif
EndFunction

; ---- hotkey (usado pelo UM_MCM) ----
int Function GetHotkey()
	return _hotkey
EndFunction

; keyCode <= 0: sem tecla (o menu só abre pela power, se houver)
Function SetHotkey(int keyCode)
	if keyCode <= 0
		keyCode = -1
	endif
	StorageUtil.SetIntValue(None, "UM.Hotkey", keyCode)
	ApplyHotkey(keyCode)
EndFunction

; volta para a tecla do Config.json
Function ResetHotkey()
	StorageUtil.UnsetIntValue(None, "UM.Hotkey")
	ApplyHotkey(Registry().CfgInt("hotkey", 0))
EndFunction

Function ApplyHotkey(int keyCode)
	if _hotkey > 0
		UnregisterForKey(_hotkey)
	endif
	_hotkey = keyCode
	if _hotkey > 0
		RegisterForKey(_hotkey)
	endif
	if _debug
		Debug.Trace("[UnravelingMagic] hotkey = " + _hotkey)
	endif
EndFunction

UM_Registry Function Registry()
	return (self as Quest) as UM_Registry
EndFunction

UM_Alchemy Function Alchemy()
	return (self as Quest) as UM_Alchemy
EndFunction

UM_Magic Function Magic()
	return (self as Quest) as UM_Magic
EndFunction

Event OnKeyDown(int keyCode)
	if keyCode != _hotkey || UI.IsTextInputEnabled()
		return
	endif
	; com o menu aberto, a hotkey fecha (o menu em si não trata o K: a repetição da
	; tecla segurada chegava ao menu recém-aberto e o fechava no meio da abertura)
	if _swfOpen && UI.IsMenuOpen("CustomMenu")
		_swfOpen = false
		UI.CloseCustomMenu()
		Alchemy().RequestClose()
		Magic().Flush()
		return
	endif
	if !Utility.IsInMenuMode()
		OpenMenu()
	endif
EndEvent

; Para chamadas vindas de magic effects / outros scripts: abre fora da pilha de quem chamou.
Function RequestOpen()
	RegisterForSingleUpdate(0.25)
EndFunction

Event OnUpdate()
	OpenMenu()
EndEvent

Function OpenMenu()
	if _busy
		return
	endif
	_busy = true
	if Registry().NeedsReload()
		Reload()
	endif
	EnsureTracker()
	; menu (Interface/unravelingmagic.swf). Os dados vão quando o menu pede ("ready"), pelo UM_Alchemy.
	; Sem journal, o próprio menu mostra o aviso.
	UnregisterForModEvent("UM_Action") ; saves de versões anteriores: só o UM_Alchemy responde ao menu
	if !Magic().IsLoaded()
		; save de uma versão sem a aba MAGIC: carrega aqui, fora do menu (é mais rápido)
		Magic().Load()
		Alchemy().RefreshTrackerGates()
		Magic().ForceScan()
	endif
	Magic().NativeSelfTest() ; só com debugLog ligado
	Alchemy().PrepareKnowledge()
	Alchemy().PrepareMenu()
	Magic().PrepareMenu()
	_swfOpen = true
	UI.OpenCustomMenu(MenuSwf)
	_busy = false
EndFunction

; Log de diagnóstico (Data/SKSE/Plugins/UnravelingMagic_debug.log; no MO2 cai em "overwrite").
; Desligue com "debugLog": 0 no Config.json.
Function Dbg(string msg)
	if _debug
		MiscUtil.WriteToFile("Data/SKSE/Plugins/UnravelingMagic_debug.log", msg + "\n", true, true)
	endif
EndFunction
