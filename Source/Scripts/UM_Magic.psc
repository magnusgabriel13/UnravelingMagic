Scriptname UM_Magic extends Quest
{Unraveling Magic - aba MAGIC (ARTIFACTS, SCROLLS, MAGIC EXPERIMENTS, UNRAVEL MAGIC).
Fica no mesmo quest que UM_Main, UM_Registry e UM_Alchemy.

Recebe os mesmos eventos do menu (UM_Action) que o UM_Alchemy, numa thread própria:
  - "ready": lê o estado (magias conhecidas, escolas, burnout, inventário) e manda ao menu;
  - "m|...": ações da aba MAGIC (o UM_Alchemy ignora essas);
  - "close": aplica o que ficou pendente.
O knowledge continua no UM_Alchemy (uma chamada por ação: AddKnowledgeList).

Menu <- Papyrus:  UI.InvokeStringA("CustomMenu", "_root.umMagic", linhas)
  BEGIN | BEGIN|DELTA
  M|burnout|limit|diseased|startLevel|paper|ink|day|hour
  SC|SCHOOL|level|pct
  S|idx|Name|SCHOOL|DIFF|GROUP:TAG,TAG;...|known       (só no envio completo)
  SK|idx                                              (magia recém-aprendida)
  A|Name|carried|xp
  R|ScrollName|carried|gold|spellIdx                  (scrolls no inventário)
  U|ScrollName|times|gold|spellIdx                    (scrolls já consumidos)
  T|TAG|DIFF|count                                    (teses)
  K|TAG|level|pct                                     (knowledge que mudou)
  L|KIND|...                                          (registro da última ação)
  P|SoundEditorID                                     (som que o menu toca: tomo, soul trap)
  END
Menu -> Papyrus (UM_Action):
  m|art|Burned Book   m|scroll|Nome   m|study|spellIdx|horas   m|write|TAG|DIFF
  m|apply|TAG:DIFF,TAG:DIFF,...}

string Property PluginName = "UnravelingMagic.esp" AutoReadOnly
string Property SpellsFile = "UnravelingMagic/Spells.json" AutoReadOnly
string Property PatchFolder = "UnravelingMagic/Patches" AutoReadOnly
int Property MaxSpells = 512 AutoReadOnly
int Property FID_SpellList = 0xE40 AutoReadOnly
int Property FID_PaperList = 0xE41 AutoReadOnly
int Property FID_InkList = 0xE42 AutoReadOnly
int Property FID_BurnedList = 0xE43 AutoReadOnly
int Property FID_Cryptic = 0xE44 AutoReadOnly
int Property FID_VendorLists = 0xE45 AutoReadOnly
int Property FID_LootLists = 0xE46 AutoReadOnly
int Property FID_LootBoss = 0xE60 AutoReadOnly ; só existe no ESP gerado com as listas de loot
int Property FID_Disease = 0xE51 AutoReadOnly
int Property FID_BurnEffect = 0xE50 AutoReadOnly
int Property FID_Tracker = 0xE31 AutoReadOnly
int Property FID_Journal = 0xE00 AutoReadOnly
int Property FID_Alembic = 0xE11 AutoReadOnly
; Skyrim.esm: a cama do jogador (NobleBedSingle01, dono = Player) no Hall of Attainment e a localização dela
int Property FID_CollegeBed = 0x083180 AutoReadOnly
int Property FID_CollegeBedLoc = 0x0D16E5 AutoReadOnly ; WinterholdCollegeDormitory2Location

Actor _player
bool _placingKit = false

; ---- magias registradas (Spells.json)
string[] _spName
string[] _spSchool
int[] _spMod          ; 1 NOVICE .. 5 MASTER
string[] _spGroups    ; "ELEMENT:FIRE;TARGET:AIMED;..."
string[] _spTags      ; "DESTRUCTION,FIRE,AIMED,..." (escola + tags, sem dificuldade)
int[] _spTagN
Form[] _spForm
int[] _spKnown
int _spN = 0
int _baseSpN = 0      ; as primeiras _baseSpN vêm do Spells.json; o resto, dos patches
string[] _patchFiles
string _loadSig = ""
bool _loading = false
int _patchN = 0
string[] _allTags     ; todas as tags sem dificuldade, sem repetição
int _allN = 0
int _schoolTagN = 5
int _spellCountSeen = -1
int _baseSpellsSeen = -1

; ---- escolas
string[] _schTag      ; DESTRUCTION...
string[] _schAV       ; Destruction...
int[] _schLvl
int[] _schPct
ActorValueInfo[] _schAVI  ; guardados para não buscar de novo a cada abertura
float[] _schNeed      ; XP para passar do nível _schNeedLvl (só muda quando o nível muda)
int[] _schNeedLvl

; ---- linhas "S|..." das magias, montadas uma vez (refeitas quando as magias conhecidas mudam)
string[] _spLines
bool _spLinesOk = false

; ---- burnout, tempo
float _burn = 0.0
float _limit = 100.0
int _plLevel = 0
bool _diseased = false
Spell _disease
MagicEffect _burnEffect
GlobalVariable _gameHour
GlobalVariable _gameDays
int _day = 0
float _hour = 0.0

; ---- itens
Form[] _paperForms
Form[] _inkForms
Form[] _burnedForms
Form _cryptic
Form[] _invF          ; itens da aba MAGIC no inventário (scrolls, papel, tinta, livros)
int[] _invC
int _invN = 0

; ---- scrolls (nome, valor e magia por form; consultados uma vez)
Form[] _scF
string[] _scName
int[] _scGold
int[] _scSpell
int _scN = 0
int _scVer = 0        ; muda quando a regra de casar scroll e magia muda (refaz a lista)

; ---- scrolls consumidos (referência)
string[] _usName
int[] _usCount
int[] _usGold
int[] _usSpell
int _usN = 0
bool _usDirty = false

; ---- teses
string[] _thTag
int[] _thMod
int[] _thCount
int _thN = 0
bool _thDirty = false
bool _storeLoaded = false

; ---- mudanças no jogo (Flush, depois de responder ao menu)
Form[] _opF
int[] _opD
int _opN = 0
string[] _skQ
float[] _skA
int _skN = 0
Form[] _addSpells
int _addN = 0
float _hoursQ = 0.0
bool _diseaseAdd = false
bool _burnDirty = false
bool _kGiven = false

; ---- saída
string _sound = ""    ; som que o menu toca com a próxima resposta (linha "P|nome")
string[] _log
int _logN = 0
int[] _newKnown
int _newKnownN = 0
string[] _kOut
int _kOutN = 0

; ---- fila
string[] _queue
int _queueN = 0
bool _working = false
float _workStart = 0.0
bool _prepared = false
bool _needScan = false
int _rng = 0
bool _debug = true

UM_Alchemy Function Alch()
	return (self as Quest) as UM_Alchemy
EndFunction

Function Dbg(string msg)
	if _debug
		MiscUtil.WriteToFile("Data/SKSE/Plugins/UnravelingMagic_debug.log", msg + "\n", true, true)
	endif
EndFunction

string Function DiffName(int m)
	if m == 1
		return "NOVICE"
	elseif m == 2
		return "APPRENTICE"
	elseif m == 3
		return "ADEPT"
	elseif m == 4
		return "EXPERT"
	endif
	return "MASTER"
EndFunction

int Function DiffMod(string d)
	if d == "NOVICE"
		return 1
	elseif d == "APPRENTICE"
		return 2
	elseif d == "ADEPT"
		return 3
	elseif d == "EXPERT"
		return 4
	elseif d == "MASTER"
		return 5
	endif
	return 0
EndFunction

; =====================================================================
; Carga (fora do menu: UM_Main.Reload)
; =====================================================================

Function Load()
	_player = Game.GetPlayer()
	_debug = JsonUtil.GetIntValue("UnravelingMagic/Config.json", "debugLog", 1) != 0
	_schTag = new string[5]
	_schAV = new string[5]
	_schTag[0] = "DESTRUCTION"
	_schAV[0] = "Destruction"
	_schTag[1] = "RESTORATION"
	_schAV[1] = "Restoration"
	_schTag[2] = "ALTERATION"
	_schAV[2] = "Alteration"
	_schTag[3] = "ILLUSION"
	_schAV[3] = "Illusion"
	_schTag[4] = "CONJURATION"
	_schAV[4] = "Conjuration"
	_schLvl = new int[5]
	_schPct = new int[5]
	_loading = true
	float t0 = Utility.GetCurrentRealTime()
	LoadSpells()
	ResolveForms()
	_loadSig = SpellSourcesSig()
	_loading = false
	Dbg("magias carregadas em " + UM_Util.FormatF(Utility.GetCurrentRealTime() - t0) + "s: " + _spN + " (" + _baseSpN + " do mod base, " + _patchN + " patch(es))")
	_spellCountSeen = -1
	_baseSpellsSeen = -1
	_spLinesOk = false
EndFunction

; Spells.json (mod base) + um JSON por patch de compatibilidade em StorageUtilData/UnravelingMagic/Patches.
; Patch: "plugin" (o ESP do outro mod; sem ele instalado o patch é ignorado) e "spells":
; "Nome|ESCOLA|DIFICULDADE|GRUPO:TAG,..;..|FormID local (decimal)|plugin dono (opcional, se não for o do patch)".
Function LoadSpells()
	_spName = Utility.CreateStringArray(MaxSpells, "")
	_spSchool = Utility.CreateStringArray(MaxSpells, "")
	_spMod = Utility.CreateIntArray(MaxSpells, 0)
	_spGroups = Utility.CreateStringArray(MaxSpells, "")
	_spTags = Utility.CreateStringArray(MaxSpells, "")
	_spTagN = Utility.CreateIntArray(MaxSpells, 0)
	_spForm = Utility.CreateFormArray(MaxSpells, None)
	_spKnown = Utility.CreateIntArray(MaxSpells, 0)
	_allTags = Utility.CreateStringArray(64, "")
	_allN = 0
	int k = 0
	while k < 5
		_allTags[k] = _schTag[k]
		k += 1
	endwhile
	_allN = 5
	_spN = 0
	string[] lines = JsonUtil.StringListToArray(SpellsFile, "spells")
	int i = 0
	while i < lines.Length
		AddSpellLine(lines[i], "")
		i += 1
	endwhile
	_baseSpN = _spN
	LoadPatches()
	LoadScrollMap()
