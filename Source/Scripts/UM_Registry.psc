Scriptname UM_Registry extends Quest
{Unraveling Magic - registro de essências e ingredientes.
Os dados vêm dos JSON em Data/SKSE/Plugins/StorageUtilData/UnravelingMagic/ e são
recarregados a cada load: editar os JSON e recarregar o save já aplica as mudanças.
O progresso do jogador (descobertas, Essence of Mystery) fica no co-save do StorageUtil,
indexado pelo NOME do ingrediente, para não quebrar se a ordem dos JSON mudar.}

string Property ConfigFile = "UnravelingMagic/Config.json" AutoReadOnly
string Property IngredientsFile = "UnravelingMagic/Ingredients.json" AutoReadOnly
string Property FormsFile = "UnravelingMagic/IngredientForms.json" AutoReadOnly

; ---- essências (ordem = ordem do array EssenceItems no UM_Alchemy)
string[] _essNames
string[] _essTags
string[] _essSkillXP
int _essCount

; ---- ingredientes registrados
string[] _names
Form[] _forms
int[] _ess      ; 4 por ingrediente: _ess[i * 4 + k]
int[] _masks    ; bitmask das 4 essências (para achar receitas na PRODUCTION)
string[] _ingPrefix ; "I|idx|Nome|e0,e1,e2,e3|" pré-montado para o menu
int[] _ingMask      ; descoberta em memória: -2 = ainda não lida, -1 = não estudado, >=0 = máscara
int[] _dirty        ; ingredientes que mudaram desde o último envio ao menu
int _dirtyN = 0
bool _dirtyAll = false
int _count

; ---- forms extras do mesmo ingrediente (ex.: Nightshade do Skyrim.esm e do CC): form -> índice
Form[] _altForms
int[] _altIdx
int _altN = 0

; ---- tags de cada essência já separadas (para o knowledge sem dividir texto a cada ação)
string[] _tagFlat
int[] _tagStart
int[] _tagCount

; ---- knowledge em memória (gravado no StorageUtil depois de responder ao menu)
string[] _kTags
float[] _kVals
bool[] _kChanged
int _kN = 0

; ---- sorteio próprio (Park-Miller): Utility.RandomFloat é uma chamada ao jogo, lenta com o menu aberto
int _rng = 0

; =====================================================================
; Carregamento
; =====================================================================

; "impressão digital" dos JSON no último Load, para detectar mudanças sem precisar de alias no jogador
int _fpEssences = -1
int _fpIngredients = -1
int _fpForms = -1

bool Function NeedsReload()
	if _count == 0 || _essCount == 0
		return true
	endif
	; saves de versões anteriores não têm as linhas pré-montadas do menu
	if _ingPrefix.Length < _count || _tagFlat.Length == 0 || _ingMask.Length < _count
		return true
	endif
	return _fpEssences != JsonUtil.StringListCount(ConfigFile, "essences") || _fpIngredients != JsonUtil.StringListCount(IngredientsFile, "ingredients") || _fpForms != JsonUtil.StringListCount(FormsFile, "forms")
EndFunction

Function Load()
	if _rng <= 0
		_rng = Utility.RandomInt(1, 2000000000)
	endif
	LoadEssences()
	LoadIngredients()
	MergeFormsFile()
	_fpEssences = JsonUtil.StringListCount(ConfigFile, "essences")
	_fpIngredients = JsonUtil.StringListCount(IngredientsFile, "ingredients")
	_fpForms = JsonUtil.StringListCount(FormsFile, "forms")
	Debug.Trace("[UM] Registry loaded: " + _essCount + " essences, " + _count + " ingredients, " + ResolvedCount() + " with a game form.")
EndFunction

; Entrega ao UM_Alchemy os MESMOS arrays (arrays do Papyrus são passados por referência).
; Assim as ações do menu leem e atualizam os dados sem chamar este script, o que custa caro
; com o menu aberto. Chamado depois de cada Load() e a cada abertura do menu.
Function AttachTo(UM_Alchemy alch)
	if alch
		alch.AttachRegistry(_names, _forms, _ess, _masks, _ingPrefix, _ingMask, _essNames, _essTags, _tagFlat, _tagStart, _tagCount, _count, _essCount)
		alch.AttachAltForms(_altForms, _altIdx, _altN)
	endif
