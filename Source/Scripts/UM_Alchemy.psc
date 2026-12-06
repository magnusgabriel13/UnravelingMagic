Scriptname UM_Alchemy extends Quest
{Unraveling Magic - aba ALCHEMY (INGREDIENTS, ABSTRACTION, PRODUCTION) e ponte com o menu.
Fica no mesmo quest que UM_Main e UM_Registry.

DESEMPENHO (medido): com o menu aberto, cada chamada do Papyrus ao jogo (GetItemCount,
AddItem, AdvanceSkill...) ou a OUTRO script custa ~50 ms. Por isso este script:
  - recebe direto os eventos do menu (UM_Action) e processa uma mensagem por vez;
  - usa os arrays do UM_Registry por referência (AttachRegistry), sem chamá-lo;
  - pega o inventário do acompanhante UM_InvTracker numa chamada só (ou conta, se ele
    ainda não existir no save);
  - guarda em memória essências, Essence of Mystery, knowledge e descobertas, e só grava
    no co-save depois de responder ao menu (FlushPending), junto com itens e XP;
  - manda ao menu só o que mudou depois de cada ação ("BEGIN|DELTA").

O menu é o SWF próprio (Interface/unravelingmagic.swf).

ModEvents (desligados por padrão; ligue com "modEvents": 1 no Config.json):
  UM_IngredientAbstracted(string ingredientName, float quantity)
  UM_IngredientSynthesized(string ingredientName, float quantity)
  UM_SynthesisFailed(string essenceMaskAsText, float 0)}

Actor Property PlayerRef Auto
FormList Property AlembicList Auto
{Todos os alembics que liberam a aba.}
MiscObject[] Property EssenceItems Auto
{Itens de essência de versões antigas (só para converter saves antigos em moeda).}

int Property FID_Journal = 0xE00 AutoReadOnly
int Property FID_FirstEssence = 0xE01 AutoReadOnly
int Property FID_AlembicList = 0xE10 AutoReadOnly
string Property PluginName = "UnravelingMagic.esp" AutoReadOnly

; ---- dados do registro (os MESMOS arrays do UM_Registry)
string[] _rNames
Form[] _rForms
int[] _rEss
int[] _rMasks
string[] _rPrefix
int[] _rMask       ; descoberta: -2 = não lida, -1 = não estudado, >= 0 = máscara
string[] _rEssNames
string[] _rEssTags
string[] _rTagFlat
int[] _rTagStart
int[] _rTagCount
int _rCount = 0
int _rEssCount = 0

; ---- linhas "I|..." já montadas, em blocos de até 100 (o tamanho que o menu recebe por vez)
string[] _ic0
string[] _ic1
string[] _ic2
int[] _iPos               ; índice no registro -> posição na lista (-1 = não aparece)
bool _iCacheValid = false

; ---- acompanhante de inventário
UM_InvTracker _tracker
Form _journal
Form[] _gateForms
int _gateAlchN = 0        ; em _gateForms: [0, _gateAlchN) = journal + alembics; o resto é da aba MAGIC

; ---- registro da última ação
string[] _log
int _logN = 0
int _flashReg = -1
int _flashBits = 0
string _sound = ""    ; som que o menu toca com a próxima resposta (linha "P|nome")

; ---- inventário em cache
Form[] _invForms
int[] _invCounts
string[] _invNames
int[] _invReg
int _invCount = 0
int[] _invDirty
int _invDirtyN = 0
bool _invDirtyAll = false
bool _hasAlembicC = false
bool _hasJournalC = false
int _skillC = 0
int _skillPctC = 0
bool _cacheValid = false
bool _cacheExists = false

; ---- valor em gold de cada ingrediente (consultado uma vez por save)
Form[] _goldForms
int[] _goldVals
int _goldN = 0

; ---- memória gravada depois (FlushPending)
int[] _essCounts
string[] _essKeys
bool _essLoaded = false
bool _essDirty = false
int _mystery = 0
bool _mysteryLoaded = false
bool _mysteryDirty = false
string[] _kTags
float[] _kVals
bool[] _kChanged
int _kN = 0
bool _kLoaded = false
bool _kPending = false
bool _kMenuDirty = false
int _kRevSeen = -1
int _kStart = 15          ; nível inicial das tags (raça)
float[] _need             ; XP para sair de cada nível (curva L^1.95 das skills de magia)
int[] _menuDirty          ; ingredientes do registro que mudaram desde o último envio
int _menuDirtyN = 0
bool _menuDirtyAll = false
int[] _discSave           ; descobertas ainda não gravadas
int _discSaveN = 0
int _rng = 0

; ---- configuração em cache
int _essN = 0
float _cfgBase = 40.0
float _cfgMult = 0.5
float _cfgMin = 40.0
float _cfgMax = 90.0
float _cfgXpMult = 0.5
float _cfgPerTag = 1.0
float _cfgKnowMax = 100.0
int _cfgCost = 4
int _cfgListMode = 1
bool _cfgEvents = false
bool _debug = true
string[] _essSkillSpec

; ---- mudanças no jogo (FlushPending)
Form[] _opForms
int[] _opDelta
int _opN = 0
float _pendingXP = 0.0
string[] _skillQName
float[] _skillQAmt
int _skillQN = 0

; ---- fila de mensagens do menu
string[] _queue
int _queueN = 0
bool _working = false
float _workStart = 0.0

UM_Registry Function Reg()
	return (self as Quest) as UM_Registry
EndFunction

; =====================================================================
; Ligações
; =====================================================================

; Segundo form de um ingrediente registrado (o mesmo ingrediente em dois plugins): form -> índice.
Form[] _rAltF
int[] _rAltI
int _rAltN = 0

Function AttachAltForms(Form[] f, int[] idx, int n)
	_rAltF = f
	_rAltI = idx
	_rAltN = n
EndFunction

; Índice no registro de um form do jogo (form principal ou segundo form), sem chamar o jogo. -1 se não for registrado.
int Function RegIndexOf(Form f)
	int j = _rForms.Find(f)
	if j >= 0 && j < _rCount
		return j
	endif
	if _rAltN > 0
		int a = _rAltF.Find(f)
		if a >= 0 && a < _rAltN
			return _rAltI[a]
		endif
	endif
	return -1
EndFunction

Function AttachRegistry(string[] names, Form[] forms, int[] ess, int[] masks, string[] prefix, int[] discMask, string[] essNames, string[] essTags, string[] tagFlat, int[] tagStart, int[] tagCount, int count, int essCount)
	_rNames = names
	_rForms = forms
	_rEss = ess
	_rMasks = masks
	_rPrefix = prefix
	_rMask = discMask
	_rEssNames = essNames
	_rEssTags = essTags
	_rTagFlat = tagFlat
	_rTagStart = tagStart
	_rTagCount = tagCount
	if count != _rCount
		_iCacheValid = false
	endif
	_rCount = count
	_rEssCount = essCount
EndFunction

; Chamado pelo UM_Main quando o registro é recarregado (arrays novos).
Function InvalidateIngCache()
	_iCacheValid = false