EndFunction

; 0.1.5: "scrollSpells" no Spells.json: "Plugin|0xIDdoScroll|Nome da magia". O scroll é ligado à magia pelo form,
; não pelo nome "Scroll of X" (que muda com a tradução do jogo).
Form[] _scrMapF
int[] _scrMapSp
int _scrMapN = 0
Function LoadScrollMap()
	int n = JsonUtil.StringListCount(SpellsFile, "scrollSpells")
	_scrMapF = Utility.CreateFormArray(n + 1, None)
	_scrMapSp = Utility.CreateIntArray(n + 1, -1)
	_scrMapN = 0
	int i = 0
	while i < n
		string[] p = PapyrusUtil.StringSplit(JsonUtil.StringListGet(SpellsFile, "scrollSpells", i), "|")
		if p.Length >= 3 && Game.IsPluginInstalled(p[0])
			int sp = _spName.Find(p[2])
			Form f = Game.GetFormFromFile(UM_Util.HexToInt(p[1]), p[0])
			if f && sp >= 0 && sp < _spN
				_scrMapF[_scrMapN] = f
				_scrMapSp[_scrMapN] = sp
				_scrMapN += 1
			endif
		endif
		i += 1
	endwhile
EndFunction

; Assinatura barata das fontes de magias: nº do Spells.json + cada patch (arquivo, nº de magias, plugin instalado).
string Function SpellSourcesSig()
	string sig = "v3:" + JsonUtil.StringListCount(SpellsFile, "spells") ; v3 (0.1.5): FormID nas linhas do Spells.json
	string[] files = JsonUtil.JsonInFolder(PatchFolder)
	int f = 0
	while f < files.Length
		string file = files[f]
		if StringUtil.Find(file, "/") < 0
			file = PatchFolder + "/" + file
		endif
		string plugin = JsonUtil.GetStringValue(file, "plugin", "")
		sig += ";" + file + ":" + JsonUtil.StringListCount(file, "spells") + ":" + (plugin == "" || Game.IsPluginInstalled(plugin))
		f += 1
	endwhile
	return sig
EndFunction
Function LoadPatches()
	_patchFiles = Utility.CreateStringArray(16, "")
	_patchN = 0
	string[] files = JsonUtil.JsonInFolder(PatchFolder)
	int f = 0
	while f < files.Length
		string file = files[f]
		if StringUtil.Find(file, "/") < 0
			file = PatchFolder + "/" + file
		endif
		string plugin = JsonUtil.GetStringValue(file, "plugin", "")
		string[] lines = JsonUtil.StringListToArray(file, "spells")
		int n = lines.Length
		if plugin != "" && !Game.IsPluginInstalled(plugin)
			Dbg("patch " + file + ": " + plugin + " não está instalado, ignorado")
		elseif n > 0 && _patchN < 16
			_patchFiles[_patchN] = file
			_patchN += 1
			int before = _spN
			int found = 0
			int i = 0
			while i < n
				int idx = AddSpellLine(lines[i], plugin)
				if idx >= 0 && _spForm[idx]
					found += 1
				endif
				i += 1
			endwhile
			Dbg("patch " + file + " (" + plugin + "): " + (_spN - before) + " magias, " + found + " encontradas no jogo")
		endif
		f += 1
	endwhile
EndFunction

; Lê uma linha de magia. Com plugin, a 5a coluna é o FormID da magia nesse plugin. Retorna o índice ou -1.
int Function AddSpellLine(string line, string plugin)
	string[] p = PapyrusUtil.StringSplit(line, "|")
	if p.Length < 3 || _spN >= MaxSpells
		return -1
	endif
	string nm = p[0]
	int dup = _spName.Find(nm)
	if dup >= 0 && dup < _baseSpN && plugin != "" ; mesmo nome entre patches é permitido (ex.: Ghostwalk no Apocalypse e no Mysticism)
		Dbg("magia com nome de magia vanilla ignorada: " + nm)
		return -1
	elseif dup >= 0 && dup < _spN && plugin == ""
		Dbg("magia repetida ignorada: " + nm)
		return -1
	endif
	int s = _spN
	_spName[s] = nm
	_spSchool[s] = p[1]
	_spMod[s] = DiffMod(p[2])
	string groups = ""
	if p.Length >= 4
		groups = p[3]
	endif
	_spGroups[s] = groups
	string tags = _spSchool[s]
	int tn = 1
	string[] gs = PapyrusUtil.StringSplit(groups, ";")
	int g = 0
	while g < gs.Length
		string[] kv = PapyrusUtil.StringSplit(gs[g], ":")
		if kv.Length == 2
			string[] ts = PapyrusUtil.StringSplit(kv[1], ",")
			int t = 0
			while t < ts.Length
				string tag = ts[t]
				if tag != ""
					tags += "," + tag
					tn += 1
					int at = _allTags.Find(tag)
					if (at < 0 || at >= _allN) && _allN < 64
						_allTags[_allN] = tag
						_allN += 1
					endif
				endif
				t += 1
			endwhile
		endif
		g += 1
	endwhile
	_spTags[s] = tags
	_spTagN[s] = tn
	; FormID (decimal) + plugin dono. Nos patches o dono padrão é o plugin do patch. No Spells.json (0.1.5) cada linha
	; traz os dois: a magia é achada pelo form, não pelo nome (o nome muda com a tradução do jogo).
	string owner = plugin
	if p.Length >= 6 && p[5] != ""
		owner = p[5] ; magia restaurada que mora no Skyrim.esm/DLC
	endif
	if owner != "" && p.Length >= 5 && (p[4] as int) > 0 && Game.IsPluginInstalled(owner)
		_spForm[s] = Game.GetFormFromFile(p[4] as int, owner) as Spell
	endif
	_spN += 1
	return s
EndFunction
Function ResolveForms()
	FormList fl = Game.GetFormFromFile(FID_SpellList, PluginName) as FormList
	Form placeholder = Game.GetFormFromFile(FID_Tracker, PluginName)
	if fl
		Form[] all = fl.ToArray()
		int i = 0
		while i < all.Length
			Form f = all[i]
			if f && f != placeholder
				; confere pelo nome (o Spells.json pode ter mudado de ordem)
				int idx = -1
				if i < _baseSpN && _spName[i] == f.GetName()
					idx = i
				else
					idx = _spName.Find(f.GetName())
				endif
				if idx >= 0 && idx < _baseSpN && !_spForm[idx]
					_spForm[idx] = f
				endif
			endif
			i += 1
		endwhile
	endif
	_paperForms = ListForms(FID_PaperList)
	_inkForms = ListForms(FID_InkList)
	_burnedForms = ListForms(FID_BurnedList)
	_cryptic = Game.GetFormFromFile(FID_Cryptic, PluginName)
	_disease = Game.GetFormFromFile(FID_Disease, PluginName) as Spell
	_burnEffect = Game.GetFormFromFile(FID_BurnEffect, PluginName) as MagicEffect
	_gameHour = Game.GetFormFromFile(0x38, "Skyrim.esm") as GlobalVariable
	_gameDays = Game.GetFormFromFile(0x39, "Skyrim.esm") as GlobalVariable
	DistributeItems()
	ApplyLootChances()
EndFunction

Form[] Function ListForms(int fid)
	FormList fl = Game.GetFormFromFile(fid, PluginName) as FormList
	if fl
		return fl.ToArray()
	endif
	Form[] empty
	return empty
EndFunction

; Papel e tinta no estoque dos vendedores de tomos e no loot (uma vez por save; o jogo guarda a mudança).
; As listas de vendedor são "Use All": o jogo sorteia a lista inteira a cada reposição do estoque
; (a cada 48 h), então todo estoque novo vem com 5 rolos de papel e 1 tinteiro.
; Versão 2: inclui as listas dos professores da Faculdade (e do Talvas, no Dragonborn).
; Versão 3: 1 Research Journal e 1 Alembic em cada estoque novo desses mesmos vendedores.
Function DistributeItems()
	int ver = StorageUtil.GetIntValue(None, "UM.Distributed", 0)
	if ver >= 3
		return
	endif
	Form[] vendors = ListForms(FID_VendorLists)
	int i = 0
	if ver < 2
		if _paperForms.Length == 0 || _inkForms.Length == 0
			return
		endif
		Form paper = _paperForms[0]
		Form ink = _inkForms[0]
		while i < vendors.Length
			LeveledItem li = vendors[i] as LeveledItem
			if li && !HasEntry(li, paper)
				li.AddForm(paper, 1, 5)
				li.AddForm(ink, 1, 1)
			endif
			i += 1
		endwhile
		if ver < 1
			Form[] loot = ListForms(FID_LootLists)
			i = 0
			while i < loot.Length
				LeveledItem lj = loot[i] as LeveledItem
				if lj
					lj.AddForm(paper, 1, 3)
					lj.AddForm(ink, 1, 1)
				endif
				i += 1
			endwhile
			if vendors.Length > 0 || loot.Length > 0
				ver = 1
			endif
		endif
		; com o ESP antigo a lista de vendedores ainda não tem a Faculdade: fica na versão 1
		if ver >= 1 && Game.GetFormFromFile(FID_LootBoss, PluginName)
			ver = 2
		endif
	endif
	if ver == 2
		Form journal = Game.GetFormFromFile(FID_Journal, PluginName)
		Form alembic = Game.GetFormFromFile(FID_Alembic, PluginName)
		if journal && alembic && vendors.Length > 0
			i = 0
			while i < vendors.Length
				LeveledItem lk = vendors[i] as LeveledItem
				if lk && !HasEntry(lk, journal)
					lk.AddForm(journal, 1, 1)
				endif
				if lk && !HasEntry(lk, alembic)
					lk.AddForm(alembic, 1, 1)
				endif
				i += 1
			endwhile
			ver = 3
			Dbg("vendedores: research journal e alembic em " + vendors.Length + " listas")
		endif
	endif
	StorageUtil.SetIntValue(None, "UM.Distributed", ver)