EndFunction

; Config.json -> stringList "essences": "Nome|TAG,TAG|Skill:xp;Skill:xp"
Function LoadEssences()
	int n = JsonUtil.StringListCount(ConfigFile, "essences")
	_essNames = Utility.CreateStringArray(n, "")
	_essTags = Utility.CreateStringArray(n, "")
	_essSkillXP = Utility.CreateStringArray(n, "")
	_tagFlat = Utility.CreateStringArray(n * 8 + 1, "")
	_tagStart = Utility.CreateIntArray(n + 1, 0)
	_tagCount = Utility.CreateIntArray(n + 1, 0)
	int tf = 0
	_essCount = 0
	int i = 0
	while i < n
		string[] p = PapyrusUtil.StringSplit(JsonUtil.StringListGet(ConfigFile, "essences", i), "|")
		if p.Length >= 1
			string nm = UM_Util.Trim(p[0])
			if nm != "" && _essCount < 31
				_essNames[_essCount] = nm
				if p.Length >= 2
					_essTags[_essCount] = UM_Util.Trim(p[1])
				endif
				if p.Length >= 3
					_essSkillXP[_essCount] = UM_Util.Trim(p[2])
				endif
				_tagStart[_essCount] = tf
				string[] tg = PapyrusUtil.StringSplit(_essTags[_essCount], ",")
				int j = 0
				while j < tg.Length && j < 8
					string tt = UM_Util.Trim(tg[j])
					if tt != ""
						_tagFlat[tf] = tt
						tf += 1
					endif
					j += 1
				endwhile
				_tagCount[_essCount] = tf - _tagStart[_essCount]
				_essCount += 1
			endif
		endif
		i += 1
	endwhile
EndFunction

; Ingredients.json -> stringList "ingredients":
;   "Nome|Ess1,Ess2,Ess3,Ess4"                     (form vem do IngredientForms.json ou é aprendido em jogo)
;   "Nome|Ess1,Ess2,Ess3,Ess4|Plugin.esp|0x000801" (form explícito, para ingredientes de mods)
Function LoadIngredients()
	int total = JsonUtil.StringListCount(IngredientsFile, "ingredients")
	_names = Utility.CreateStringArray(total, "")
	_forms = Utility.CreateFormArray(total, None)
	_ess = Utility.CreateIntArray(total * 4, -1)
	_masks = Utility.CreateIntArray(total, 0)
	_ingPrefix = Utility.CreateStringArray(total, "")
	_ingMask = Utility.CreateIntArray(total, -2)
	_dirtyN = 0
	_count = 0
	int i = 0
	while i < total
		string line = JsonUtil.StringListGet(IngredientsFile, "ingredients", i)
		string[] p = PapyrusUtil.StringSplit(line, "|")
		bool ok = p.Length >= 2
		string nm = ""
		string[] e
		if ok
			nm = UM_Util.Trim(p[0])
			e = PapyrusUtil.StringSplit(p[1], ",")
			ok = nm != "" && e.Length == 4 && _names.Find(nm) < 0
		endif
		int mask = 0
		int k = 0
		while ok && k < 4
			int ei = EssenceIndex(e[k])
			int bit = Math.LeftShift(1, ei)
			if ei < 0 || Math.LogicalAnd(mask, bit) != 0
				ok = false
			else
				_ess[_count * 4 + k] = ei
				mask = Math.LogicalOr(mask, bit)
			endif
			k += 1
		endwhile
		if ok
			_names[_count] = nm
			_masks[_count] = mask
			_ingPrefix[_count] = "I|" + _count + "|" + nm + "|" + _ess[_count * 4] + "," + _ess[_count * 4 + 1] + "," + _ess[_count * 4 + 2] + "," + _ess[_count * 4 + 3] + "|"
			Form f = None
			if p.Length >= 4
				f = ResolveForm(p[2], p[3])
			endif
			if !f
				f = StorageUtil.GetFormValue(None, "UM.LearnedForm." + nm)
			endif
			_forms[_count] = f
			_count += 1
		elseif line != ""
			Debug.Trace("[UM] Ingredient line ignored (bad name, duplicate or invalid essences): " + line)
		endif
		i += 1
	endwhile