EndFunction

string Function IngLine(int i)
	int m = MaskOf(i)
	if m >= 0
		return _rPrefix[i] + m + "|1"
	elseif _cfgListMode == 1 && _rForms[i]
		return _rPrefix[i] + "0|0"
	endif
	return ""
EndFunction

; Monta todas as linhas de ingrediente uma vez; depois só a linha que mudar é refeita.
Function BuildIngCache()
	_iPos = Utility.CreateIntArray(_rCount + 1, -1)
	string[] tmp = Utility.CreateStringArray(_rCount + 1, "")
	int total = 0
	int i = 0
	while i < _rCount
		string ln = IngLine(i)
		if ln != ""
			_iPos[i] = total
			tmp[total] = ln
			total += 1
		endif
		i += 1
	endwhile
	if total > 300
		_iCacheValid = false ; registro grande demais para 3 blocos: usa a montagem normal
		return
	endif
	_ic0 = SliceLines(tmp, 0, total)
	_ic1 = SliceLines(tmp, 100, total)
	_ic2 = SliceLines(tmp, 200, total)
	_iCacheValid = true
EndFunction

string[] Function SliceLines(string[] src, int start, int total)
	int n = total - start
	if n > 100
		n = 100
	endif
	if n <= 0
		string[] empty
		return empty
	endif
	string[] out = Utility.CreateStringArray(n, "")
	int j = 0
	while j < n
		out[j] = src[start + j]
		j += 1
	endwhile
	return out
EndFunction

Function UpdateIngCache(int idx)
	if !_iCacheValid || idx < 0 || idx >= _iPos.Length
		return
	endif
	int p = _iPos[idx]
	string ln = IngLine(idx)
	if p < 0
		if ln != ""
			_iCacheValid = false ; passou a aparecer: monta tudo de novo na próxima abertura
		endif
		return
	endif
	if p < 100
		_ic0[p] = ln
	elseif p < 200
		_ic1[p - 100] = ln
	else
		_ic2[p - 200] = ln
	endif
EndFunction

Function SetTracker(UM_InvTracker t)
	_tracker = t
EndFunction

bool Function HasTracker()
	return _tracker != None
EndFunction

UM_InvTracker Function GetTracker()
	return _tracker
EndFunction

Function RefreshTrackerGates()
	Form[] g = GateForms()
	if _tracker
		_tracker.SetGates(g)
	endif
EndFunction

; journal + alembics (o acompanhante também conta esses itens)
Form[] Function GateForms()
	if !_journal
		_journal = Game.GetFormFromFile(FID_Journal, PluginName)
	endif
	Form[] g = new Form[64]
	int n = 0
	if _journal
		g[n] = _journal
		n += 1
	endif
	if AlembicList
		int s = AlembicList.GetSize()
		int i = 0
		while i < s && n < 16
			g[n] = AlembicList.GetAt(i)
			n += 1
			i += 1
		endwhile
	endif
	_gateAlchN = n
	; papel, tinta e artefatos da aba MAGIC (o acompanhante conta esses também)
	Form[] mg = ((self as Quest) as UM_Magic).MagicGateForms()
	int m = 0
	while m < mg.Length && n < 64
		g[n] = mg[m]
		n += 1
		m += 1
	endwhile
	_gateForms = g
	return g
EndFunction

; Preenche as propriedades vazias com os FormIDs fixos do UnravelingMagic.esp.
Function ResolveForms(string plugin)
	if !PlayerRef
		PlayerRef = Game.GetPlayer()
	endif
	if !AlembicList
		AlembicList = Game.GetFormFromFile(FID_AlembicList, plugin) as FormList
	endif
	if !_journal
		_journal = Game.GetFormFromFile(FID_Journal, plugin)
	endif
	int ec = Reg().EssenceCount()
	if EssenceItems.Length < ec
		MiscObject[] items = new MiscObject[31]
		int e = 0
		while e < ec
			items[e] = Game.GetFormFromFile(FID_FirstEssence + e, plugin) as MiscObject
			e += 1
		endwhile
		EssenceItems = items
	endif
	LoadConfig()
EndFunction

Function LoadConfig()
	UM_Registry r = Reg()
	_essN = r.EssenceCount()
	_cfgBase = r.CfgFloat("extractBase", 40.0)
	_cfgMult = r.CfgFloat("extractSkillMult", 0.5)
	_cfgMin = r.CfgFloat("extractMin", 40.0)
	_cfgMax = r.CfgFloat("extractMax", 90.0)
	_cfgXpMult = r.CfgFloat("xpGoldMult", 0.5)
	_cfgPerTag = r.CfgFloat("knowledgePerTag", 1.0)
	_cfgKnowMax = 100.0
	BuildNeedTable()
	_cfgCost = r.CfgInt("mysteryExchangeCost", 4)
	_cfgListMode = r.CfgInt("ingredientsListMode", 1)
	_cfgEvents = r.CfgInt("modEvents", 0) != 0
	_debug = r.CfgInt("debugLog", 1) != 0
	_essKeys = Utility.CreateStringArray(31, "")
	_essSkillSpec = Utility.CreateStringArray(31, "")
	int e = 0
	while e < _essN && e < 31
		_essKeys[e] = "UM.Ess." + r.EssenceName(e)
		_essSkillSpec[e] = r.EssenceSkillXP(e)
		e += 1
	endwhile
EndFunction

Function EnsureConfig()
	if _essN == 0 || _essSkillSpec.Length == 0 || _essKeys.Length == 0
		LoadConfig()
	endif
EndFunction

Function EnsureAttached()
	if _rPrefix.Length == 0 || _rCount == 0
		Reg().AttachTo(self)
	endif
EndFunction

Function Dbg(string msg)
	if _debug
		MiscUtil.WriteToFile("Data/SKSE/Plugins/UnravelingMagic_debug.log", msg + "\n", true, true)
	endif
EndFunction

bool Function HasAlembic()
	return AlembicList && PlayerRef.GetItemCount(AlembicList) > 0
EndFunction

bool Function HasJournalNow()
	if !_journal
		_journal = Game.GetFormFromFile(FID_Journal, PluginName)
	endif
	return _journal && PlayerRef.GetItemCount(_journal) > 0
EndFunction

int Function SkillLevel()
	if _cacheValid
		return _skillC
	endif
	return PlayerRef.GetBaseActorValue("Alchemy") as int
EndFunction

float Function ExtractionChanceFor(int skill)
	return UM_Util.ClampF(_cfgBase + skill * _cfgMult, _cfgMin, _cfgMax)
EndFunction

float Function ExtractionChance()
	return ExtractionChanceFor(SkillLevel())
EndFunction

Function RefreshSkill()
	_skillC = PlayerRef.GetBaseActorValue("Alchemy") as int
	_skillPctC = SkillProgressPct(_skillC) as int
EndFunction