EndFunction

; Research Journal e Alembic em cima da cama do jogador no Hall of Attainment (uma vez por save).
; A cama não é persistente: só existe na memória com a célula carregada. Por isso roda quando o
; jogador entra nessa localização (UM_InvTracker.OnLocationChange) ou carrega um save lá dentro.
bool Function InCollegeBedLocation()
	if !_player
		_player = Game.GetPlayer()
	endif
	Location loc = Game.GetFormFromFile(FID_CollegeBedLoc, "Skyrim.esm") as Location
	return loc && _player.GetCurrentLocation() == loc
EndFunction

Function PlaceCollegeKit()
	if _placingKit || StorageUtil.GetIntValue(None, "UM.CollegeKit", 0) != 0
		return
	endif
	_placingKit = true
	if !_player
		_player = Game.GetPlayer()
	endif
	ObjectReference bed = None
	int tries = 0
	while tries < 30 && !(bed && bed.Is3DLoaded())
		bed = Game.GetFormFromFile(FID_CollegeBed, "Skyrim.esm") as ObjectReference
		if !(bed && bed.Is3DLoaded())
			Utility.Wait(0.5)
		endif
		tries += 1
	endwhile
	Form journal = Game.GetFormFromFile(FID_Journal, PluginName)
	Form alembic = Game.GetFormFromFile(FID_Alembic, PluginName)
	if bed && bed.Is3DLoaded() && !bed.IsDisabled() && journal && alembic
		float a = bed.GetAngleZ()
		ObjectReference j = PlaceOnBed(bed, journal, a, -22.0)
		ObjectReference al = PlaceOnBed(bed, alembic, a, 22.0)
		StorageUtil.SetIntValue(None, "UM.CollegeKit", 1)
		Dbg("college kit: journal " + j + " e alembic " + al + " na cama do jogador (ângulo " + a + ")")
	else
		; fora da célula (saiu antes da cama carregar) ou cama removida por outro mod: tenta na próxima entrada
		Dbg("college kit: cama do jogador não disponível (bed=" + bed + ", 3D=" + (bed && bed.Is3DLoaded()) + ")")
	endif
	_placingKit = false
EndFunction

; Lado a lado no meio do colchão (side = deslocamento no eixo X local da cama), um pouco acima
; dele: o item nasce desligado, vai para o lugar, aparece e cai sobre a cama.
ObjectReference Function PlaceOnBed(ObjectReference bed, Form item, float angle, float side)
	ObjectReference r = bed.PlaceAtMe(item, 1, false, true)
	if !r
		return None
	endif
	r.MoveTo(bed, side * Math.Cos(angle), -side * Math.Sin(angle), 70.0, true)
	r.Enable()
	int w = 0
	while w < 10 && !r.Is3DLoaded()
		Utility.Wait(0.1)
		w += 1
	endwhile
	if r.Is3DLoaded()
		r.ApplyHavokImpulse(0.0, 0.0, -1.0, 0.5)
	endif
	return r
EndFunction

bool Function HasEntry(LeveledItem li, Form f)
	int n = li.GetNumForms()
	int i = 0
	while i < n
		if li.GetNthForm(i) == f
			return true
		endif
		i += 1
	endwhile
	return false
EndFunction

; A cada save carregado (UM_InvTracker.OnPlayerLoadGame): um ESP novo pode trazer listas
; de vendedor novas, e as chances de loot precisam ser reaplicadas.
Function GameLoaded()
	RegisterForModEvent("UM_Combusted", "OnUMCombusted") ; perk Combustion (DLL), registro some a cada load
	; relê Spells.json + patches quando algo mudou (patch instalado/removido, plugin ligado/desligado)
	if _spN == 0 || SpellSourcesSig() != _loadSig
		Load()
	else
		DistributeItems()
		ApplyLootChances()
	endif
	Dbg("debugKnowledge: " + UM_Knowledge.ApplyDebugKnowledge())
	UM_Knowledge.PushAllToNative()
	Dbg("perks: FIRE " + UM_Native.GetKnowledge("FIRE") + ", FROST " + UM_Native.GetKnowledge("FROST") + ", LIGHTNING " + UM_Native.GetKnowledge("LIGHTNING") + " (nível visto pela DLL)")
	NativeSelfTest()
	; save carregado dentro do Hall of Attainment (o OnLocationChange não dispara nesse caso)
	if StorageUtil.GetIntValue(None, "UM.CollegeKit", 0) == 0 && InCollegeBedLocation()
		PlaceCollegeKit()
	endif
EndFunction

; Com debugLog ligado: grava em SKSE/Plugins/UnravelingMagic_native.log o que a DLL enxerga.
Function NativeSelfTest()
	if !_debug
		return
	endif
	string f = "Data/SKSE/Plugins/UnravelingMagic_native.log"
	int ver = UM_Native.GetVersion()
	MiscUtil.WriteToFile(f, "DLL version: " + ver + "\n", false, true)
	if ver <= 0
		return
	endif
	Actor p = Game.GetPlayer()
	string[] gems = UM_Native.GetSoulGems(p)
	MiscUtil.WriteToFile(f, "== Soul gems (" + gems.Length + ")\n" + PapyrusUtil.StringJoin(gems, "\n") + "\n", true, true)
	; Comparacao: o que o Papyrus conta de cada soul gem vanilla (vazia e cheia de fabrica).
	int[] ids = new int[10]
	ids[0] = 0x2E4E2
	ids[1] = 0x2E4E3
	ids[2] = 0x2E4E4
	ids[3] = 0x2E4E6
	ids[4] = 0x2E4F3
	ids[5] = 0x2E4F4
	ids[6] = 0x2E4FC
	ids[7] = 0x2E4FF
	ids[8] = 0x2E500
	ids[9] = 0x2E504
	string cmp = "== Papyrus GetItemCount\n"
	int i = 0
	while i < ids.Length
		Form g = Game.GetFormFromFile(ids[i], "Skyrim.esm")
		if g
			cmp += g.GetName() + " [" + ids[i] + "] = " + p.GetItemCount(g) + "\n"
		endif
		i += 1
	endwhile
	MiscUtil.WriteToFile(f, cmp, true, true)
	string[] items = UM_Native.GetEnchantedItems(p)
	MiscUtil.WriteToFile(f, "== Enchanted items (" + items.Length + ")\n" + PapyrusUtil.StringJoin(items, "\n") + "\n", true, true)
	string[] ench = UM_Native.GetLearnableEnchantments(false)
	MiscUtil.WriteToFile(f, "== Learnable enchantments (" + ench.Length + ")\n" + PapyrusUtil.StringJoin(ench, "\n") + "\n", true, true)
EndFunction

; Chances de loot do Config.json (em %). O jogo não guarda essa mudança no save,
; por isso roda a cada carregamento e no Reload.
Function ApplyLootChances()
	SetLootChance(0xE62, "lootCrypticBoss")
	SetLootChance(0xE63, "lootBurnedBoss")
	SetLootChance(0xE64, "lootCrypticChest")
	SetLootChance(0xE65, "lootBurnedChest")
	SetLootChance(0xE66, "lootBurnedBarrel")
EndFunction

Function SetLootChance(int fid, string keyName)
	int pct = JsonUtil.GetIntValue("UnravelingMagic/Config.json", keyName, -1)
	if pct < 0
		return
	endif
	if pct > 100
		pct = 100
	endif
	LeveledItem li = Game.GetFormFromFile(fid, PluginName) as LeveledItem
	if li
		li.SetChanceNone(100 - pct)
	endif
EndFunction

; Itens que o acompanhante de inventário também precisa contar.
Form[] Function MagicGateForms()
	Form[] g = Utility.CreateFormArray(48, None)
	int n = 0
	n = AppendForms(g, n, _paperForms)
	n = AppendForms(g, n, _inkForms)
	n = AppendForms(g, n, _burnedForms)
	if _cryptic && n < g.Length
		g[n] = _cryptic
		n += 1
	endif
	return PapyrusUtil.ResizeFormArray(g, n)
EndFunction

int Function AppendForms(Form[] dst, int n, Form[] src)
	int i = 0
	while i < src.Length && n < dst.Length
		if src[i]
			dst[n] = src[i]
			n += 1
		endif
		i += 1
	endwhile
	return n
EndFunction

; =====================================================================
; Estado (ao abrir o menu)
; =====================================================================

bool Function IsLoaded()
	return _spN > 0 && _schTag.Length == 5
EndFunction

; Na próxima leitura, conta o inventário em vez de usar o acompanhante (que ainda não conhece os itens novos).
Function ForceScan()
	_needScan = true
EndFunction

Function EnsureLoaded()
	if _spN == 0 || _schTag.Length < 5
		Load()
	endif
	if !_player
		_player = Game.GetPlayer()
	endif
EndFunction