EndFunction

; IngredientForms.json -> stringList "forms": "Nome|Plugin|0xID" (pode repetir o nome: um form por linha).
; 0.1.5: o mod traz os IDs dos ingredientes do jogo base, DLCs e Creation Club. Assim o ingrediente é
; reconhecido pelo form, não pelo nome (o nome muda com a tradução do jogo ou com mods de organizar inventário).
Function MergeFormsFile()
	int n = JsonUtil.StringListCount(FormsFile, "forms")
	_altForms = Utility.CreateFormArray(n + 1, None)
	_altIdx = Utility.CreateIntArray(n + 1, -1)
	_altN = 0
	int i = 0
	while i < n
		string[] p = PapyrusUtil.StringSplit(JsonUtil.StringListGet(FormsFile, "forms", i), "|")
		if p.Length >= 3
			int idx = FindByName(p[0])
			if idx >= 0
				Form f = ResolveForm(p[1], p[2])
				if f
					if !_forms[idx]
						_forms[idx] = f
					elseif _forms[idx] != f && _forms.Find(f) < 0 && _altForms.Find(f) < 0
						_altForms[_altN] = f
						_altIdx[_altN] = idx
						_altN += 1
					endif
				endif
			endif
		endif
		i += 1
	endwhile
EndFunction

; Índice de um form que é um segundo form de um ingrediente registrado (ou -1).
int Function AltIndex(Form f)
	if _altN <= 0 || !f
		return -1
	endif
	int a = _altForms.Find(f)
	if a >= 0 && a < _altN
		return _altIdx[a]
	endif
	return -1
EndFunction

Form Function ResolveForm(string plugin, string hexId)
	plugin = UM_Util.Trim(plugin)
	int id = UM_Util.HexToInt(hexId)
	if plugin == "" || id <= 0 || !Game.IsPluginInstalled(plugin)
		return None
	endif
	return Game.GetFormFromFile(id, plugin)
EndFunction

; =====================================================================
; Config
; =====================================================================

int Function CfgInt(string keyName, int def = 0)
	return JsonUtil.GetIntValue(ConfigFile, keyName, def)
EndFunction

float Function CfgFloat(string keyName, float def = 0.0)
	return JsonUtil.GetFloatValue(ConfigFile, keyName, def)
EndFunction

; =====================================================================
; Essências
; =====================================================================

int Function EssenceCount()
	return _essCount
EndFunction

; Aceita "Frost" ou "Essence of Frost"
int Function EssenceIndex(string s)
	s = UM_Util.Trim(s)
	if StringUtil.Find(s, "Essence of ") == 0
		s = UM_Util.Trim(StringUtil.Substring(s, 11))
	endif
	if s == ""
		return -1
	endif
	int i = _essNames.Find(s)
	if i >= _essCount
		return -1
	endif
	return i
EndFunction

string Function EssenceName(int e)
	if e < 0 || e >= _essCount
		return "???"
	endif
	return _essNames[e]
EndFunction

string Function EssenceFullName(int e)
	return "Essence of " + EssenceName(e)
EndFunction

string Function EssenceTags(int e)
	return _essTags[e]
EndFunction

string Function EssenceSkillXP(int e)
	return _essSkillXP[e]
EndFunction

; =====================================================================
; Ingredientes
; =====================================================================

int Function IngredientCount()
	return _count
EndFunction

string Function IngredientName(int i)
	return _names[i]
EndFunction

Form Function IngredientForm(int i)
	return _forms[i]
EndFunction

; k = 0..3
int Function EssenceOf(int i, int k)
	return _ess[i * 4 + k]
EndFunction

int Function ResolvedCount()
	int n = 0
	int i = 0
	while i < _count
		if _forms[i]
			n += 1
		endif
		i += 1
	endwhile
	return n
EndFunction

int Function FindByName(string nm)
	nm = UM_Util.Trim(nm)
	if nm == ""
		return -1
	endif
	int i = _names.Find(nm)
	if i >= _count
		return -1
	endif
	return i
EndFunction