float Function SkillProgressPct(int lvl)
	ActorValueInfo avi = ActorValueInfo.GetActorValueInfoByName("Alchemy")
	if !avi
		return 0.0
	endif
	float need = avi.GetExperienceForLevel(lvl)
	if need <= 0.0
		return 0.0
	endif
	return UM_Util.ClampF(avi.GetSkillExperience() / need * 100.0, 0.0, 100.0)
EndFunction

; =====================================================================
; Memória: essências (moeda), Mystery, knowledge, descobertas
; =====================================================================

int Function EssenceHave(int e)
	EnsureEssences()
	if e < 0 || e >= _essCounts.Length
		return 0
	endif
	return _essCounts[e]
EndFunction

Function EnsureEssences()
	if !_essLoaded || _essCounts.Length < 31
		EnsureConfig()
		_essCounts = new int[31]
		int e = 0
		while e < _essN
			_essCounts[e] = StorageUtil.GetIntValue(None, _essKeys[e], 0)
			e += 1
		endwhile
		_essLoaded = true
		MigrateEssenceItems()
	endif
EndFunction

Function AddEssence(int e, int delta)
	EnsureEssences()
	if e < 0 || e >= _essCounts.Length
		return
	endif
	int c = _essCounts[e] + delta
	if c < 0
		c = 0
	endif
	_essCounts[e] = c
	_essDirty = true
EndFunction

; Versões anteriores davam as essências como itens: converte uma única vez em moeda.
Function MigrateEssenceItems()
	if StorageUtil.GetIntValue(None, "UM.EssMigrated", 0) == 1
		return
	endif
	int e = 0
	while e < _essN
		if e < EssenceItems.Length && EssenceItems[e]
			int c = PlayerRef.GetItemCount(EssenceItems[e])
			if c > 0
				PlayerRef.RemoveItem(EssenceItems[e], c, true)
				_essCounts[e] = _essCounts[e] + c
				_essDirty = true
			endif
		endif
		e += 1
	endwhile
	StorageUtil.SetIntValue(None, "UM.EssMigrated", 1)
EndFunction

Function EnsureMystery()
	if !_mysteryLoaded
		_mystery = StorageUtil.GetIntValue(None, "UM.Mystery", 0)
		_mysteryLoaded = true
	endif
EndFunction

; ---- KNOWLEDGE: cada tag é um nível de 10 a 100 que sobe com XP (mesma curva das skills).
; Guardado como nível + fração do caminho até o próximo (23.40 = nível 23, 40%).

Function BuildNeedTable()
	_need = new float[101]
	int l = 1
	while l <= 100
		_need[l] = Math.pow(l as float, 1.95)
		l += 1
	endwhile
	_need[0] = 1.0
EndFunction

float Function NeedXP(int lvl)
	if _need.Length < 101
		BuildNeedTable()
	endif
	if lvl < 1
		lvl = 1
	elseif lvl > 100
		lvl = 100
	endif
	return _need[lvl]
EndFunction

float Function ApplyKnowXP(float value, float xp)
	int lvl = value as int
	if lvl >= 100
		return 100.0
	endif
	float need = NeedXP(lvl)
	float have = (value - lvl) * need + xp
	while lvl < 100 && have >= need
		have -= need
		lvl += 1
		need = NeedXP(lvl)
	endwhile
	if lvl >= 100
		return 100.0
	endif
	return lvl + have / need
EndFunction

; Nível inicial pela raça (fora do menu, ao abrir): 10 marciais, 20 elfos e bretões, 15 outras.
Function PrepareKnowledge()
	if StorageUtil.HasIntValue(None, "UM.KnowStart")
		_kStart = StorageUtil.GetIntValue(None, "UM.KnowStart", 15)
		return
	endif
	int start = 15
	Race rc = PlayerRef.GetRace()
	string nm = ""
	if rc
		nm = rc.GetName()
	endif
	; 0.1.5: as raças do jogo base pelo FormID (o nome muda com a tradução); o nome fica para raças de outros mods
	int rid = 0
	if rc && Math.RightShift(rc.GetFormID(), 24) == 0
		rid = rc.GetFormID()
	endif
	if rid == 0x013743 || rid == 0x013749 || rid == 0x013742 || rid == 0x013741 || rid == 0x088840 || rid == 0x088884 || rid == 0x08883D || rid == 0x08883C
		start = 20 ; High Elf, Wood Elf, Dark Elf, Breton (e as versões vampiro)
	elseif rid == 0x013746 || rid == 0x013744 || rid == 0x013748 || rid == 0x013747 || rid == 0x013745 || rid == 0x013740 || rid == 0x088794 || rid == 0x088844 || rid == 0x088846 || rid == 0x0A82B9 || rid == 0x088845 || rid == 0x08883A
		start = 10 ; Nord, Imperial, Redguard, Orc, Khajiit, Argonian (e as versões vampiro)
	elseif nm == "High Elf" || nm == "Wood Elf" || nm == "Dark Elf" || nm == "Breton" || nm == "Altmer" || nm == "Bosmer" || nm == "Dunmer"
		start = 20
	elseif nm == "Nord" || nm == "Imperial" || nm == "Redguard" || nm == "Orc" || nm == "Khajiit" || nm == "Argonian"
		start = 10
	endif
	StorageUtil.SetIntValue(None, "UM.KnowStart", start)
	_kStart = start
	_kLoaded = false ; recarrega (e converte valores antigos) com o nível inicial certo
EndFunction

; Knowledge: recarrega só se algo fora deste script mudou (UM_Knowledge sobe "UM.KnowRev").
Function EnsureKnowledge()
	int rev = StorageUtil.GetIntValue(None, "UM.KnowRev", 0)
	if _kLoaded && _kTags.Length >= 128 && rev == _kRevSeen
		return
	endif
	_kStart = StorageUtil.GetIntValue(None, "UM.KnowStart", 15)
	_kTags = new string[128]
	_kVals = new float[128]
	_kChanged = new bool[128]
	_kN = 0
	bool migrate = StorageUtil.GetIntValue(None, "UM.KnowVer", 0) < 2
	int n = StorageUtil.StringListCount(None, "UM.Know.Tags")
	int i = 0
	while i < n && _kN < 128
		string tag = StorageUtil.StringListGet(None, "UM.Know.Tags", i)
		if tag != ""
			_kTags[_kN] = tag
			float v = StorageUtil.GetFloatValue(None, "UM.Know." + tag, _kStart as float)
			if migrate
				; versões antigas guardavam pontos (0-100): viram XP a partir do nível inicial
				v = ApplyKnowXP(_kStart as float, v)
				_kChanged[_kN] = true
				_kPending = true
			endif
			_kVals[_kN] = v
			_kN += 1
		endif
		i += 1
	endwhile
	if migrate
		StorageUtil.SetIntValue(None, "UM.KnowVer", 2)
	endif
	_kLoaded = true
	_kRevSeen = rev
	_kMenuDirty = true
EndFunction