; Lê o estado atual do jogo. Retorna true se as magias conhecidas mudaram.
bool Function Prepare()
	EnsureLoaded()
	if !_storeLoaded
		LoadStore()
	endif
	bool knownChanged = RefreshKnownSpells()
	int s = 0
	while s < 5
		RefreshSchool(s)
		s += 1
	endwhile
	RefreshBurnout()
	RefreshInventory()
	_prepared = true
	return knownChanged
EndFunction

; Magias conhecidas: as adicionadas ao jogador + as da base (Flames/Healing do início) + as da raça.
; Retorna true se alguma mudou desde a última leitura.
bool Function RefreshKnownSpells()
	int c = _player.GetSpellCount()
	if c == _spellCountSeen && _baseSpellsSeen >= 0
		return false
	endif
	int[] before = PapyrusUtil.SliceIntArray(_spKnown, 0)
	int i = 0
	while i < _spN
		_spKnown[i] = 0
		i += 1
	endwhile
	i = 0
	while i < c
		MarkKnown(_player.GetNthSpell(i))
		i += 1
	endwhile
	ActorBase ab = _player.GetActorBase()
	int b = ab.GetSpellCount()
	i = 0
	while i < b
		MarkKnown(ab.GetNthSpell(i))
		i += 1
	endwhile
	Race rc = _player.GetRace()
	if rc
		int r = rc.GetSpellCount()
		i = 0
		while i < r
			MarkKnown(rc.GetNthSpell(i))
			i += 1
		endwhile
	endif
	_spellCountSeen = c
	_baseSpellsSeen = b
	bool changed = before.Length < _spN
	i = 0
	while i < _spN && !changed
		if before[i] != _spKnown[i]
			changed = true
		endif
		i += 1
	endwhile
	if changed
		_spLinesOk = false
	endif
	return changed
EndFunction

Function MarkKnown(Spell sp)
	if !sp
		return
	endif
	int idx = _spForm.Find(sp)
	if idx >= 0 && idx < _spN
		_spKnown[idx] = 1
	endif
EndFunction

; 2 consultas ao jogo por escola (nível e XP); o resto fica guardado.
Function RefreshSchool(int s)
	int lvl = _player.GetBaseActorValue(_schAV[s]) as int
	_schLvl[s] = lvl
	_schPct[s] = 0
	if lvl >= 100
		_schPct[s] = 100
		return
	endif
	if _schAVI.Length != 5
		_schAVI = new ActorValueInfo[5]
		_schNeed = new float[5]
		_schNeedLvl = new int[5]
	endif
	ActorValueInfo avi = _schAVI[s]
	if !avi
		avi = ActorValueInfo.GetActorValueInfoByName(_schAV[s])
		_schAVI[s] = avi
	endif
	if avi
		if _schNeedLvl[s] != lvl || _schNeed[s] <= 0.0
			_schNeed[s] = avi.GetExperienceForLevel(lvl)
			_schNeedLvl[s] = lvl
		endif
		if _schNeed[s] > 0.0
			_schPct[s] = UM_Util.ClampF(avi.GetSkillExperience() / _schNeed[s] * 100.0, 0.0, 100.0) as int
		endif
	endif
EndFunction

int Function SchoolIndex(string tag)
	return _schTag.Find(tag)
EndFunction

; Sobe de nível -> burnout zera (e a doença sai). Limite = magicka base do jogador.
Function RefreshBurnout()
	_burn = StorageUtil.GetFloatValue(None, "UM.Burnout", 0.0)
	_limit = _player.GetBaseActorValue("Magicka")
	if _limit < 1.0
		_limit = 1.0
	endif
	_plLevel = _player.GetLevel()
	int stored = StorageUtil.GetIntValue(None, "UM.BurnLevel", 0)
	_diseased = _disease && _player.HasSpell(_disease)
	if _diseased && _burnEffect && !_player.HasMagicEffect(_burnEffect)
		; o efeito foi curado (Cure Disease), mas a doença ficou na lista do jogador: tira e zera
		_player.RemoveSpell(_disease)
		_diseased = false
		_burn = 0.0
		_burnDirty = true
	endif
	if stored > 0 && _plLevel > stored && (_burn > 0.0 || _diseased)
		_burn = 0.0
		_burnDirty = true
		if _diseased
			_player.RemoveSpell(_disease)
			_diseased = false
		endif
		LogClear()
		Log("GOLD|You reached a new level. Your burnout fades.")
	endif
	if stored != _plLevel
		StorageUtil.SetIntValue(None, "UM.BurnLevel", _plLevel)
	endif
EndFunction

Function RefreshTime()
	if _gameDays
		_day = _gameDays.GetValue() as int
	endif
	if _gameHour
		_hour = _gameHour.GetValue()
	endif
EndFunction

; Inventário da aba MAGIC, pelo acompanhante (ou contando, sem ele).
Function RefreshInventory()
	_invF = Utility.CreateFormArray(128, None)
	_invC = Utility.CreateIntArray(128, 0)
	_invN = 0
	UM_InvTracker tr = Alch().GetTracker()
	Form[] fs
	int[] cs
	int n = 0
	if tr && tr.IsReady() && !_needScan
		fs = Utility.CreateFormArray(512, None)
		cs = Utility.CreateIntArray(512, 0)
		n = tr.Snapshot(fs, cs)
	else
		fs = _player.GetContainerForms()
		n = fs.Length
		cs = Utility.CreateIntArray(n + 1, 0)
	endif
	bool counted = tr && tr.IsReady() && !_needScan
	_needScan = false
	int i = 0
	while i < n && _invN < 128
		Form f = fs[i]
		if IsMagicItem(f)
			_invF[_invN] = f
			if counted
				_invC[_invN] = cs[i]
			else
				_invC[_invN] = _player.GetItemCount(f)
			endif
			_invN += 1
		endif
		i += 1
	endwhile
	; nomes e valores dos scrolls novos (uma vez por tipo de scroll)
	i = 0
	while i < _invN
		if _invF[i] as Scroll
			ScrollIndex(_invF[i])
		endif
		i += 1
	endwhile
EndFunction

bool Function IsMagicItem(Form f)
	if !f
		return false
	endif
	if f as Scroll
		return true
	endif
	return f == _cryptic || _paperForms.Find(f) >= 0 || _inkForms.Find(f) >= 0 || _burnedForms.Find(f) >= 0
EndFunction

int Function ScrollIndex(Form f)
	if _scF.Length < 256 || _scVer != 4 ; 4 (0.1.5): tabela scrollSpells pelo form
		_scF = Utility.CreateFormArray(256, None)
		_scName = Utility.CreateStringArray(256, "")
		_scGold = Utility.CreateIntArray(256, 0)
		_scSpell = Utility.CreateIntArray(256, -1)
		_scN = 0
		_scVer = 4
	endif
	int i = _scF.Find(f)
	if i >= 0 && i < _scN
		return i
	endif
	if _scN >= 256
		return -1
	endif
	i = _scN
	string nm = f.GetName()
	_scF[i] = f
	_scName[i] = nm
	_scGold[i] = f.GetGoldValue()
	_scSpell[i] = SpellForScroll(nm, f)
	_scN += 1
	return i
EndFunction

; "Scroll of Ice Spike" -> Ice Spike. Com o form do scroll, primeiro a tabela "scrollSpells" (vale em qualquer idioma).
int Function SpellForScroll(string nm, Form f = None)
	if f && _scrMapN > 0
		int m = _scrMapF.Find(f)
		if m >= 0 && m < _scrMapN
			return _scrMapSp[m]
		endif
	endif
	int idx = _spName.Find(nm)
	if idx >= 0 && idx < _spN
		return idx
	endif
	; Mysticism escreve "Scroll of the Fire Rune": tenta sem "Scroll of the " antes de "Scroll of "
	if StringUtil.Find(nm, "Scroll of the ") == 0
		idx = _spName.Find(StringUtil.Substring(nm, 14))
		if idx >= 0 && idx < _spN
			return idx
		endif
	endif
	if StringUtil.Find(nm, "Scroll of ") == 0
		idx = _spName.Find(StringUtil.Substring(nm, 10))
		if idx >= 0 && idx < _spN
			return idx
		endif
	endif
	; nomes que não batem (o jogo base escreve "Scroll of Revanant"): "scrollAliases" no Spells.json
	int a = JsonUtil.StringListCount(SpellsFile, "scrollAliases")
	int i = 0
	while i < a
		string[] kv = PapyrusUtil.StringSplit(JsonUtil.StringListGet(SpellsFile, "scrollAliases", i), "|")
		if kv.Length == 2 && UM_Util.Trim(kv[0]) == nm
			idx = _spName.Find(UM_Util.Trim(kv[1]))
			if idx >= 0 && idx < _spN
				return idx
			endif
		endif
		i += 1
	endwhile
	return -1
EndFunction

int Function CountIn(Form[] list)
	int total = 0
	int i = 0
	while i < _invN
		if list.Find(_invF[i]) >= 0
			total += _invC[i]
		endif
		i += 1
	endwhile
	return total
EndFunction

int Function CountForm(Form f)
	int i = _invF.Find(f)
	if i >= 0 && i < _invN
		return _invC[i]
	endif
	return 0
EndFunction

; Tira qty unidades da lista (do primeiro form que tiver), na memória e na fila do jogo.
int Function TakeFrom(Form[] list, int qty)
	int left = qty
	int i = 0
	while i < _invN && left > 0
		if list.Find(_invF[i]) >= 0 && _invC[i] > 0
			int take = _invC[i]
			if take > left
				take = left
			endif
			_invC[i] = _invC[i] - take
			QueueItem(_invF[i], -take)
			left -= take
		endif
		i += 1
	endwhile
	return qty - left
EndFunction