; Acha o ingrediente registrado correspondente a um item do jogo.
; Primeiro pelo form; se não achar, pelo nome (e aprende o form para a PRODUCTION).
int Function FindIndex(Form f)
	if !f
		return -1
	endif
	int i = _forms.Find(f)
	if i >= 0 && i < _count
		return i
	endif
	i = AltIndex(f)
	if i >= 0
		return i
	endif
	i = FindByName(f.GetName())
	if i >= 0 && !_forms[i]
		_forms[i] = f
		StorageUtil.SetFormValue(None, "UM.LearnedForm." + _names[i], f)
	endif
	return i
EndFunction

; Receita da PRODUCTION: bitmask das 4 essências -> ingrediente (ou -1)
int Function FindByMask(int mask)
	if mask == 0
		return -1
	endif
	int i = _masks.Find(mask)
	if i >= _count
		return -1
	endif
	return i
EndFunction

; Índice aleatório de um ingrediente que existe neste jogo (form resolvido), ou -1.
int Function RandomAvailableIndex()
	if _count == 0
		return -1
	endif
	int tries = 0
	while tries < 24
		int r = RandIndex(_count)
		if _forms[r]
			return r
		endif
		tries += 1
	endwhile
	int start = RandIndex(_count)
	int j = 0
	while j < _count
		int idx = (start + j) % _count
		if _forms[idx]
			return idx
		endif
		j += 1
	endwhile
	return -1
EndFunction

; =====================================================================
; Descobertas (progresso salvo por nome)
; bit k ligado = essência k (0..3) do ingrediente já descoberta
; =====================================================================

string Function DiscKey(int i)
	return "UM.Disc." + _names[i]
EndFunction

bool Function IsStudied(int i)
	return StorageUtil.HasIntValue(None, DiscKey(i))
EndFunction

int Function DiscoveryMask(int i)
	return StorageUtil.GetIntValue(None, DiscKey(i), 0)
EndFunction

int Function KnownEssenceCount(int i)
	return UM_Util.CountBits(DiscoveryMask(i))
EndFunction

; Marca slots como descobertos. Retorna só os bits que eram novos.
; Chamar com bits = 0 apenas marca o ingrediente como "estudado".
int Function Discover(int i, int bits)
	int old = DiscoveryMask(i)
	int now = old
	int b = 1
	while b <= 8
		if UM_Util.HasBit(bits, b) && !UM_Util.HasBit(old, b)
			now += b
		endif
		b *= 2
	endwhile
	StorageUtil.SetIntValue(None, DiscKey(i), now)
	_ingMask[i] = now
	MarkDirty(i)
	return now - old
EndFunction

; ---- situação dos ingredientes em memória (cada consulta ao StorageUtil custa caro)

int Function MaskCached(int i)
	int m = _ingMask[i]
	if m == -2
		string discKey = "UM.Disc." + _names[i]
		if StorageUtil.HasIntValue(None, discKey)
			m = StorageUtil.GetIntValue(None, discKey, 0)
		else
			m = -1
		endif
		_ingMask[i] = m
	endif
	return m
EndFunction

Function MarkDirty(int i)
	if _dirty.Length < 32
		_dirty = new int[32]
		_dirtyN = 0
	endif
	int j = _dirty.Find(i)
	if j >= 0 && j < _dirtyN
		return
	endif
	if _dirtyN >= 32
		_dirtyAll = true
		return
	endif
	_dirty[_dirtyN] = i
	_dirtyN += 1
EndFunction

int Function AppendIngredientLine(string[] lines, int n, int i, int mode)
	int m = MaskCached(i)
	if m >= 0
		lines[n] = _ingPrefix[i] + m + "|1"
		return n + 1
	elseif mode == 1 && _forms[i]
		lines[n] = _ingPrefix[i] + "0|0"
		return n + 1
	endif
	return n
EndFunction

; Essências do ingrediente em out4[0..3]; retorna a máscara de descoberta (-1 se inválido).
int Function IngredientInfo(int idx, int[] out4)
	if idx < 0 || idx >= _count
		return -1
	endif
	out4[0] = _ess[idx * 4]
	out4[1] = _ess[idx * 4 + 1]
	out4[2] = _ess[idx * 4 + 2]
	out4[3] = _ess[idx * 4 + 3]
	return StorageUtil.GetIntValue(None, "UM.Disc." + _names[idx], 0)