; Soma xp na tag. Retorna o xp aplicado (0 se a tag já está no 100).
float Function AddKnowledge(string tag, float amount)
	if !_kLoaded || _kTags.Length < 128
		EnsureKnowledge()
	endif
	if amount <= 0.0
		return 0.0
	endif
	int i = _kTags.Find(tag)
	if i < 0 || i >= _kN
		if _kN >= 128
			return 0.0
		endif
		i = _kN
		_kTags[i] = tag
		_kVals[i] = _kStart as float
		_kN += 1
	endif
	float before = _kVals[i]
	float total = ApplyKnowXP(before, amount)
	if total <= before
		return 0.0
	endif
	_kVals[i] = total
	_kChanged[i] = true
	_kPending = true
	_kMenuDirty = true
	return amount
EndFunction

; Para o UM_Magic (uma chamada por ação): soma xp em cada tag e devolve os valores novos.
float[] Function AddKnowledgeList(string[] tags, int n, float xp)
	float[] out = Utility.CreateFloatArray(n, 0.0)
	int i = 0
	while i < n
		AddKnowledge(tags[i], xp)
		out[i] = KnowValue(tags[i])
		i += 1
	endwhile
	return out
EndFunction

float Function KnowValue(string tag)
	if !_kLoaded || _kTags.Length < 128
		EnsureKnowledge()
	endif
	int i = _kTags.Find(tag)
	if i >= 0 && i < _kN
		return _kVals[i]
	endif
	return _kStart as float
EndFunction

float[] Function KnowValues(string[] tags, int n)
	float[] out = Utility.CreateFloatArray(n, 0.0)
	int i = 0
	while i < n
		out[i] = KnowValue(tags[i])
		i += 1
	endwhile
	return out
EndFunction

string Function KnowLine(int q)
	float v = _kVals[q]
	int lvl = v as int
	return "K|" + _kTags[q] + "|" + lvl + "|" + (((v - lvl) * 100.0) as int)
EndFunction

int Function MaskOf(int idx)
	int m = _rMask[idx]
	if m == -2
		string discKey = "UM.Disc." + _rNames[idx]
		if StorageUtil.HasIntValue(None, discKey)
			m = StorageUtil.GetIntValue(None, discKey, 0)
		else
			m = -1
		endif
		_rMask[idx] = m
	endif
	return m
EndFunction

; Marca descobertas (bits 1,2,4,8). Retorna só os bits novos. bits = 0 só marca "estudado".
int Function DiscoverLocal(int idx, int bits)
	int old = MaskOf(idx)
	if old < 0
		old = 0
	endif
	int now = old
	int b = 1
	while b <= 8
		if (bits / b) % 2 == 1 && (old / b) % 2 == 0
			now += b
		endif
		b *= 2
	endwhile
	_rMask[idx] = now
	AddToList(idx, 1)
	AddToList(idx, 2)
	UpdateIngCache(idx)
	return now - old
EndFunction

; lista 1 = mudou para o menu; lista 2 = gravar no co-save
Function AddToList(int idx, int which)
	if which == 1
		if _menuDirty.Length < 32
			_menuDirty = new int[32]
			_menuDirtyN = 0
		endif
		int j = _menuDirty.Find(idx)
		if j >= 0 && j < _menuDirtyN
			return
		endif
		if _menuDirtyN >= 32
			_menuDirtyAll = true
			return
		endif
		_menuDirty[_menuDirtyN] = idx
		_menuDirtyN += 1
	else
		if _discSave.Length < 64
			_discSave = new int[64]
			_discSaveN = 0
		endif
		int k = _discSave.Find(idx)
		if k >= 0 && k < _discSaveN
			return
		endif
		if _discSaveN >= 64
			SaveDiscoveries()
		endif
		_discSave[_discSaveN] = idx
		_discSaveN += 1
	endif
EndFunction

Function SaveDiscoveries()
	int i = 0
	while i < _discSaveN
		int idx = _discSave[i]
		if idx >= 0 && idx < _rCount && _rMask[idx] >= 0
			StorageUtil.SetIntValue(None, "UM.Disc." + _rNames[idx], _rMask[idx])
		endif
		i += 1
	endwhile
	_discSaveN = 0
EndFunction

; ---- sorteio próprio (Park-Miller), sem chamar o jogo. Número em (0, 100]
float Function Rand100()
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
	return (_rng as float) / 21474836.47
EndFunction

int Function GoldOf(Form f)
	if _goldForms.Length < 256
		_goldForms = Utility.CreateFormArray(256, None)
		_goldVals = Utility.CreateIntArray(256, 0)
		_goldN = 0
	endif
	int i = _goldForms.Find(f)
	if i >= 0 && i < _goldN
		return _goldVals[i]
	endif
	int g = f.GetGoldValue()
	if _goldN < 256
		_goldForms[_goldN] = f
		_goldVals[_goldN] = g
		_goldN += 1
	endif
	return g
EndFunction

; =====================================================================
; Inventário
; =====================================================================

bool Function HasCache()
	return _cacheExists
EndFunction

Function InvalidateCache()
	_cacheValid = false
EndFunction

Function AllocInv(int cap)
	_invForms = Utility.CreateFormArray(cap, None)
	_invCounts = Utility.CreateIntArray(cap, 0)
	_invNames = Utility.CreateStringArray(cap, "")
	_invReg = Utility.CreateIntArray(cap, -1)
	_invCount = 0
EndFunction

; Lê o inventário: do acompanhante (uma chamada) ou, sem ele, contando item por item.
Function RefreshCache()
	FlushPending()
	EnsureConfig()
	EnsureAttached()
	if _gateForms.Length == 0
		GateForms()
	endif
	if _tracker && _tracker.IsReady()
		RefreshFromTracker()
	else
		RefreshByScan()
	endif
	ResolveInvNames()
	EnsureEssences()
	EnsureMystery()
	EnsureKnowledge()
	_invDirtyAll = true
	_cacheValid = true
	_cacheExists = true
EndFunction

Function RefreshFromTracker()
	Form[] fs = Utility.CreateFormArray(512, None)
	int[] cs = Utility.CreateIntArray(512, 0)
	int n = _tracker.Snapshot(fs, cs)
	AllocInv(n + 32)
	_hasJournalC = false
	_hasAlembicC = false
	int i = 0
	while i < n
		Form f = fs[i]
		if f as Ingredient
			_invForms[_invCount] = f
			_invCounts[_invCount] = cs[i]
			_invCount += 1
		elseif f == _journal
			_hasJournalC = true
		else
			int gi = _gateForms.Find(f)
			if gi >= 0 && gi < _gateAlchN
				_hasAlembicC = true
			endif
		endif
		i += 1
	endwhile
EndFunction

Function RefreshByScan()
	Form[] all = PlayerRef.GetContainerForms()
	AllocInv(all.Length + 32)
	int t = 0
	while t < all.Length
		Form f = all[t]
		if f as Ingredient && _invForms.Find(f) < 0
			_invForms[_invCount] = f
			_invCount += 1
		endif
		t += 1
	endwhile
	int v = 0
	while v < _invCount
		_invCounts[v] = PlayerRef.GetItemCount(_invForms[v])
		v += 1
	endwhile
	_hasJournalC = HasJournalNow()
	_hasAlembicC = HasAlembic()