Function TakeForm(Form f, int qty)
	int i = _invF.Find(f)
	if i >= 0 && i < _invN
		_invC[i] = _invC[i] - qty
		if _invC[i] < 0
			_invC[i] = 0
		endif
	endif
	QueueItem(f, -qty)
EndFunction

; ---- co-save: teses e scrolls consumidos (lidos uma vez por sessão)
Function LoadStore()
	_thTag = Utility.CreateStringArray(256, "")
	_thMod = Utility.CreateIntArray(256, 0)
	_thCount = Utility.CreateIntArray(256, 0)
	_thN = 0
	int n = StorageUtil.StringListCount(None, "UM.Th.Keys")
	int i = 0
	while i < n && _thN < 256
		string k = StorageUtil.StringListGet(None, "UM.Th.Keys", i)
		string[] p = PapyrusUtil.StringSplit(k, "|")
		int c = StorageUtil.GetIntValue(None, "UM.Th." + k, 0)
		if p.Length == 2 && c > 0
			_thTag[_thN] = p[0]
			_thMod[_thN] = p[1] as int
			_thCount[_thN] = c
			_thN += 1
		endif
		i += 1
	endwhile
	_usName = Utility.CreateStringArray(128, "")
	_usCount = Utility.CreateIntArray(128, 0)
	_usGold = Utility.CreateIntArray(128, 0)
	_usSpell = Utility.CreateIntArray(128, -1)
	_usN = 0
	n = StorageUtil.StringListCount(None, "UM.ScUsed")
	i = 0
	while i < n && _usN < 128
		string nm = StorageUtil.StringListGet(None, "UM.ScUsed", i)
		if nm != ""
			_usName[_usN] = nm
			_usCount[_usN] = StorageUtil.GetIntValue(None, "UM.ScUsed." + nm, 1)
			_usGold[_usN] = StorageUtil.GetIntValue(None, "UM.ScGold." + nm, 0)
			_usSpell[_usN] = SpellForScroll(nm)
			_usN += 1
		endif
		i += 1
	endwhile
	_storeLoaded = true
EndFunction

Function SaveStore()
	if _thDirty
		StorageUtil.StringListClear(None, "UM.Th.Keys")
		int i = 0
		while i < _thN
			string k = _thTag[i] + "|" + _thMod[i]
			StorageUtil.SetIntValue(None, "UM.Th." + k, _thCount[i])
			if _thCount[i] > 0
				StorageUtil.StringListAdd(None, "UM.Th.Keys", k, false)
			endif
			i += 1
		endwhile
		_thDirty = false
	endif
	if _usDirty
		int u = 0
		while u < _usN
			StorageUtil.StringListAdd(None, "UM.ScUsed", _usName[u], false)
			StorageUtil.SetIntValue(None, "UM.ScUsed." + _usName[u], _usCount[u])
			StorageUtil.SetIntValue(None, "UM.ScGold." + _usName[u], _usGold[u])
			u += 1
		endwhile
		_usDirty = false
	endif
	if _burnDirty
		StorageUtil.SetFloatValue(None, "UM.Burnout", _burn)
		_burnDirty = false
	endif
EndFunction

int Function ThesisIndex(string tag, int m)
	int i = 0
	while i < _thN
		if _thMod[i] == m && _thTag[i] == tag
			return i
		endif
		i += 1
	endwhile
	return -1
EndFunction

; =====================================================================
; Utilidades das ações
; =====================================================================

float Function Rand01()
	if _rng <= 0
		_rng = 48271 + (Utility.GetCurrentRealTime() * 1000.0) as int
		if _rng <= 0
			_rng = 48271
		endif
	endif
	int hi = _rng / 127773
	int lo = _rng - hi * 127773
	_rng = 16807 * lo - 2836 * hi
	if _rng <= 0
		_rng += 2147483647
	endif
	return (_rng as float) / 2147483647.0
EndFunction

int Function RandInt(int n)
	int r = (Rand01() * n) as int
	if r >= n
		r = n - 1
	endif
	return r
EndFunction

Function QueueItem(Form f, int delta)
	if !f || delta == 0
		return
	endif
	if _opF.Length < 32
		_opF = new Form[32]
		_opD = new int[32]
		_opN = 0
	endif
	int i = _opF.Find(f)
	if i >= 0 && i < _opN
		_opD[i] = _opD[i] + delta
		return
	endif
	if _opN < 32
		_opF[_opN] = f
		_opD[_opN] = delta
		_opN += 1
	endif
EndFunction

Function QueueSkill(string av, float amount)
	if amount <= 0.0
		return
	endif
	if _skQ.Length < 8
		_skQ = new string[8]
		_skA = new float[8]
		_skN = 0
	endif
	int i = _skQ.Find(av)
	if i >= 0 && i < _skN
		_skA[i] = _skA[i] + amount
		return
	endif
	if _skN < 8
		_skQ[_skN] = av
		_skA[_skN] = amount
		_skN += 1
	endif
EndFunction

Function AddBurnout(float v)
	_burn += v
	_burnDirty = true
	if !_diseased && _burn >= _limit * 0.5
		_diseased = true
		_diseaseAdd = true
	endif
EndFunction

bool Function CanBurn(float v)
	return _burn + v <= _limit
EndFunction

; Knowledge (xp) nas tags do csv: uma chamada ao UM_Alchemy. Guarda as linhas K para o menu.
Function GiveKnowledge(string[] tags, int n, float xp)
	float[] vals = Alch().AddKnowledgeList(tags, n, xp)
	_kGiven = true
	if _kOut.Length < 64
		_kOut = new string[64]
		_kOutN = 0
	endif
	int i = 0
	while i < n && i < vals.Length && _kOutN < 64
		float v = vals[i]
		int lvl = v as int
		_kOut[_kOutN] = "K|" + tags[i] + "|" + lvl + "|" + (((v - lvl) * 100.0) as int)
		_kOutN += 1
		i += 1
	endwhile
EndFunction

string Function Fmt(float v)
	return ((v + 0.5) as int) as string
EndFunction

Function LogClear()
	_log = new string[24]
	_logN = 0
EndFunction

Function Log(string line)
	if _log.Length < 24
		_log = new string[24]
		_logN = 0
	endif
	if _logN < 24
		_log[_logN] = line
		_logN += 1
	endif
EndFunction

; =====================================================================
; Ações
; =====================================================================

; ARTIFACTS: XP numa escola aleatória + knowledge (4x) na escola e em 2 a 6 tags aleatórias.
Function StudyArtifact(string nm)
	LogClear()
	int xp = 0
	if nm == "Burned Book"
		if CountIn(_burnedForms) < 1
			Log("BAD|You no longer carry a Burned Book.")
			return
		endif
		TakeFrom(_burnedForms, 1)
		xp = 200
	elseif nm == "Cryptic Book"
		if CountForm(_cryptic) < 1
			Log("BAD|You no longer carry a Cryptic Book.")
			return
		endif
		TakeForm(_cryptic, 1)
		xp = 400
	else
		return
	endif
	int s = RandInt(5)
	QueueSkill(_schAV[s], xp as float)
	; sorteio sem repetição entre as tags que não são escolas
	int count = 2 + RandInt(5)
	int poolN = _allN - _schoolTagN
	string[] pool = Utility.CreateStringArray(poolN + 1, "")
	int i = 0
	while i < poolN
		pool[i] = _allTags[_schoolTagN + i]
		i += 1
	endwhile
	string[] tags = Utility.CreateStringArray(8, "")
	tags[0] = _schTag[s]
	int n = 1
	while n <= count && poolN > 0
		int r = RandInt(poolN)
		tags[n] = pool[r]
		pool[r] = pool[poolN - 1]
		poolN -= 1
		n += 1
	endwhile
	GiveKnowledge(tags, n, (xp * 4) as float)
	_sound = "UISpellLearned" ; o som de ler um tomo
	Log("TXT|" + nm + " studied.")
	Log("XP|" + _schTag[s] + "|" + xp)
	Log("KN|" + (xp * 4) + "|" + PapyrusUtil.StringJoin(PapyrusUtil.ResizeStringArray(tags, n, ""), ","))
	Log("LEARN")
EndFunction

; SCROLLS: XP na escola = 4 x valor do scroll; knowledge = 4 x esse XP em cada tag da magia.
Function ConsumeScroll(string nm)
	LogClear()
	int inv = -1
	int sc = -1
	int i = 0
	while i < _invN && inv < 0
		if _invC[i] > 0 && _invF[i] as Scroll
			int k = ScrollIndex(_invF[i])
			if k >= 0 && _scName[k] == nm
				inv = i
				sc = k
			endif
		endif
		i += 1
	endwhile
	if inv < 0
		Log("BAD|You no longer carry " + nm + ".")
		return
	endif
	int sp = _scSpell[sc]
	if sp < 0
		Log("BAD|This scroll's pattern matches nothing in your research.")
		return
	endif
	int gain = _scGold[sc] * 4
	TakeForm(_invF[inv], 1)
	_sound = "UISpellLearned"
	int s = SchoolIndex(_spSchool[sp])
	if s >= 0
		QueueSkill(_schAV[s], gain as float)
	endif
	string[] tags = PapyrusUtil.StringSplit(_spTags[sp], ",")
	GiveKnowledge(tags, tags.Length, (gain * 4) as float)
	; histórico
	if _usName.Length < 128
		LoadStore()
	endif
	int u = _usName.Find(nm)
	if u < 0 || u >= _usN
		if _usN < 128
			u = _usN
			_usName[u] = nm
			_usCount[u] = 0
			_usGold[u] = _scGold[sc]
			_usSpell[u] = sp
			_usN += 1
		endif
	endif
	if u >= 0 && u < _usN
		_usCount[u] = _usCount[u] + 1
		_usDirty = true
	endif
	Log("TXT|" + nm + " unraveled. The scroll crumbles to ash.")
	Log("XP|" + _spSchool[sp] + "|" + gain)
	Log("KN|" + (gain * 4) + "|" + _spTags[sp])
	Log("LEARN")