EndFunction

; =====================================================================
; Abstração (tudo numa chamada só: sorteios, descobertas e knowledge)
; =====================================================================

; Número em (0, 100]
float Function Rand100()
	if _rng <= 0
		_rng = 12345
	endif
	int hi = _rng / 127773
	int lo = _rng - hi * 127773
	_rng = 16807 * lo - 2836 * hi
	if _rng <= 0
		_rng += 2147483647
	endif
	return (_rng as float) / 21474836.47
EndFunction

int Function RandIndex(int n)
	int r = ((Rand100() / 100.0) * n) as int
	if r >= n
		r = n - 1
	endif
	if r < 0
		r = 0
	endif
	return r
EndFunction

; Rola qty unidades do ingrediente idx. Preenche gained[essência] e disc[slot] (essência
; recém-descoberta ou -1), salva as descobertas e soma o knowledge das tags.
; Retorna os bits recém-descobertos + 16 se algum knowledge realmente subiu.
int Function AbstractRoll(int idx, int qty, float chance, int[] gained, int[] disc, float perTag, float cap)
	if idx < 0 || idx >= _count
		return 0
	endif
	int bits = 0
	int u = 0
	while u < qty
		int k = 0
		int bit = 1
		while k < 4
			if Rand100() < chance
				int e = _ess[idx * 4 + k]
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

	string discKey = "UM.Disc." + _names[idx]
	int old = StorageUtil.GetIntValue(None, discKey, 0)
	int newBits = 0
	int k2 = 0
	int b2 = 1
	while k2 < 4
		disc[k2] = -1
		if (bits / b2) % 2 == 1 && (old / b2) % 2 == 0
			newBits += b2
			disc[k2] = _ess[idx * 4 + k2]
		endif
		b2 *= 2
		k2 += 1
	endwhile
	StorageUtil.SetIntValue(None, discKey, old + newBits)
	_ingMask[idx] = old + newBits
	MarkDirty(idx)

	float learned = 0.0
	int e2 = 0
	while e2 < _essCount
		if gained[e2] > 0
			float amount = perTag * gained[e2]
			int t = _tagStart[e2]
			int tEnd = t + _tagCount[e2]
			while t < tEnd
				learned += AddKnowledge(_tagFlat[t], amount, cap)
				t += 1
			endwhile
		endif
		e2 += 1
	endwhile
	if learned > 0.0
		return newBits + 16
	endif
	return newBits
EndFunction

; Ingrediente não registrado: cada rolagem pode virar Essence of Mystery. Retorna quantas.
int Function MysteryRoll(int qty, float chance)
	int m = 0
	int i = 0
	while i < qty * 4
		if Rand100() < chance
			m += 1
		endif
		i += 1
	endwhile
	if m > 0
		AddMystery(m)
	endif
	return m
EndFunction

; =====================================================================
; Knowledge em memória
; =====================================================================

; Lê do StorageUtil (uma vez por abertura do menu, por trás).
Function LoadKnowledge()
	_kTags = new string[64]
	_kVals = new float[64]
	_kChanged = new bool[64]
	_kN = 0
	int n = StorageUtil.StringListCount(None, "UM.Know.Tags")
	int i = 0
	while i < n && _kN < 64
		string tag = StorageUtil.StringListGet(None, "UM.Know.Tags", i)
		if tag != ""
			_kTags[_kN] = tag
			_kVals[_kN] = StorageUtil.GetFloatValue(None, "UM.Know." + tag, 0.0)
			_kN += 1
		endif
		i += 1
	endwhile
EndFunction

float Function AddKnowledge(string tag, float amount, float cap)
	if _kTags.Length < 64
		LoadKnowledge()
	endif
	int i = _kTags.Find(tag)
	if i < 0 || i >= _kN
		if _kN >= 64
			return UM_Knowledge.AddFast(tag, amount, cap) ; sem espaço: grava direto
		endif
		i = _kN
		_kTags[i] = tag
		_kVals[i] = 0.0
		_kN += 1
	endif
	float before = _kVals[i]
	float total = before + amount
	if cap > 0.0 && total > cap
		total = cap
	endif
	if total <= before
		return 0.0
	endif
	_kVals[i] = total
	_kChanged[i] = true
	return total - before