EndFunction

; Nome e índice no registro: os registrados não chamam o jogo.
Function ResolveInvNames()
	int v = 0
	while v < _invCount
		Form f = _invForms[v]
		int j = RegIndexOf(f)
		if j >= 0
			_invReg[v] = j
			_invNames[v] = _rNames[j]
		else
			string nm = f.GetName()
			_invNames[v] = nm
			int k = -1
			if nm != ""
				k = _rNames.Find(nm)
			endif
			if k >= 0 && k < _rCount
				if !_rForms[k]
					_rForms[k] = f
					StorageUtil.SetFormValue(None, "UM.LearnedForm." + _rNames[k], f)
				endif
				_invReg[v] = k
			else
				_invReg[v] = -1
			endif
		endif
		v += 1
	endwhile
EndFunction

int Function CacheIndexOf(Form f)
	if !_cacheValid || !f
		return -1
	endif
	int i = _invForms.Find(f)
	if i >= _invCount
		return -1
	endif
	return i
EndFunction

Function MarkInvDirty(int i)
	if _invDirty.Length < 32
		_invDirty = new int[32]
		_invDirtyN = 0
	endif
	int j = _invDirty.Find(i)
	if j >= 0 && j < _invDirtyN
		return
	endif
	if _invDirtyN >= 32
		_invDirtyAll = true
		return
	endif
	_invDirty[_invDirtyN] = i
	_invDirtyN += 1
EndFunction

Function CacheAddIngredient(Form f, int delta, string knownName = "", int knownReg = -2)
	if !_cacheValid || !f
		return
	endif
	int i = CacheIndexOf(f)
	if i < 0
		if _invCount >= _invForms.Length
			_cacheValid = false
			return
		endif
		i = _invCount
		_invForms[i] = f
		_invReg[i] = knownReg
		if knownReg <= -2
			_invReg[i] = RegIndexOf(f)
		endif
		if knownName != ""
			_invNames[i] = knownName
		elseif _invReg[i] >= 0
			_invNames[i] = _rNames[_invReg[i]]
		else
			_invNames[i] = f.GetName()
		endif
		_invCounts[i] = 0
		_invCount += 1
	endif
	int c = _invCounts[i] + delta
	if c < 0
		c = 0
	endif
	_invCounts[i] = c
	MarkInvDirty(i)
EndFunction

; =====================================================================
; Mudanças no jogo e gravações (depois de responder ao menu)
; =====================================================================

Function QueueItem(Form f, int delta)
	if !f || delta == 0
		return
	endif
	if _opForms.Length < 64
		_opForms = new Form[64]
		_opDelta = new int[64]
		_opN = 0
	endif
	int i = _opForms.Find(f)
	if i >= 0 && i < _opN
		_opDelta[i] = _opDelta[i] + delta
		return
	endif
	if _opN >= 64
		FlushPending()
	endif
	_opForms[_opN] = f
	_opDelta[_opN] = delta
	_opN += 1
EndFunction

Function QueueSkillXP(string skillName, float amount)
	if skillName == "" || amount <= 0.0
		return
	endif
	if _skillQName.Length < 16
		_skillQName = new string[16]
		_skillQAmt = new float[16]
		_skillQN = 0
	endif
	int i = _skillQName.Find(skillName)
	if i >= 0 && i < _skillQN
		_skillQAmt[i] = _skillQAmt[i] + amount
		return
	endif
	if _skillQN < 16
		_skillQName[_skillQN] = skillName
		_skillQAmt[_skillQN] = amount
		_skillQN += 1
	endif
EndFunction

; "Destruction:5;Restoration:2.5" (XP por essência extraída)
Function QueueSkillSpec(string spec, int amount)
	string[] parts = PapyrusUtil.StringSplit(spec, ";")
	int i = 0
	while i < parts.Length
		string[] kv = PapyrusUtil.StringSplit(parts[i], ":")
		if kv.Length == 2
			QueueSkillXP(UM_Util.Trim(kv[0]), (UM_Util.Trim(kv[1]) as float) * amount)
		endif
		i += 1
	endwhile
EndFunction

bool Function HasPending()
	return _opN > 0 || _pendingXP > 0.0 || _skillQN > 0 || _kPending || _essDirty || _mysteryDirty || _discSaveN > 0
EndFunction

; Aplica no jogo e grava no co-save. Retorna true se a skill de Alchemy mudou.
bool Function FlushPending()
	if _essDirty
		int e = 0
		while e < _essN
			StorageUtil.SetIntValue(None, _essKeys[e], _essCounts[e])
			e += 1
		endwhile
		_essDirty = false
	endif
	if _mysteryDirty
		StorageUtil.SetIntValue(None, "UM.Mystery", _mystery)
		_mysteryDirty = false
	endif
	if _kPending
		int k = 0
		while k < _kN
			if _kChanged[k]
				StorageUtil.StringListAdd(None, "UM.Know.Tags", _kTags[k], false)
				StorageUtil.SetFloatValue(None, "UM.Know." + _kTags[k], _kVals[k])
				UM_Native.SetKnowledge(_kTags[k], _kVals[k] as int)
				_kChanged[k] = false
			endif
			k += 1
		endwhile
		_kPending = false
	endif
	if _discSaveN > 0
		SaveDiscoveries()
	endif
	int i = 0
	while i < _opN
		Form f = _opForms[i]
		int d = _opDelta[i]
		if f && d < 0
			PlayerRef.RemoveItem(f, -d, true)
		elseif f && d > 0
			PlayerRef.AddItem(f, d, true)
		endif
		_opForms[i] = None
		_opDelta[i] = 0
		i += 1
	endwhile
	_opN = 0
	int s = 0
	while s < _skillQN
		Game.AdvanceSkill(_skillQName[s], _skillQAmt[s])
		_skillQName[s] = ""
		s += 1
	endwhile
	_skillQN = 0
	bool skillChanged = false
	if _pendingXP > 0.0
		Game.AdvanceSkill("Alchemy", _pendingXP)
		_pendingXP = 0.0
		skillChanged = true
		RefreshSkill()
	endif
	return skillChanged
EndFunction

; =====================================================================
; Registro (log)
;   TXT|texto  GOOD|texto  BAD|texto  GOLD|texto
;   ESS|essIdx|n   DISC|i,j   CONS|i,j,k,l|qty   MYST|n   LEARN
; =====================================================================

Function LogClear()
	_log = new string[32]
	_logN = 0
	_flashReg = -1
	_flashBits = 0
EndFunction

Function Log(string line)
	if _logN < 32
		_log[_logN] = line
		_logN += 1
	endif
EndFunction

string Function EssName(int e)
	if e >= 0 && e < _rEssCount
		return _rEssNames[e]
	endif
	return "?"
EndFunction

; =====================================================================
; Ações (tudo em memória; FlushPending aplica no jogo depois)
; =====================================================================