EndFunction

; SCROLLS: consome de uma vez todos os scrolls registrados do inventário (mesma regra do ConsumeScroll).
Function ConsumeAllScrolls()
	LogClear()
	string[] xpSch = new string[8]
	int[] xpAmt = new int[8]
	int xpN = 0
	string[] knTag = new string[32]
	int[] knAmt = new int[32]
	int knN = 0
	int total = 0
	int i = 0
	while i < _invN
		int qty = _invC[i]
		if qty > 0 && _invF[i] as Scroll
			int sc = ScrollIndex(_invF[i])
			int sp = -1
			if sc >= 0
				sp = _scSpell[sc]
			endif
			if sp >= 0
				string nm = _scName[sc]
				int gain = _scGold[sc] * 4 * qty
				TakeForm(_invF[i], qty)
				total += qty
				int s = SchoolIndex(_spSchool[sp])
				if s >= 0
					QueueSkill(_schAV[s], gain as float)
				endif
				int x = xpSch.Find(_spSchool[sp])
				if x < 0 || x >= xpN
					if xpN < 8
						x = xpN
						xpSch[x] = _spSchool[sp]
						xpAmt[x] = 0
						xpN += 1
					endif
				endif
				if x >= 0 && x < xpN
					xpAmt[x] = xpAmt[x] + gain
				endif
				string[] tags = PapyrusUtil.StringSplit(_spTags[sp], ",")
				GiveKnowledge(tags, tags.Length, (gain * 4) as float)
				int t = 0
				while t < tags.Length
					int k = knTag.Find(tags[t])
					if k < 0 || k >= knN
						if knN < 32
							k = knN
							knTag[k] = tags[t]
							knAmt[k] = 0
							knN += 1
						endif
					endif
					if k >= 0 && k < knN
						knAmt[k] = knAmt[k] + gain * 4
					endif
					t += 1
				endwhile
				; histórico
				if _usName.Length < 128
					LoadStore()
				endif
				int u = _usName.Find(nm)
				if u < 0 || u >= _usN
					if _usN < 128
						u = _usN
						_usName[u] = nm
						_usCount[u] = 0
						_usGold[u] = _scGold[sc]
						_usSpell[u] = sp
						_usN += 1
					endif
				endif
				if u >= 0 && u < _usN
					_usCount[u] = _usCount[u] + qty
					_usDirty = true
				endif
			endif
		endif
		i += 1
	endwhile
	if total == 0
		Log("BAD|You carry no scroll that matches your research.")
		return
	endif
	_sound = "UISpellLearned"
	if total == 1
		Log("TXT|1 scroll unraveled. It crumbles to ash.")
	else
		Log("TXT|" + total + " scrolls unraveled. They crumble to ash.")
	endif
	i = 0
	while i < xpN
		Log("XP|" + xpSch[i] + "|" + xpAmt[i])
		i += 1
	endwhile
	i = 0
	while i < knN
		Log("KN|" + knAmt[i] + "|" + knTag[i])
		i += 1
	endwhile
	Log("LEARN")
EndFunction

float Function HoursPow(int h)
	if h == 3
		return 5.196152
	elseif h == 6
		return 14.696938
	elseif h == 12
		return 41.569219
	elseif h == 24
		return 117.575507
	endif
	return Math.pow(h as float, 1.5)
EndFunction

; MAGIC EXPERIMENTS: XP = 3 x mod² x horas^1.5; knowledge = 4 x XP; burnout = mod x horas x 100 / nível.
Function Study(int sp, int hours)
	LogClear()
	if sp < 0 || sp >= _spN || _spKnown[sp] == 0
		Log("BAD|You have not learned this spell.")
		return
	endif
	if hours != 3 && hours != 6 && hours != 12 && hours != 24
		return
	endif
	int s = SchoolIndex(_spSchool[sp])
	if s < 0
		return
	endif
	int m = _spMod[sp]
	int lvl = _schLvl[s]
	if lvl < 1
		lvl = 1
	endif
	float cost = (m * hours * 100) as float / lvl
	if !CanBurn(cost)
		Log("BAD|Your mind cannot take that much study right now.")
		return
	endif
	float xp = 3.0 * m * m * HoursPow(hours)
	QueueSkill(_schAV[s], xp)
	string[] tags = PapyrusUtil.StringSplit(_spTags[sp], ",")
	GiveKnowledge(tags, tags.Length, xp * 4.0)
	bool was = _diseased
	AddBurnout(cost)
	_hoursQ += hours
	_hour += hours
	while _hour >= 24.0
		_hour -= 24.0
		_day += 1
	endwhile
	Log("TXT|You studied " + _spName[sp] + " for " + hours + " hours.")
	Log("XP|" + _spSchool[sp] + "|" + Fmt(xp))
	Log("KN|" + Fmt(xp * 4.0) + "|" + _spTags[sp])
	string burned = "0"
	if _diseased
		burned = "1"
	endif
	Log("BURN|" + Fmt(cost) + "|" + burned)
EndFunction

; WRITE THESIS: gasta papel = modificador, burnout = modificador x 10; o inkwell só precisa existir.
Function WriteThesis(string tag, string diff)
	LogClear()
	int m = DiffMod(diff)
	if m < 1 || _allTags.Find(tag) < 0
		return
	endif
	int paper = CountIn(_paperForms)
	if paper < m
		Log("BAD|You need " + m + " Roll(s) of Paper (you have " + paper + ").")
		return
	endif
	if CountIn(_inkForms) < 1
		Log("BAD|You need an Inkwell to write.")
		return
	endif
	float cost = (m * 10) as float
	if !CanBurn(cost)
		Log("BAD|Your mind cannot take that much study right now.")
		return
	endif
	TakeFrom(_paperForms, m)
	AddBurnout(cost)
	int i = ThesisIndex(tag, m)
	if i < 0 && _thN < 256
		i = _thN
		_thTag[i] = tag
		_thMod[i] = m
		_thCount[i] = 0
		_thN += 1
	endif
	if i >= 0
		_thCount[i] = _thCount[i] + 1
		_thDirty = true
	endif
	Log("THESIS|" + tag + "|" + DiffName(m))
	string s = ""
	if m > 1
		s = "s"
	endif
	Log("TXT|+" + (m * 10) + " burnout, -" + m + " Roll" + s + " of Paper")
EndFunction

; APPLY THESIS: dificuldade = a menor tese; chance = (escola/(mod*20)) x produto(knowledge/(mod*20)).
Function ApplyThesis(string spec)
	LogClear()
	string[] parts = PapyrusUtil.StringSplit(spec, ",")
	int n = parts.Length
	if n < 2
		Log("BAD|Combine at least two theses.")
		return
	endif
	string[] tags = Utility.CreateStringArray(n, "")
	int[] mods = Utility.CreateIntArray(n, 0)
	int[] tIdx = Utility.CreateIntArray(n, -1)
	int m = 5
	int school = -1
	int i = 0
	while i < n
		string[] kv = PapyrusUtil.StringSplit(parts[i], ":")
		if kv.Length != 2
			return
		endif
		tags[i] = kv[0]
		mods[i] = DiffMod(kv[1])
		tIdx[i] = ThesisIndex(tags[i], mods[i])
		if tIdx[i] < 0 || _thCount[tIdx[i]] < 1
			Log("BAD|You no longer have the thesis " + tags[i] + " (" + kv[1] + ").")
			return
		endif
		if mods[i] < m
			m = mods[i]
		endif
		if school < 0
			school = SchoolIndex(tags[i])
		endif
		i += 1
	endwhile
	if school < 0
		Log("BAD|A spell needs a thesis on its school.")
		return
	endif
	; a magia com exatamente essas tags e essa dificuldade
	int sp = -1
	int s = 0
	while s < _spN && sp < 0
		if _spMod[s] == m && _spTagN[s] == n && SameTags(_spTags[s], tags)
			sp = s
		endif
		s += 1
	endwhile
	if sp >= 0 && _spKnown[sp] == 1
		Log("GOLD|You already know " + _spName[sp] + ".")
		return
	endif
	if sp >= 0 && !_spForm[sp]
		Log("GOLD|This pattern answers to " + _spName[sp] + ", but it does not exist in your world.")
		Log("TXT|Your theses were preserved.")
		return
	endif
	; chance
	float denom = (m * 20) as float
	float chance = _schLvl[school] / denom
	float[] know = Alch().KnowValues(tags, n)
	i = 0
	while i < n
		chance *= (know[i] as int) / denom
		i += 1
	endwhile
	if chance > 1.0
		chance = 1.0
	endif
	; as teses usadas são gastas (sucesso ou falha)
	i = 0
	while i < n
		_thCount[tIdx[i]] = _thCount[tIdx[i]] - 1
		i += 1
	endwhile
	_thDirty = true
	float pct = chance * 100.0
	if sp >= 0 && Rand01() < chance
		_spKnown[sp] = 1
		_spLinesOk = false
		if _addSpells.Length < 8
			_addSpells = new Form[8]
			_addN = 0
		endif
		if _addN < 8
			_addSpells[_addN] = _spForm[sp]
			_addN += 1
		endif
		if _newKnown.Length < 16
			_newKnown = new int[16]
			_newKnownN = 0
		endif
		if _newKnownN < 16
			_newKnown[_newKnownN] = sp
			_newKnownN += 1
		endif
		_sound = "MAGMysticismSoulTrapCaptureSD" ; o som do soul trap
		Log("UNRAVEL|" + _spName[sp])
		Log("TXT|All theses used were consumed (chance was " + UM_Util.FormatF(pct) + "%).")
	else
		_sound = "MAGFailSD" ; o som de falta de magicka para lançar um feitiço
		Log("BAD|Your attempt to make sense of these papers has failed. You realize fatal mistakes in these theses.")
		Log("TXT|All theses used were discarded.")
	endif