EndFunction

; Grava no StorageUtil o que mudou (chamado depois de responder ao menu).
Function FlushKnowledge()
	int i = 0
	while i < _kN
		if _kChanged[i]
			StorageUtil.StringListAdd(None, "UM.Know.Tags", _kTags[i], false)
			StorageUtil.SetFloatValue(None, "UM.Know." + _kTags[i], _kVals[i])
			UM_Native.SetKnowledge(_kTags[i], _kVals[i] as int) ; perks da DLL
			_kChanged[i] = false
		endif
		i += 1
	endwhile
EndFunction

int Function KnowledgeCount()
	if _kTags.Length < 64
		LoadKnowledge()
	endif
	return _kN
EndFunction

int Function AppendKnowledgeLines(string[] lines, int n)
	int i = 0
	while i < _kN
		lines[n] = "K|" + _kTags[i] + "|" + (_kVals[i] as int)
		n += 1
		i += 1
	endwhile
	return n
EndFunction

; Busca em lote para a leitura do inventário: índice no registro e nome de cada form.
; Ingredientes registrados não precisam de nenhuma chamada ao jogo.
Function FindIndexBatch(Form[] forms, int count, int[] outReg, string[] outNames)
	int i = 0
	while i < count
		Form f = forms[i]
		int j = _forms.Find(f)
		if j < 0 || j >= _count
			j = AltIndex(f)
		endif
		if j >= 0 && j < _count
			outReg[i] = j
			outNames[i] = _names[j]
		else
			string nm = f.GetName()
			outNames[i] = nm
			int k = FindByName(nm)
			if k >= 0 && !_forms[k]
				_forms[k] = f
				StorageUtil.SetFormValue(None, "UM.LearnedForm." + _names[k], f)
			endif
			outReg[i] = k
		endif
		i += 1
	endwhile
EndFunction

; Linhas "E|..." do menu (quantidades vêm do cache do UM_Alchemy).
int Function AppendEssenceLines(string[] lines, int n, int[] counts)
	int e = 0
	while e < _essCount
		int have = 0
		if e < counts.Length
			have = counts[e]
		endif
		lines[n] = "E|" + _essNames[e] + "|" + have + "|" + _essTags[e]
		n += 1
		e += 1
	endwhile
	return n
EndFunction

; Escreve as linhas "I|..." do menu direto em lines (a partir de n) e retorna o novo n.
; dirtyOnly = só os ingredientes que mudaram desde o último envio (envio parcial).
; mode 0 = só estudados; mode 1 = estudados + todos os que existem no jogo.
int Function AppendIngredientLines(string[] lines, int n, int mode, bool dirtyOnly = false)
	if dirtyOnly && !_dirtyAll
		int d = 0
		while d < _dirtyN
			n = AppendIngredientLine(lines, n, _dirty[d], mode)
			d += 1
		endwhile
	else
		int i = 0
		while i < _count
			n = AppendIngredientLine(lines, n, i, mode)
			i += 1
		endwhile
	endif
	_dirtyN = 0
	_dirtyAll = false
	return n
EndFunction

; "Abecean Longfin - Frost, UNKNOWN, Death, UNKNOWN"
string Function Describe(int i)
	int mask = DiscoveryMask(i)
	string s = _names[i] + " - "
	int k = 0
	while k < 4
		if k > 0
			s += ", "
		endif
		if UM_Util.HasBit(mask, UM_Util.Pow2(k))
			s += EssenceName(_ess[i * 4 + k])
		else
			s += "UNKNOWN"
		endif
		k += 1
	endwhile
	return s
EndFunction

; =====================================================================
; Essence of Mystery (moeda, não é item)
; =====================================================================

int Function GetMystery()
	return StorageUtil.GetIntValue(None, "UM.Mystery", 0)
EndFunction

int Function AddMystery(int amount)
	return StorageUtil.AdjustIntValue(None, "UM.Mystery", amount)
EndFunction