; Desfaz qty unidades do ingrediente. Cada uma rola as 4 essências separadamente.
Function Abstract(Form ing, int qty)
	LogClear()
	if !ing || qty < 1
		return
	endif
	EnsureConfig()
	EnsureAttached()
	int ci = CacheIndexOf(ing)
	int have = 0
	int idx = -1
	string ingName = ""
	if ci >= 0
		have = _invCounts[ci]
		idx = _invReg[ci]
		ingName = _invNames[ci]
	else
		have = PlayerRef.GetItemCount(ing)
		idx = RegIndexOf(ing)
		if idx >= 0
			ingName = _rNames[idx]
		else
			ingName = ing.GetName()
		endif
	endif
	if qty > have
		qty = have
	endif
	if qty < 1
		return
	endif
	float chance = ExtractionChanceFor(SkillLevel())
	QueueItem(ing, -qty)
	if ci >= 0
		_invCounts[ci] = have - qty
		MarkInvDirty(ci)
	endif
	SendEvent("UM_IngredientAbstracted", ingName, qty as float)
	Log("TXT|" + ingName + " x" + qty + " abstracted at " + (chance as int) + "% per essence.")
	_sound = "UIAlchemyCreatePotion" ; o som de fazer uma poção no alchemy lab

	; ---- não registrado: só Essence of Mystery, sem XP
	if idx < 0
		EnsureMystery()
		int m = 0
		int roll = 0
		while roll < qty * 4
			if Rand100() < chance
				m += 1
			endif
			roll += 1
		endwhile
		if m > 0
			_mystery += m
			_mysteryDirty = true
		endif
		Log("MYST|" + m)
		if m == 0
			_sound = "MAGFailSD" ; nenhuma essência: o som de falta de magicka
		endif
		Log("TXT|Unregistered ingredients grant no experience.")
		return
	endif

	; ---- registrado: sorteios
	int[] gained = new int[31]
	int bits = 0
	int u = 0
	while u < qty
		int k = 0
		int bit = 1
		while k < 4
			if Rand100() < chance
				int e = _rEss[idx * 4 + k]
				gained[e] = gained[e] + 1
				if (bits / bit) % 2 == 0
					bits += bit
				endif
			endif
			bit *= 2
			k += 1
		endwhile
		u += 1
	endwhile
	int newBits = DiscoverLocal(idx, bits)
	_flashReg = idx
	_flashBits = newBits

	; ---- essências e knowledge
	float learned = 0.0
	int anySuccess = 0
	int e2 = 0
	while e2 < _essN
		int n = gained[e2]
		if n > 0
			anySuccess += n
			AddEssence(e2, n)
			int t = _rTagStart[e2]
			int tEnd = t + _rTagCount[e2]
			while t < tEnd
				learned += AddKnowledge(_rTagFlat[t], _cfgPerTag * n)
				t += 1
			endwhile
			if _essSkillSpec[e2] != ""
				QueueSkillSpec(_essSkillSpec[e2], n)
			endif
			Log("ESS|" + e2 + "|" + n)
		endif
		e2 += 1
	endwhile
	if anySuccess == 0
		Log("BAD|Every extraction failed. The essences slipped away.")
		_sound = "MAGFailSD" ; nenhuma essência: o som de falta de magicka
	endif

	if newBits > 0
		string d = ""
		int k2 = 0
		int b2 = 1
		while k2 < 4
			if (newBits / b2) % 2 == 1
				if d != ""
					d += ","
				endif
				d += _rEss[idx * 4 + k2]
			endif
			b2 *= 2
			k2 += 1
		endwhile
		Log("DISC|" + d)
	endif

	float xp = GoldOf(ing) * _cfgXpMult * qty
	if xp > 0.0
		_pendingXP += xp
		Log("TXT|Alchemy experience +" + UM_Util.FormatF(xp))
	endif
	if learned > 0.0
		Log("LEARN")
	endif
EndFunction

; Produz um ingrediente já totalmente abstraído (aba INGREDIENTS). qty < 0 = máximo.
Function ProduceKnown(int idx, int qty)
	LogClear()
	EnsureAttached()
	if idx < 0 || idx >= _rCount || MaskOf(idx) != 15
		return
	endif
	Form result = _rForms[idx]
	string nm = _rNames[idx]
	if !result
		Log("BAD|" + nm + " does not exist in your world.")
		return
	endif
	int can = 99999
	int k = 0
	while k < 4
		int have = EssenceHave(_rEss[idx * 4 + k])
		if have < can
			can = have
		endif
		k += 1
	endwhile
	if qty < 0 || qty > can
		qty = can
	endif
	if qty < 1
		Log("BAD|Missing essences to produce this ingredient.")
		return
	endif
	k = 0
	while k < 4
		AddEssence(_rEss[idx * 4 + k], -qty)
		k += 1
	endwhile
	QueueItem(result, qty)
	CacheAddIngredient(result, qty, nm, idx)
	SendEvent("UM_IngredientSynthesized", nm, qty as float)
	Log("GOOD|Produced: " + nm + " x" + qty)
	_sound = "UISkillsPerkSelect2D" ; o som de escolher uma perk
	Log("CONS|" + _rEss[idx * 4] + "," + _rEss[idx * 4 + 1] + "," + _rEss[idx * 4 + 2] + "," + _rEss[idx * 4 + 3] + "|" + qty)
EndFunction

; PRODUCTION: 4 essências diferentes -> 1 ingrediente. Receita certa = 100%. Errada = perde tudo.
Function Synthesize(int[] slots)
	LogClear()
	EnsureConfig()
	EnsureAttached()
	int mask = 0
	int k = 0
	while k < 4
		int e = slots[k]
		if e < 0 || e >= _essN
			Log("BAD|Fill all four slots with different essences first.")
			return
		endif
		if EssenceHave(e) < 1
			Log("BAD|You have no Essence of " + EssName(e) + " left.")
			return
		endif
		int bit = UM_Util.Pow2(e)
		if UM_Util.HasBit(mask, bit)
			Log("BAD|Each slot needs a different essence.")
			return
		endif
		mask += bit
		k += 1
	endwhile

	int idx = _rMasks.Find(mask)
	if idx >= _rCount
		idx = -1
	endif
	Form result = None
	string nm = ""
	if idx >= 0
		result = _rForms[idx]
		nm = _rNames[idx]
		if !result
			Log("GOLD|This pattern answers to " + nm + ", but it does not exist in your world.")
			Log("TXT|The essences were preserved.")
			return
		endif
	endif

	k = 0
	while k < 4
		AddEssence(slots[k], -1)
		k += 1
	endwhile

	if idx < 0
		SendEvent("UM_SynthesisFailed", mask as string, 0.0)
		Log("BAD|The essences refuse to bind and collapse into nothing.")
		Log("CONS|" + slots[0] + "," + slots[1] + "," + slots[2] + "," + slots[3] + "|1")
		return
	endif

	QueueItem(result, 1)
	CacheAddIngredient(result, 1, nm, idx)
	DiscoverLocal(idx, 15) ; fabricar revela as 4 essências
	SendEvent("UM_IngredientSynthesized", nm, 1.0)
	Log("GOOD|Synthesized: " + nm)
	_sound = "UISkillsPerkSelect2D"
	Log("DISC|" + _rEss[idx * 4] + "," + _rEss[idx * 4 + 1] + "," + _rEss[idx * 4 + 2] + "," + _rEss[idx * 4 + 3])