EndFunction

bool Function SameTags(string csv, string[] tags)
	string[] st = PapyrusUtil.StringSplit(csv, ",")
	if st.Length != tags.Length
		return false
	endif
	int i = 0
	while i < st.Length
		if tags.Find(st[i]) < 0
			return false
		endif
		i += 1
	endwhile
	return true
EndFunction

; =====================================================================
; Aplica no jogo e grava (depois de responder ao menu). true = escolas mudaram.
; =====================================================================

bool Function Flush()
	SaveStore()
	if _kGiven
		_kGiven = false
		Alch().FlushPending() ; grava o knowledge que esta ação deu
	endif
	int i = 0
	while i < _opN
		Form f = _opF[i]
		int d = _opD[i]
		if f && d < 0
			_player.RemoveItem(f, -d, true)
		elseif f && d > 0
			_player.AddItem(f, d, true)
		endif
		_opF[i] = None
		_opD[i] = 0
		i += 1
	endwhile
	_opN = 0
	i = 0
	while i < _addN
		Spell sp = _addSpells[i] as Spell
		if sp
			_player.AddSpell(sp, true)
		endif
		_addSpells[i] = None
		i += 1
	endwhile
	if _addN > 0
		_spellCountSeen = -1
	endif
	_addN = 0
	if _diseaseAdd
		_diseaseAdd = false
		if _disease
			if _player.HasSpell(_disease) && _burnEffect && !_player.HasMagicEffect(_burnEffect)
				_player.RemoveSpell(_disease) ; sobra de uma cura: põe de novo para o efeito voltar
			endif
			if !_player.HasSpell(_disease)
				_player.AddSpell(_disease, false)
			endif
		endif
	endif
	if _hoursQ > 0.0 && _gameHour
		_gameHour.Mod(_hoursQ)
		_hoursQ = 0.0
	endif
	bool changed = false
	i = 0
	while i < _skN
		Game.AdvanceSkill(_skQ[i], _skA[i])
		int s = _schAV.Find(_skQ[i])
		if s >= 0
			RefreshSchool(s)
		endif
		_skQ[i] = ""
		changed = true
		i += 1
	endwhile
	_skN = 0
	return changed
EndFunction

bool Function HasPending()
	return _opN > 0 || _addN > 0 || _skN > 0 || _diseaseAdd || _hoursQ > 0.0 || _thDirty || _usDirty || _burnDirty || _kGiven
EndFunction

; =====================================================================
; Menu
; =====================================================================

; Perk FIRE 100 (Combustion). A DLL já fez a explosão (só visual) e o fogo no corpo (numArg = duração).
; Quando o fogo acaba, o corpo some e no mesmo instante aparece o corpo carbonizado vanilla (humanoides,
; com o inventário original) ou a pilha de cinzas (criaturas). Essenciais não chegam aqui.
; Sem Disable: refs com enable parent (guardas, cavalos de estábulo) recusam e são resetadas;
; o corpo fica invisível e afundado no chão.
Event OnUMCombusted(string eventName, string strArg, float numArg, Form sender)
	Actor a = sender as Actor
	if !a || a.IsDisabled()
		return
	endif
	float t0 = Utility.GetCurrentRealTime()
	Keyword npcKw = Game.GetFormFromFile(0x013794, "Skyrim.esm") as Keyword ; ActorTypeNPC
	bool humanoid = npcKw && a.HasKeyword(npcKw)
	ObjectReference corpse = None
	ObjectReference corpseDown = None
	ObjectReference corpseUp = None
	int pick = 0
	if humanoid
		; cria os dois corpos carbonizados já ligados, mas escondidos embaixo do chão: os modelos carregam
		; agora (sem travar na troca) e na troca fica o que combina com a pose do ragdoll.
		; TreasBurntCorpse04 = barriga para baixo, TreasBurntCorpse05 = barriga para cima
		; (01/02 sentados e 03 fetal ficam de fora)
		corpseDown = PrepCorpse(a, 0x042748)
		corpseUp = PrepCorpse(a, 0x042749)
	endif
	; espera as brasas do Atronach terminarem (ajustável no Config.json, float "combustionSwapDelay")
	float delay = JsonUtil.GetFloatValue("UnravelingMagic/Config.json", "combustionSwapDelay", 15.0)
	float wait = delay - (Utility.GetCurrentRealTime() - t0)
	if wait > 0.0
		Utility.Wait(wait)
	endif
	if !a.IsDead()
		if corpseDown
			corpseDown.Delete()
		endif
		if corpseUp
			corpseUp.Delete()
		endif
		return
	endif
	if humanoid
		; pose do ragdoll: frente do peito = (pélvis->cabeça) x (clavícula esq.->dir.); apontando para
		; cima = barriga para cima
		pick = 1
		if BellyUp(a)
			pick = 2
		endif
		if pick == 2 && corpseUp
			corpse = corpseUp
			if corpseDown
				corpseDown.Delete()
			endif
		else
			pick = 1
			corpse = corpseDown
			if corpseUp
				corpseUp.Delete()
			endif
		endif
		if !corpse
			return
		endif
		; onde o ragdoll caiu (a posição da ref fica onde o NPC estava em pé)
		float x = a.GetPositionX()
		float y = a.GetPositionY()
		float z = a.GetPositionZ()
		if NetImmerse.HasNode(a, "NPC Pelvis [Pelv]", false)
			x = NetImmerse.GetNodeWorldPositionX(a, "NPC Pelvis [Pelv]", false)
			y = NetImmerse.GetNodeWorldPositionY(a, "NPC Pelvis [Pelv]", false)
			z = NetImmerse.GetNodeWorldPositionZ(a, "NPC Pelvis [Pelv]", false) - 12.0
		endif
		; direção pélvis -> cabeça do ragdoll; o modelo tem a cabeça no +Y local (ângulo 0), mais a
		; correção por modelo (CorpseHeadOffset: 0 ou 180 se a cabeça do modelo estiver no -Y)
		float heading = a.GetAngleZ()
		if NetImmerse.HasNode(a, "NPC Head [Head]", false)
			float dx = NetImmerse.GetNodeWorldPositionX(a, "NPC Head [Head]", false) - x
			float dy = NetImmerse.GetNodeWorldPositionY(a, "NPC Head [Head]", false) - y
			if dx * dx + dy * dy > 1.0
				heading = HeadingOf(dx, dy)
			endif
		endif
		heading += CorpseHeadOffset(pick)
		float t1 = Utility.GetCurrentRealTime()
		corpse.SetAngle(0.0, 0.0, heading)
		corpse.SetPosition(x, y, z)
		a.SetAlpha(0.0, false)
		float t2 = Utility.GetCurrentRealTime()
		EffectShader fire = Game.GetFormFromFile(0x01B212, "Skyrim.esm") as EffectShader ; FireFXShader
		if fire
			fire.Play(corpse, -1.0) ; o corpo carbonizado continua queimando
		endif
		a.SetPosition(a.GetPositionX(), a.GetPositionY(), a.GetPositionZ() - 3000.0) ; fora de vista (vai no save)
		float t3 = Utility.GetCurrentRealTime()
		corpse.RemoveAllItems() ; de novo: o loot nivelado pode ser gerado só quando o contêiner liga
		a.RemoveAllItems(corpse, false, true) ; inventário original (inclui equipados e itens de quest)
		a.BlockActivation(true)
		float t4 = Utility.GetCurrentRealTime()
		Dbg("combustion: " + a.GetDisplayName() + " virou corpo carbonizado (corpse0" + (pick + 3) + ", ângulo " + (heading as int) + ") | troca " + (t2 - t1) + "s, fogo+afundar " + (t3 - t2) + "s, inventário " + (t4 - t3) + "s")
	else
		Activator ash = Game.GetFormFromFile(0x00001B, "Skyrim.esm") as Activator ; DefaultAshPile1
		if ash
			a.AttachAshPile(ash) ; a pilha abre o inventário da criatura
		endif
		a.SetAlpha(0.0, false)
		Utility.Wait(0.5)
		a.SetPosition(a.GetPositionX(), a.GetPositionY(), a.GetPositionZ() - 3000.0)
		Dbg("combustion: " + a.GetDisplayName() + " virou pilha de cinzas")
	endif
EndEvent

; Ângulo Z do Skyrim (graus, 0 = +Y/norte, horário) que aponta para (dx, dy). Papyrus não tem atan2.
float Function HeadingOf(float dx, float dy)
	float h
	if dy == 0.0
		if dx > 0.0
			h = 90.0
		else
			h = 270.0
		endif
		return h
	endif
	h = Math.atan(dx / dy)
	if dy < 0.0
		h += 180.0
	endif
	if h < 0.0
		h += 360.0
	endif
	return h
EndFunction

; Corpo carbonizado (contêiner vanilla) pronto e escondido 4000 abaixo do ator, sem o loot padrão.
ObjectReference Function PrepCorpse(Actor a, int formId)
	Form base = Game.GetFormFromFile(formId, "Skyrim.esm")
	if !base
		return None
	endif
	ObjectReference c = a.PlaceAtMe(base, 1, false, true)
	if c
		c.SetPosition(a.GetPositionX(), a.GetPositionY(), a.GetPositionZ() - 4000.0)
		c.Enable(false)
		c.RemoveAllItems()
		c.SetDisplayName(a.GetDisplayName())
	endif
	return c
EndFunction

