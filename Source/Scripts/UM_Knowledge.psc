Scriptname UM_Knowledge Hidden
{Unraveling Magic - API global do sistema de KNOWLEDGE por TAGS.

Cada tag tem um NÍVEL de 10 a 100 que sobe com XP, na mesma curva das skills de magia do
Skyrim: para sair do nível L são precisos L^1.95 de XP.
No co-save (StorageUtil) cada tag guarda um número só: nível + fração do caminho até o
próximo nível ("UM.Know.<TAG>" = 23.40 -> nível 23, 40% do XP do nível).
Tag que nunca recebeu XP está no nível inicial ("UM.KnowStart": 10 raças marciais,
20 elfos e bretões, 15 raças fora do jogo base).

Outros mods podem chamar UM_Knowledge.Add(tag, xp). Envia o ModEvent
"UM_KnowledgeGained"(tag, xp, novoValor).}

string Function TagListKey() global
	return "UM.Know.Tags"
EndFunction

float Function MaxValue() global
	return 100.0
EndFunction

int Function StartLevel() global
	return StorageUtil.GetIntValue(None, "UM.KnowStart", 15)
EndFunction

float Function NeedXP(int lvl) global
	if lvl < 1
		lvl = 1
	endif
	return Math.pow(lvl as float, 1.95)
EndFunction

; Valor guardado (nível.fração) depois de somar xp.
float Function ApplyXP(float value, float xp) global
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

; Nível + fração atual (o nível inicial se a tag nunca recebeu XP).
float Function Get(string tag) global
	return StorageUtil.GetFloatValue(None, "UM.Know." + UM_Util.Trim(tag), StartLevel() as float)
EndFunction

int Function Level(string tag) global
	return Get(tag) as int
EndFunction

; Soma xp na tag. Retorna o novo valor (nível.fração) ou 0 se nada mudou.
float Function Add(string tag, float xp) global
	tag = UM_Util.Trim(tag)
	if tag == "" || xp <= 0.0
		return 0.0
	endif
	float before = Get(tag)
	float total = ApplyXP(before, xp)
	if total <= before
		return 0.0
	endif
	StorageUtil.StringListAdd(None, TagListKey(), tag, false)
	StorageUtil.SetFloatValue(None, "UM.Know." + tag, total)
	StorageUtil.AdjustIntValue(None, "UM.KnowRev", 1) ; avisa o menu que o knowledge mudou por fora
	UM_Native.SetKnowledge(tag, total as int)
	int h = ModEvent.Create("UM_KnowledgeGained")
	if h
		ModEvent.PushString(h, tag)
		ModEvent.PushFloat(h, xp)
		ModEvent.PushFloat(h, total)
		ModEvent.Send(h)
	endif
	return total
EndFunction

; Versão sem eventos (cap ignorado: o teto é sempre o nível 100).
float Function AddFast(string tag, float xp, float cap) global
	string valueKey = "UM.Know." + tag
	float before = StorageUtil.GetFloatValue(None, valueKey, StartLevel() as float)
	float total = ApplyXP(before, xp)
	if total <= before
		return 0.0
	endif
	StorageUtil.StringListAdd(None, "UM.Know.Tags", tag, false)
	StorageUtil.SetFloatValue(None, valueKey, total)
	StorageUtil.AdjustIntValue(None, "UM.KnowRev", 1)
	UM_Native.SetKnowledge(tag, total as int)
	return total - before
EndFunction

; "FROST,DESTRUCTION" -> soma xp em cada tag. Retorna quantas tags mudaram.
float Function AddTags(string csvTags, float xp) global
	if csvTags == ""
		return 0.0
	endif
	string[] tags = PapyrusUtil.StringSplit(csvTags, ",")
	float changed = 0.0
	int i = 0
	while i < tags.Length
		if Add(tags[i], xp) > 0.0
			changed += 1.0
		endif
		i += 1
	endwhile
	return changed
EndFunction

int Function TagCount() global
	return StorageUtil.StringListCount(None, TagListKey())
EndFunction

string Function TagAt(int index) global
	return StorageUtil.StringListGet(None, TagListKey(), index)
EndFunction

; Manda o nível de todas as tags para a DLL (perks passivos). Chamado a cada load.
Function PushAllToNative() global
	int n = StorageUtil.StringListCount(None, TagListKey())
	int i = 0
	while i < n
		string tag = StorageUtil.StringListGet(None, TagListKey(), i)
		UM_Native.SetKnowledge(tag, StorageUtil.GetFloatValue(None, "UM.Know." + tag, StartLevel() as float) as int)
		i += 1
	endwhile
EndFunction

; TESTE: Config.json "debugKnowledge": "FIRE:100,FROST:50" define o nível dessas tags a cada load.
; Deixe "" (ou apague a chave) depois de testar.
; Retorna um resumo para o log de debug (o que leu do Config.json e o que aplicou).
string Function ApplyDebugKnowledge() global
	string spec = JsonUtil.GetStringValue("UnravelingMagic/Config.json", "debugKnowledge", "")
	if spec == ""
		return "(vazio no Config.json, nada aplicado)"
	endif
	string done = ""
	string[] parts = PapyrusUtil.StringSplit(spec, ",")
	int i = 0
	while i < parts.Length
		string[] kv = PapyrusUtil.StringSplit(parts[i], ":")
		if kv.Length == 2
			string tag = UM_Util.Trim(kv[0])
			float lvl = UM_Util.Trim(kv[1]) as float
			if tag != "" && lvl >= 1.0 && lvl <= 100.0
				StorageUtil.StringListAdd(None, TagListKey(), tag, false)
				StorageUtil.SetFloatValue(None, "UM.Know." + tag, lvl)
				done += " " + tag + "=" + (lvl as int) + "(lido " + StorageUtil.GetFloatValue(None, "UM.Know." + tag, -1.0) + ")"
			else
				done += " [ignorado: '" + parts[i] + "']"
			endif
		else
			done += " [formato errado: '" + parts[i] + "']"
		endif
		i += 1
	endwhile
	StorageUtil.AdjustIntValue(None, "UM.KnowRev", 1)
	return "'" + spec + "' ->" + done
EndFunction