EndFunction

Function TransmuteMystery(int cost)
	LogClear()
	EnsureAttached()
	EnsureMystery()
	if _mystery < cost
		Log("BAD|You need " + cost + " Essence of Mystery (you have " + _mystery + ").")
		return
	endif
	int idx = -1
	int tries = 0
	while idx < 0 && tries < 64 && _rCount > 0
		int r = ((Rand100() / 100.0) * _rCount) as int
		if r >= _rCount
			r = _rCount - 1
		endif
		if _rForms[r]
			idx = r
		endif
		tries += 1
	endwhile
	if idx < 0
		Log("BAD|No registered ingredient exists in your world.")
		return
	endif
	_mystery -= cost
	_mysteryDirty = true
	Form f = _rForms[idx]
	string nm = _rNames[idx]
	QueueItem(f, 1)
	CacheAddIngredient(f, 1, nm, idx)
	Log("GOLD|The mystery takes shape: " + nm)
	_sound = "UISkillsPerkSelect2D"
EndFunction

; =====================================================================
; Menu novo (SWF): fila de mensagens e envio do estado
; =====================================================================

Function PrepareMenu()
	RegisterForModEvent("UM_Action", "OnUMAction")
EndFunction

; Fechar pela hotkey (o UM_Main já fechou o menu)
Function RequestClose()
	OnUMAction("UM_Action", "close", 0.0, None)
EndFunction

; Mensagens processadas UMA POR VEZ (duas montagens simultâneas misturavam os dados).
Event OnUMAction(string eventName, string strArg, float numArg, Form sender)
	string[] head = PapyrusUtil.StringSplit(strArg, "|")
	if head.Length >= 2 && (head[0] == "m" || head[0] == "e")
		; aba MAGIC: tratada pelo UM_Magic (mesmo evento, outra thread; ele soma o
		; knowledge pelo AddKnowledgeList e manda as tags que mudaram)
		return
	endif
	Enqueue(strArg)
	float now = Utility.GetCurrentRealTime()
	float dt = now - _workStart
	if _working && dt >= 0.0 && dt < 10.0
		return
	endif
	_working = true
	_workStart = now
	bool again = true
	while again
		while _queueN > 0
			ProcessMessage(Dequeue())
		endwhile
		; o menu já recebeu a resposta; agora as mudanças vão para o jogo e para o co-save
		if HasPending()
			if FlushPending()
				PushLines(BuildState(false)) ; atualiza a barra azul
			endif
		endif
		again = _queueN > 0
	endwhile
	_working = false
EndEvent

Function Enqueue(string msg)
	if _queue.Length < 32
		_queue = new string[32]
		_queueN = 0
	endif
	if msg == "ready"
		int i = 0
		while i < _queueN
			if _queue[i] == "ready"
				return
			endif
			i += 1
		endwhile
	endif
	if _queueN < 32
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
		float t0 = 0.0
		if _debug
			t0 = Utility.GetCurrentRealTime()
		endif
		Reg().AttachTo(self) ; garante os mesmos arrays do registro depois de carregar um save
		float tA = 0.0
		if _debug
			tA = Utility.GetCurrentRealTime()
		endif
		bool tracked = _tracker && _tracker.IsReady()
		if !tracked
			; sem o acompanhante: mostra na hora a lista anterior (journal/alembic conferidos antes)
			_hasJournalC = HasJournalNow()
			_hasAlembicC = HasAlembic()
			if _cacheExists
				PushFull()
			endif
		endif
		RefreshCache()
		float tB = 0.0
		if _debug
			tB = Utility.GetCurrentRealTime()
		endif
		PushFull()
		float tC = 0.0
		if _debug
			tC = Utility.GetCurrentRealTime()
		endif
		RefreshSkill()
		PushLines(BuildState(false)) ; barra azul e chance com a skill atual
		if _debug
			float tD = Utility.GetCurrentRealTime()
			Dbg("menu data: attach " + UM_Util.FormatF(tA - t0) + "s, inventory " + UM_Util.FormatF(tB - tA) + "s, send " + UM_Util.FormatF(tC - tB) + "s, skill " + UM_Util.FormatF(tD - tC) + "s (tracker=" + tracked + ", ingredients=" + _invCount + ")")
		endif
	elseif msg == "close"
		FlushPending()
		_cacheValid = false
		Utility.WaitMenuMode(0.2)
		if UI.IsMenuOpen("CustomMenu")
			UI.CloseCustomMenu()
		endif
	else
		float t1 = 0.0
		if _debug
			t1 = Utility.GetCurrentRealTime()
		endif
		HandleAction(msg)
		PushLines(BuildState(false))
		if _debug
			Dbg("action '" + msg + "' answered in " + UM_Util.FormatF(Utility.GetCurrentRealTime() - t1) + "s")
		endif
	endif
EndFunction

; "abstract|Nome|qty", "produce|regIdx|qty", "synth|a,b,c,d", "transmute"
Function HandleAction(string msg)
	string[] p = PapyrusUtil.StringSplit(msg, "|")
	string cmd = p[0]
	if cmd == "abstract" && p.Length >= 3
		; pelo NOME: o menu pode ter mostrado a lista anterior enquanto o inventário era lido
		int i = _invNames.Find(p[1])
		if i >= 0 && i < _invCount && _invForms[i] && _invCounts[i] > 0
			int qty = p[2] as int
			if qty < 0
				qty = _invCounts[i]
			endif
			Abstract(_invForms[i], qty)
		else
			LogClear()
			Log("BAD|You no longer carry " + p[1] + ".")
		endif
	elseif cmd == "produce" && p.Length >= 3
		ProduceKnown(p[1] as int, p[2] as int)
	elseif cmd == "synth" && p.Length >= 2
		string[] s = PapyrusUtil.StringSplit(p[1], ",")
		if s.Length == 4
			int[] slots = new int[4]
			slots[0] = s[0] as int
			slots[1] = s[1] as int
			slots[2] = s[2] as int
			slots[3] = s[3] as int
			Synthesize(slots)
		endif
	elseif cmd == "transmute"
		TransmuteMystery(_cfgCost)
	endif
EndFunction