; true se o ragdoll caiu de barriga para cima. Frente do peito f = u x r, com u = pélvis->cabeça e
; r = clavícula esquerda->direita (em pé olhando para +Y: u = +Z, r = +X, f = +Y). f.z > 0 = para cima.
bool Function BellyUp(Actor a)
	string pel = "NPC Pelvis [Pelv]"
	string hd = "NPC Head [Head]"
	string lc = "NPC L Clavicle [LClv]"
	string rc = "NPC R Clavicle [RClv]"
	if !NetImmerse.HasNode(a, pel, false) || !NetImmerse.HasNode(a, hd, false) || !NetImmerse.HasNode(a, lc, false) || !NetImmerse.HasNode(a, rc, false)
		return false
	endif
	float ux = NetImmerse.GetNodeWorldPositionX(a, hd, false) - NetImmerse.GetNodeWorldPositionX(a, pel, false)
	float uy = NetImmerse.GetNodeWorldPositionY(a, hd, false) - NetImmerse.GetNodeWorldPositionY(a, pel, false)
	float rx = NetImmerse.GetNodeWorldPositionX(a, rc, false) - NetImmerse.GetNodeWorldPositionX(a, lc, false)
	float ry = NetImmerse.GetNodeWorldPositionY(a, rc, false) - NetImmerse.GetNodeWorldPositionY(a, lc, false)
	return ux * ry - uy * rx > 0.0
EndFunction

; Correção do lado da cabeça de cada modelo deitado (1 = corpse04, 2 = corpse05).
; corpse05 (barriga para cima) tem a cabeça no -Y do modelo: visto no jogo com as pernas no lugar da cabeça.
float Function CorpseHeadOffset(int pick)
	if pick == 2
		return 180.0
	endif
	return 0.0
EndFunction

Function PrepareMenu()
	RegisterForModEvent("UM_Action", "OnUMAction")
EndFunction

Event OnUMAction(string eventName, string strArg, float numArg, Form sender)
	if strArg != "ready" && strArg != "close"
		string[] head = PapyrusUtil.StringSplit(strArg, "|")
		if head.Length < 2 || (head[0] != "m" && head[0] != "e")
			return
		endif
	endif
	Enqueue(strArg)
	float now = Utility.GetCurrentRealTime()
	float dt = now - _workStart
	if _working && dt >= 0.0 && dt < 10.0
		return
	endif
	_working = true
	_workStart = now
	while _queueN > 0
		ProcessMessage(Dequeue())
		if _queueN == 0 && HasPending()
			if Flush()
				PushState(false)
			endif
		endif
	endwhile
	_working = false
EndEvent

Function Enqueue(string msg)
	if _queue.Length < 16
		_queue = new string[16]
		_queueN = 0
	endif
	if msg == "ready" && _queue.Find("ready") >= 0 && _queue.Find("ready") < _queueN
		return
	endif
	if _queueN < 16
		_queue[_queueN] = msg
		_queueN += 1
	endif
EndFunction

string Function Dequeue()
	string msg = _queue[0]
	int i = 1
	while i < _queueN
		_queue[i - 1] = _queue[i]
		i += 1
	endwhile
	_queueN -= 1
	_queue[_queueN] = ""
	return msg
EndFunction

Function ProcessMessage(string msg)
	if msg == "ready"
		int waited = 0
		while _loading && waited < 600
			Utility.WaitMenuMode(0.1)
			waited += 1
		endwhile
		float t0 = Utility.GetCurrentRealTime()
		; o que ficou da última abertura vai na hora (as magias já montadas);
		; depois o estado atual do jogo chega como atualização
		bool cached = _prepared && _spN > 0
		if cached
			EnsureLoaded()
			PushState(true)
		endif
		float tA = Utility.GetCurrentRealTime()
		bool knownChanged = Prepare()
		PushState(!cached || knownChanged)
		Dbg("magic data: shown " + UM_Util.FormatF(tA - t0) + "s, updated " + UM_Util.FormatF(Utility.GetCurrentRealTime() - tA) + "s (cached=" + cached + ", spells=" + _spN + ", items=" + _invN + ")")
		float tE = Utility.GetCurrentRealTime()
		UM_Enchant.Push(new string[1], "", "")
		Dbg("enchanting data: " + UM_Util.FormatF(Utility.GetCurrentRealTime() - tE) + "s")
		return
	elseif msg == "close"
		Flush()
		return
	endif
	if StringUtil.GetNthChar(msg, 0) == "e"
		float tx = Utility.GetCurrentRealTime()
		UM_Enchant.Handle(PapyrusUtil.StringSplit(msg, "|"))
		Dbg("enchanting action '" + msg + "' answered in " + UM_Util.FormatF(Utility.GetCurrentRealTime() - tx) + "s")
		return
	endif
	if !_prepared
		Prepare()
	endif
	float t1 = Utility.GetCurrentRealTime()
	string[] p = PapyrusUtil.StringSplit(msg, "|")
	string cmd = ""
	if p.Length >= 2
		cmd = p[1]
	endif
	if cmd == "art" && p.Length >= 3
		StudyArtifact(p[2])
	elseif cmd == "scroll" && p.Length >= 3
		ConsumeScroll(p[2])
	elseif cmd == "scrollall"
		ConsumeAllScrolls()
	elseif cmd == "study" && p.Length >= 4
		Study(p[2] as int, p[3] as int)
	elseif cmd == "write" && p.Length >= 4
		WriteThesis(p[2], p[3])
	elseif cmd == "apply" && p.Length >= 3
		ApplyThesis(p[2])
	endif
	PushState(false)
	Dbg("magic action '" + msg + "' answered in " + UM_Util.FormatF(Utility.GetCurrentRealTime() - t1) + "s")
EndFunction

Function PushState(bool full)
	if !UI.IsMenuOpen("CustomMenu")
		return
	endif
	; cabeçalho: burnout, materiais, hora e escolas
	string[] head = new string[7]
	if full
		head[0] = "BEGIN"
	else
		head[0] = "BEGIN|DELTA"
	endif
	string dis = "0"
	if _diseased
		dis = "1"
	endif
	head[1] = "M|" + Fmt(_burn) + "|" + Fmt(_limit) + "|" + dis + "|" + UM_Knowledge.StartLevel() + "|" + CountIn(_paperForms) + "|" + CountIn(_inkForms) + "|" + _day + "|" + (_hour as int)
	int s = 0
	while s < 5
		head[2 + s] = "SC|" + _schTag[s] + "|" + _schLvl[s] + "|" + _schPct[s]
		s += 1
	endwhile
	; resto: magias recém-aprendidas, artefatos, scrolls, teses, knowledge, registro
	string[] lines = Utility.CreateStringArray(_newKnownN + _invN + _usN + _thN + _kOutN + _logN + 8, "")
	int n = 0
	if !full
		int k = 0
		while k < _newKnownN
			lines[n] = "SK|" + _newKnown[k]
			n += 1
			k += 1
		endwhile
	endif
	_newKnownN = 0
	; artefatos
	lines[n] = "A|Burned Book|" + CountIn(_burnedForms) + "|200"
	n += 1
	lines[n] = "A|Cryptic Book|" + CountForm(_cryptic) + "|400"
	n += 1
	; scrolls no inventário
	int v = 0
	while v < _invN
		if _invC[v] > 0 && _invF[v] as Scroll
			int sc = ScrollIndex(_invF[v])
			if sc >= 0
				lines[n] = "R|" + _scName[sc] + "|" + _invC[v] + "|" + _scGold[sc] + "|" + _scSpell[sc]
				n += 1
			endif
		endif
		v += 1
	endwhile
	int u = 0
	while u < _usN
		lines[n] = "U|" + _usName[u] + "|" + _usCount[u] + "|" + _usGold[u] + "|" + _usSpell[u]
		n += 1
		u += 1
	endwhile
	int t = 0
	while t < _thN
		if _thCount[t] > 0
			lines[n] = "T|" + _thTag[t] + "|" + DiffName(_thMod[t]) + "|" + _thCount[t]
			n += 1
		endif
		t += 1
	endwhile
	int q = 0
	while q < _kOutN
		lines[n] = _kOut[q]
		n += 1
		q += 1
	endwhile
	_kOutN = 0
	int l = 0
	while l < _logN
		lines[n] = "L|" + _log[l]
		n += 1
		l += 1
	endwhile
	_logN = 0
	if _sound != ""
		lines[n] = "P|" + _sound
		n += 1
		_sound = ""
	endif
	lines[n] = "END"
	n += 1
	string[] tail = PapyrusUtil.ResizeStringArray(lines, n, "")
	if full && _spN > 0
		if !_spLinesOk
			BuildSpellLines()
		endif
		head = PapyrusUtil.MergeStringArray(head, _spLines)
	endif
	PushLines(PapyrusUtil.MergeStringArray(head, tail))
EndFunction

; Linhas das magias registradas (nome, escola, dificuldade, tags, conhecida).
Function BuildSpellLines()
	_spLines = Utility.CreateStringArray(_spN, "")
	int i = 0
	while i < _spN
		_spLines[i] = "S|" + i + "|" + _spName[i] + "|" + _spSchool[i] + "|" + DiffName(_spMod[i]) + "|" + _spGroups[i] + "|" + _spKnown[i]
		i += 1
	endwhile
	_spLinesOk = true
EndFunction

; Envia em blocos de até 100 linhas (o menu junta tudo entre BEGIN e END).
Function PushLines(string[] lines)
	int total = lines.Length
	if total <= 100
		UI.InvokeStringA("CustomMenu", "_root.umMagic", lines)
		return
	endif
	int i = 0
	while i < total
		int last = i + 99
		if last > total - 1
			last = total - 1
		endif
		UI.InvokeStringA("CustomMenu", "_root.umMagic", PapyrusUtil.SliceStringArray(lines, i, last))
		i = last + 1
	endwhile
EndFunction
