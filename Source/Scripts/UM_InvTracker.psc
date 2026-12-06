Scriptname UM_InvTracker extends ActiveMagicEffect
{Unraveling Magic - acompanha o inventário do jogador pelos eventos do jogo.

Fica num efeito constante e invisível (habilidade UM_TrackerAbility) no jogador.
Cada vez que um ingrediente, um scroll, o research journal, um alembic, papel, tinta ou um
artefato (Burned Book, Cryptic Book) entra ou sai do inventário,
a contagem é atualizada aqui. Assim o menu não precisa contar item por item ao abrir
(cada contagem custa ~50 ms com o menu aberto): ele pega tudo numa chamada (Snapshot).

Os eventos acontecem durante o jogo normal, onde custam quase nada. A cada save carregado
o inventário é recontado por trás, para corrigir qualquer diferença.}

int Property FID_MainQuest = 0xE20 AutoReadOnly
string Property PluginName = "UnravelingMagic.esp" AutoReadOnly

Actor _owner
Form[] _forms      ; itens acompanhados (ingredientes + journal + alembics)
int[] _counts
int _n = 0
Form[] _gates      ; journal + alembics (não são ingredientes, mas o menu precisa saber deles)
bool _ready = false

Event OnEffectStart(Actor akTarget, Actor akCaster)
	_owner = akTarget
	Setup()
	RegisterForSingleUpdate(2.0) ; contagem inicial, por trás
EndEvent

Event OnPlayerLoadGame()
	Setup()
	; as linhas de ingrediente pré-montadas ficam no save: refaz na próxima abertura do menu,
	; para nunca mostrar linhas de outra versão do mod
	UM_Alchemy alch = Game.GetFormFromFile(FID_MainQuest, PluginName) as UM_Alchemy
	if alch
		alch.InvalidateIngCache()
	endif
	; chances de loot do Config.json (não ficam no save) e papel/tinta dos vendedores (ESP novo)
	UM_Magic mag = Game.GetFormFromFile(FID_MainQuest, PluginName) as UM_Magic
	if mag
		mag.GameLoaded()
	endif
	; página do MCM: registra/atualiza na SkyUI (sem SkyUI o cast dá None e nada acontece)
	UM_MCMBridge.GameLoaded(Game.GetFormFromFile(FID_MainQuest, PluginName) as Quest)
	RegisterForSingleUpdate(3.0) ; recontagem de segurança a cada save carregado
EndEvent

Event OnUpdate()
	Rescan()
EndEvent

; Entrou no Hall of Attainment (WinterholdCollegeDormitory2Location): journal e alembic na cama
; do jogador, uma vez por save (UM_Magic.PlaceCollegeKit).
Event OnLocationChange(Location akOldLoc, Location akNewLoc)
	if !akNewLoc || StorageUtil.GetIntValue(None, "UM.CollegeKit", 0) != 0
		return
	endif
	if akNewLoc == Game.GetFormFromFile(0x0D16E5, "Skyrim.esm") as Location
		UM_Magic mag = Game.GetFormFromFile(FID_MainQuest, PluginName) as UM_Magic
		if mag
			mag.PlaceCollegeKit()
		endif
	endif
EndEvent

Function Setup()
	if !_owner
		_owner = GetTargetActor()
	endif
	if _forms.Length < 512
		_forms = Utility.CreateFormArray(512, None)
		_counts = Utility.CreateIntArray(512, 0)
		_n = 0
		_ready = false
	endif
	UM_Alchemy alch = Game.GetFormFromFile(FID_MainQuest, PluginName) as UM_Alchemy
	if alch
		_gates = alch.GateForms()
		alch.SetTracker(self)
	endif
EndFunction

; Lista nova de itens acompanhados (a aba MAGIC acrescenta papel, tinta e artefatos): reconta por trás.
Function SetGates(Form[] g)
	_gates = g
	RegisterForSingleUpdate(1.0)
EndFunction

bool Function IsGate(Form f)
	return _gates.Length > 0 && _gates.Find(f) >= 0
EndFunction

; ---- eventos (só operações internas do Papyrus: não chamam o jogo)

Event OnItemAdded(Form akBaseItem, int aiItemCount, ObjectReference akItemReference, ObjectReference akSourceContainer)
	if akBaseItem as Ingredient || akBaseItem as Scroll || IsGate(akBaseItem)
		Change(akBaseItem, aiItemCount)
	endif
EndEvent

Event OnItemRemoved(Form akBaseItem, int aiItemCount, ObjectReference akItemReference, ObjectReference akDestContainer)
	if akBaseItem as Ingredient || akBaseItem as Scroll || IsGate(akBaseItem)
		Change(akBaseItem, -aiItemCount)
	endif
EndEvent

Function Change(Form f, int delta)
	int i = _forms.Find(f)
	if i < 0 || i >= _n
		if _n >= _forms.Length
			return
		endif
		i = _n
		_forms[i] = f
		_counts[i] = 0
		_n += 1
	endif
	int c = _counts[i] + delta
	if c < 0
		c = 0
	endif
	_counts[i] = c
EndFunction

Function SetCount(Form f, int c)
	int i = _forms.Find(f)
	if i < 0 || i >= _n
		if c <= 0 || _n >= _forms.Length
			return
		endif
		i = _n
		_forms[i] = f
		_n += 1
	endif
	_counts[i] = c
EndFunction

; ---- recontagem completa (por trás, fora do menu)
Function Rescan()
	if !_owner
		_owner = GetTargetActor()
	endif
	if !_owner
		return
	endif
	Form[] all = _owner.GetContainerForms()
	int t = 0
	while t < all.Length
		Form f = all[t]
		if f as Ingredient || f as Scroll || IsGate(f)
			SetCount(f, _owner.GetItemCount(f))
		endif
		t += 1
	endwhile
	; o que não está mais no inventário vai para zero
	int i = 0
	while i < _n
		if _counts[i] > 0 && all.Find(_forms[i]) < 0
			_counts[i] = 0
		endif
		i += 1
	endwhile
	_ready = true
EndFunction

; ---- consulta do menu

bool Function IsReady()
	return _ready
EndFunction

; Copia os itens com quantidade > 0 para os arrays recebidos. Retorna quantos.
int Function Snapshot(Form[] outForms, int[] outCounts)
	int k = 0
	int i = 0
	while i < _n && k < outForms.Length
		if _counts[i] > 0
			outForms[k] = _forms[i]
			outCounts[k] = _counts[i]
			k += 1
		endif
		i += 1
	endwhile
	return k
EndFunction