; Envio completo (ao abrir): cabeçalho + blocos de ingredientes já prontos + inventário.
Function PushFull()
	if !UI.IsMenuOpen("CustomMenu")
		return
	endif
	EnsureAttached()
	if !_iCacheValid || _menuDirtyAll
		BuildIngCache()
	endif
	if !_iCacheValid
		PushLines(BuildState(true)) ; registro grande demais: montagem normal
		return
	endif
	_menuDirtyN = 0
	_menuDirtyAll = false
	string[] head = Utility.CreateStringArray(2 + _rEssCount, "")
	head[0] = "BEGIN"
	head[1] = HeaderLine()
	int e = 0
	while e < _rEssCount
		head[2 + e] = EssenceLine(e)
		e += 1
	endwhile
	UI.InvokeStringA("CustomMenu", "_root.umData", head)
	if _ic0.Length > 0
		UI.InvokeStringA("CustomMenu", "_root.umData", _ic0)
	endif
	if _ic1.Length > 0
		UI.InvokeStringA("CustomMenu", "_root.umData", _ic1)
	endif
	if _ic2.Length > 0
		UI.InvokeStringA("CustomMenu", "_root.umData", _ic2)
	endif
	; inventário, knowledge, registro e fim
	string[] tail = Utility.CreateStringArray(_invCount + _kN + _logN + 4, "")
	int n = 0
	int v = 0
	while v < _invCount
		if _invCounts[v] > 0
			tail[n] = "V|" + v + "|" + _invNames[v] + "|" + _invCounts[v] + "|" + _invReg[v]
			n += 1
		endif
		v += 1
	endwhile
	_invDirtyN = 0
	_invDirtyAll = false
	int q = 0
	while q < _kN
		tail[n] = KnowLine(q)
		n += 1
		q += 1
	endwhile
	_kMenuDirty = false
	int l = 0
	while l < _logN
		tail[n] = "L|" + _log[l]
		n += 1
		l += 1
	endwhile
	if _flashReg >= 0
		tail[n] = "F|" + _flashReg + "|" + _flashBits
		n += 1
	endif
	if _sound != ""
		tail[n] = "P|" + _sound
		n += 1
		_sound = ""
	endif
	tail[n] = "END"
	n += 1
	_logN = 0
	_flashReg = -1
	PushLines(PapyrusUtil.ResizeStringArray(tail, n, ""))
EndFunction

string Function HeaderLine()
	string hj = "0"
	if _hasJournalC
		hj = "1"
	endif
	string ha = "0"
	if _hasAlembicC
		ha = "1"
	endif
	return "H|" + _mystery + "|" + _skillC + "|" + _skillPctC + "|" + (ExtractionChanceFor(_skillC) as int) + "|" + hj + "|" + ha + "|" + (_cfgKnowMax as int) + "|" + _cfgCost + "|1"
EndFunction

string Function EssenceLine(int e)
	int have = 0
	if e < _essCounts.Length
		have = _essCounts[e]
	endif
	return "E|" + _rEssNames[e] + "|" + have + "|" + _rEssTags[e]
EndFunction

; Estado para o menu (formato no topo do UMMenu.as). Só memória, nenhuma chamada lenta.
;   full = true: tudo (ao abrir); false: só o que mudou ("BEGIN|DELTA").
string[] Function BuildState(bool full)
	EnsureAttached()
	string[] lines = Utility.CreateStringArray(40 + _rCount + _invCount + 128 + _logN, "")
	int n = 0
	if full
		lines[n] = "BEGIN"
	else
		lines[n] = "BEGIN|DELTA"
	endif
	n += 1
	string hj = "0"
	if _hasJournalC
		hj = "1"
	endif
	string ha = "0"
	if _hasAlembicC
		ha = "1"
	endif
	lines[n] = "H|" + _mystery + "|" + _skillC + "|" + _skillPctC + "|" + (ExtractionChanceFor(_skillC) as int) + "|" + hj + "|" + ha + "|" + (_cfgKnowMax as int) + "|" + _cfgCost + "|1"
	n += 1

	; essências
	int e = 0
	while e < _rEssCount
		int have = 0
		if e < _essCounts.Length
			have = _essCounts[e]
		endif
		lines[n] = "E|" + _rEssNames[e] + "|" + have + "|" + _rEssTags[e]
		n += 1
		e += 1
	endwhile

	; ingredientes do registro
	if full || _menuDirtyAll
		int i = 0
		while i < _rCount
			n = AppendIngLine(lines, n, i)
			i += 1
		endwhile
	else
		int d = 0
		while d < _menuDirtyN
			n = AppendIngLine(lines, n, _menuDirty[d])
			d += 1
		endwhile
	endif
	_menuDirtyN = 0
	_menuDirtyAll = false

	; inventário
	if full || _invDirtyAll
		int v = 0
		while v < _invCount
			if _invCounts[v] > 0
				lines[n] = "V|" + v + "|" + _invNames[v] + "|" + _invCounts[v] + "|" + _invReg[v]
				n += 1
			endif
			v += 1
		endwhile
		if !full
			lines[n] = "VALL" ; parcial com o inventário inteiro: o menu substitui a lista
			n += 1
		endif
	else
		int w = 0
		while w < _invDirtyN
			int vi = _invDirty[w]
			lines[n] = "V|" + vi + "|" + _invNames[vi] + "|" + _invCounts[vi] + "|" + _invReg[vi]
			n += 1
			w += 1
		endwhile
	endif
	_invDirtyN = 0
	_invDirtyAll = false

	; knowledge
	if full || _kMenuDirty
		int q = 0
		while q < _kN
			lines[n] = KnowLine(q)
			n += 1
			q += 1
		endwhile
		_kMenuDirty = false
	endif

	int l = 0
	while l < _logN
		lines[n] = "L|" + _log[l]
		n += 1
		l += 1
	endwhile
	if _flashReg >= 0
		lines[n] = "F|" + _flashReg + "|" + _flashBits
		n += 1
	endif
	if _sound != ""
		lines[n] = "P|" + _sound
		n += 1
		_sound = ""
	endif
	lines[n] = "END"
	n += 1
	_logN = 0
	_flashReg = -1
	return PapyrusUtil.ResizeStringArray(lines, n, "")
EndFunction

int Function AppendIngLine(string[] lines, int n, int i)
	int m = MaskOf(i)
	if m >= 0
		lines[n] = _rPrefix[i] + m + "|1"
		return n + 1
	elseif _cfgListMode == 1 && _rForms[i]
		lines[n] = _rPrefix[i] + "0|0"
		return n + 1
	endif
	return n
EndFunction

; Manda as linhas em blocos de até 100 (cada linha vira um argumento da função no menu).
Function PushLines(string[] lines)
	if !UI.IsMenuOpen("CustomMenu")
		return
	endif
	int total = lines.Length
	if total <= 100
		UI.InvokeStringA("CustomMenu", "_root.umData", lines)
		return
	endif
	int i = 0
	while i < total
		int n = total - i
		if n > 100
			n = 100
		endif
		string[] chunk = Utility.CreateStringArray(n, "")
		int j = 0
		while j < n
			chunk[j] = lines[i + j]
			j += 1
		endwhile
		UI.InvokeStringA("CustomMenu", "_root.umData", chunk)
		i += n
	endwhile
EndFunction

; =====================================================================

Function SendEvent(string evName, string strArg, float numArg)
	if !_cfgEvents
		return
	endif
	int h = ModEvent.Create(evName)
	if h
		ModEvent.PushString(h, strArg)
		ModEvent.PushFloat(h, numArg)
		ModEvent.Send(h)
	endif
EndFunction
