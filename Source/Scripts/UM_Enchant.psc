Scriptname UM_Enchant Hidden
{Aba ENCHANTING (JUICING, CONSUMING, UNRAVEL ENCHANTMENTS). Funções globais chamadas pelo UM_Magic
 (que recebe as mensagens "e|..." do menu). Lê soul gems e itens encantados pela DLL (UM_Native).
 O Soul Juice é uma moeda do mod guardada no co-save (StorageUtil "UM.Juice").

 Papyrus -> menu (_root.umEnch):
   BEGIN
   J|juice*10|enchLvl|enchPct|hide|conhecidos|total|dll   (dll 0 = UnravelingMagic.dll ausente)
   G|akKey|nome|alma|qtd|juice|xp|frag      (akKey "FORMID:alma" ou "F:FORMID" para fragmentos)
   X|akKey|nomeItem|encantamento|conhecido|qtd|valor|tipo   (akKey "ITEM:ENCH"; tipo 0 arma, 1 vestuário)
   W|último encantamento aprendido
   L|KIND|texto    P|som
   END
 menu -> Papyrus: e|juice|akKey|qtd  e|juiceall  e|consume|akKey|qtd  e|drink  e|hide|0/1   (qtd -1 = todos)}

string Function CfgFile() global
	return "UnravelingMagic/Config.json"
EndFunction

float Function JuiceCost() global
	return JsonUtil.GetFloatValue(CfgFile(), "juiceCost", 100.0)
EndFunction

float Function ItemJuiceMult() global
	return JsonUtil.GetFloatValue(CfgFile(), "itemJuiceMult", 0.05)
EndFunction

float Function GetJuice() global
	return StorageUtil.GetFloatValue(None, "UM.Juice", 0.0)
EndFunction

Function SetJuice(float v) global
	StorageUtil.SetFloatValue(None, "UM.Juice", v)
EndFunction

bool Function HasDll() global
	return UM_Native.GetVersion() >= 2
EndFunction

; ---------------------------------------------------------------------
; Recompensas: seguem a ALMA dentro da gem, não o tamanho da gem.
; ---------------------------------------------------------------------
string Function SoulName(int soul, bool black) global
	if black && soul >= 5
		return "Black"
	elseif soul == 1
		return "Petty"
	elseif soul == 2
		return "Lesser"
	elseif soul == 3
		return "Common"
	elseif soul == 4
		return "Greater"
	elseif soul >= 5
		return "Grand"
	endif
	return ""
EndFunction

int Function SoulJuice(int soul) global
	if soul == 1
		return 10
	elseif soul == 2
		return 20
	elseif soul == 3
		return 40
	elseif soul == 4
		return 80
	elseif soul >= 5
		return 200
	endif
	return 0
EndFunction

int Function SoulXp(int soul) global
	if soul == 1
		return 300
	elseif soul == 2
		return 500
	elseif soul == 3
		return 800
	elseif soul == 4
		return 1500
	elseif soul >= 5
		return 3000
	endif
	return 0
EndFunction

int Function FragJuice() global
	return 20
EndFunction

int Function FragXp() global
	return 500
EndFunction

; "0002E4FC" -> int (com o bit de cima para FE/FF)
int Function HexToInt(string h) global
	int v = 0
	int i = 0
	int n = StringUtil.GetLength(h)
	while i < n
		int d = StringUtil.Find("0123456789ABCDEF", StringUtil.GetNthChar(h, i))
		if d < 0
			d = StringUtil.Find("0123456789abcdef", StringUtil.GetNthChar(h, i))
		endif
		if d < 0
			return 0
		endif
		v = Math.LogicalOr(Math.LeftShift(v, 4), d)
		i += 1
	endwhile
	return v
EndFunction

Form Function FormHex(string h) global
	return Game.GetFormEx(HexToInt(h))
EndFunction

Form[] Function Fragments() global
	Form[] f = new Form[5]
	f[0] = Game.GetFormFromFile(0x067181, "Skyrim.esm")
	f[1] = Game.GetFormFromFile(0x067182, "Skyrim.esm")
	f[2] = Game.GetFormFromFile(0x067183, "Skyrim.esm")
	f[3] = Game.GetFormFromFile(0x067184, "Skyrim.esm")
	f[4] = Game.GetFormFromFile(0x067185, "Skyrim.esm")
	return f
EndFunction

; ---------------------------------------------------------------------
; Listas para o menu
; ---------------------------------------------------------------------

; Linhas G: soul gems com alma (vazias ficam de fora) + fragmentos.
string[] Function GemLines(Actor p) global
	string[] raw
	if HasDll()
		raw = UM_Native.GetSoulGems(p)
	else
		raw = new string[1]
		raw[0] = ""
	endif
	Form[] frags = Fragments()
	string[] out = Utility.CreateStringArray(raw.Length + frags.Length, "")
	int n = 0
	int i = 0
	while i < raw.Length
		if raw[i] != ""
			; FORMID|cap|alma|black|qtd|nome
			string[] g = PapyrusUtil.StringSplit(raw[i], "|")
			int soul = g[2] as int
			if g.Length >= 6 && soul > 0
				bool black = g[3] == "1"
				string sn = SoulName(soul, black)
				out[n] = "G|" + g[0] + ":" + soul + "|" + g[5] + " (" + sn + ")|" + sn + "|" + g[4] + "|" + SoulJuice(soul) + "|" + SoulXp(soul) + "|0|" + g[1] + "|" + g[3]
				n += 1
			endif
		endif
		i += 1
	endwhile
	i = 0
	while i < frags.Length
		if frags[i]
			int c = p.GetItemCount(frags[i])
			if c > 0
				out[n] = "G|F:" + frags[i].GetFormID() + "|" + frags[i].GetName() + "||" + c + "|" + FragJuice() + "|" + FragXp() + "|1|0|0"
				n += 1
			endif
		endif
		i += 1
	endwhile
	return PapyrusUtil.ResizeStringArray(out, n, "")
EndFunction

; Linhas X: armas e vestuário encantados (não equipados, sem únicos/quest).
string[] Function ItemLines(Actor p) global
	if !HasDll()
		return Utility.CreateStringArray(0, "")
	endif
	string[] raw = UM_Native.GetEnchantedItems(p, false)
	string[] out = Utility.CreateStringArray(raw.Length, "")
	int n = 0
	int i = 0
	while i < raw.Length
		; ITEM|ENCH|BASE|conhecido|custom|qtd|valor|tipo|nome|encantamento
		string[] x = PapyrusUtil.StringSplit(raw[i], "|")
		if x.Length >= 10
			out[n] = "X|" + x[0] + ":" + x[1] + "|" + x[8] + "|" + x[9] + "|" + x[3] + "|" + x[5] + "|" + x[6] + "|" + x[7]
			n += 1
		endif
		i += 1
	endwhile
	return PapyrusUtil.ResizeStringArray(out, n, "")
EndFunction

; Envia o estado da aba. log = linhas "KIND|texto"; snd = SNDR a tocar; learned = encantamento recém-aprendido.
Function Push(string[] log, string snd, string learned) global
	if !UI.IsMenuOpen("CustomMenu")
		return
	endif
	Actor p = Game.GetPlayer()
	string[] head = new string[3]
	head[0] = "BEGIN"
	int lvl = p.GetBaseActorValue("Enchanting") as int
	int pct = 0
	ActorValueInfo avi = ActorValueInfo.GetActorValueInfoByName("Enchanting")
	if avi && lvl < 100
		float need = avi.GetExperienceForLevel(lvl)
		if need > 0.0
			pct = UM_Util.ClampF(avi.GetSkillExperience() / need * 100.0, 0.0, 100.0) as int
		endif
	endif
	int known = 0
	int total = 0
	bool dll = HasDll()
	if dll
		string[] all = UM_Native.GetLearnableEnchantments(false)
		total = all.Length
		int k = 0
		while k < all.Length
			if StringUtil.Find(all[k], "|1|") == 8
				known += 1
			endif
			k += 1
		endwhile
	endif
	string dllS = "0"
	if dll
		dllS = "1"
	endif
	head[1] = "J|" + ((GetJuice() * 10.0 + 0.5) as int) + "|" + lvl + "|" + pct + "|" + StorageUtil.GetIntValue(None, "UM.EnchHide", 1) + "|" + known + "|" + total + "|" + dllS
	head[2] = "W|" + learned
	string[] tail = Utility.CreateStringArray(log.Length + 2, "")
	int n = 0
	int i = 0
	while i < log.Length
		if log[i] != ""
			tail[n] = "L|" + log[i]
			n += 1
		endif
		i += 1
	endwhile
	if snd != ""
		tail[n] = "P|" + snd
		n += 1
	endif
	tail[n] = "END"
	n += 1
	tail = PapyrusUtil.ResizeStringArray(tail, n, "")
	string[] lines = PapyrusUtil.MergeStringArray(head, GemLines(p))
	lines = PapyrusUtil.MergeStringArray(lines, ItemLines(p))
	lines = PapyrusUtil.MergeStringArray(lines, tail)
	PushLines(lines)
EndFunction

Function PushLines(string[] lines) global
	int total = lines.Length
	int i = 0
	while i < total
		int last = i + 99
		if last > total - 1
			last = total - 1
		endif
		UI.InvokeStringA("CustomMenu", "_root.umEnch", PapyrusUtil.SliceStringArray(lines, i, last))
		i = last + 1
	endwhile
EndFunction

; ---------------------------------------------------------------------
; Ações
; ---------------------------------------------------------------------

; p = mensagem já dividida: e|cmd|...
Function Handle(string[] p) global
	string cmd = ""
	if p.Length >= 2
		cmd = p[1]
	endif
	string[] log = new string[4]
	string snd = ""
	string learned = ""
	Actor pl = Game.GetPlayer()
	if cmd == "hide" && p.Length >= 3
		StorageUtil.SetIntValue(None, "UM.EnchHide", p[2] as int)
	elseif cmd == "juice" && p.Length >= 4
		float[] r = JuiceKey(pl, p[2], p[3] as int)
		if r[0] > 0.0
			log = JuiceLog(r)
			snd = "UIEnchantingItemCreate"
		endif
	elseif cmd == "juiceall"
		string[] gems = GemLines(pl)
		float[] tot = new float[3]
		int i = 0
		while i < gems.Length
			string[] g = PapyrusUtil.StringSplit(gems[i], "|")
			float[] r = JuiceKey(pl, g[1], -1)
			tot[0] = tot[0] + r[0]
			tot[1] = tot[1] + r[1]
			tot[2] = tot[2] + r[2]
			i += 1
		endwhile
		if tot[0] > 0.0
			log = JuiceLog(tot)
			snd = "UIEnchantingItemCreate"
		endif
	elseif cmd == "consume" && p.Length >= 4
		log = ConsumeKey(pl, p[2], p[3] as int)
		if log[0] != ""
			snd = "UISmithingCreateGeneric"
		endif
	elseif cmd == "drink"
		learned = Drink()
		if learned != ""
			log[0] = "|You drink " + (JuiceCost() as int) + " Soul Juice."
			log[1] = "GOOD|You learned the enchantment " + learned + "."
			snd = "ITMPotionUse"
		else
			log[0] = "BAD|The juice has nothing left to teach you."
		endif
	endif
	if snd != ""
		; remoções e o "aprender" da DLL rodam no próximo quadro do jogo
		Utility.WaitMenuMode(0.1)
	endif
	Push(log, snd, learned)
EndFunction

; Retorna [qtd, juice, xp]
float[] Function JuiceKey(Actor pl, string akKey, int qty) global
	float[] r = new float[3]
	string[] k = PapyrusUtil.StringSplit(akKey, ":")
	if k.Length < 2
		return r
	endif
	int have = 0
	int perJ = 0
	int perX = 0
	if k[0] == "F"
		Form frag = Game.GetFormEx(k[1] as int)
		if !frag
			return r
		endif
		have = pl.GetItemCount(frag)
		if qty < 0 || qty > have
			qty = have
		endif
		if qty <= 0
			return r
		endif
		pl.RemoveItem(frag, qty, true)
		perJ = FragJuice()
		perX = FragXp()
	else
		Form gem = FormHex(k[0])
		int soul = k[1] as int
		if !gem || soul <= 0
			return r
		endif
		if qty < 0
			qty = 999999
		endif
		qty = UM_Native.RemoveSoulGems(pl, gem, soul, qty)
		if qty <= 0
			return r
		endif
		perJ = SoulJuice(soul)
		perX = SoulXp(soul)
	endif
	r[0] = qty as float
	r[1] = (perJ * qty) as float
	r[2] = (perX * qty) as float
	SetJuice(GetJuice() + r[1])
	AddEnchXp(r[2])
	return r
EndFunction

string[] Function JuiceLog(float[] r) global
	string[] log = new string[4]
	log[0] = "|Juiced " + (r[0] as int) + " soul gem(s)."
	log[1] = "GOOD|+" + (r[1] as int) + " SOUL JUICE"
	log[2] = "|+" + (r[2] as int) + " ENCHANTING EXPERIENCE"
	if GetJuice() >= JuiceCost()
		log[3] = "GOLD|The juice is thick enough to unravel an enchantment."
	endif
	return log
EndFunction

string[] Function ConsumeKey(Actor pl, string akKey, int qty) global
	string[] log = new string[4]
	string[] k = PapyrusUtil.StringSplit(akKey, ":")
	if k.Length < 2
		return log
	endif
	Form item = FormHex(k[0])
	Form ench = FormHex(k[1])
	if !item || !ench
		return log
	endif
	; valor e nome atuais (a lista do menu pode estar velha)
	string[] cur = ItemLines(pl)
	int value = 0
	string name = item.GetName()
	int i = 0
	while i < cur.Length
		string[] x = PapyrusUtil.StringSplit(cur[i], "|")
		if x[1] == akKey
			value = x[6] as int
			name = x[2]
		endif
		i += 1
	endwhile
	if qty < 0
		qty = 999999
	endif
	qty = UM_Native.RemoveEnchantedItem(pl, item, ench, qty)
	if qty <= 0
		return log
	endif
	float j = value * ItemJuiceMult() * qty
	float xp = (value * qty) as float
	SetJuice(GetJuice() + j)
	AddEnchXp(xp)
	string many = ""
	if qty > 1
		many = " x " + qty
	endif
	log[0] = "|" + name + many + " consumed. The enchantment melts away with the metal."
	log[1] = "GOOD|+" + UM_Util.FormatF(j) + " SOUL JUICE"
	log[2] = "|+" + (xp as int) + " ENCHANTING EXPERIENCE"
	if GetJuice() >= JuiceCost()
		log[3] = "GOLD|The juice is thick enough to unravel an enchantment."
	endif
	return log
EndFunction

; Bebe o juice e aprende um encantamento desconhecido ao acaso. Retorna o nome ("" se nada).
string Function Drink() global
	float cost = JuiceCost()
	if GetJuice() < cost || !HasDll()
		return ""
	endif
	string[] left = UM_Native.GetLearnableEnchantments(true)
	if left.Length == 0
		return ""
	endif
	string[] e = PapyrusUtil.StringSplit(left[Utility.RandomInt(0, left.Length - 1)], "|")
	Form ench = FormHex(e[0])
	if !ench || !UM_Native.TeachEnchantment(ench)
		return ""
	endif
	SetJuice(GetJuice() - cost)
	return e[2]
EndFunction

; Dá exatamente 'xp' de experiência de Enchanting. O AdvanceSkill multiplica o valor pelo
; "Skill Use Mult" da skill (Enchanting = 900 no vanilla), então dividimos por ele antes.
Function AddEnchXp(float xp) global
	if xp <= 0.0
		return
	endif
	float mult = 1.0
	ActorValueInfo avi = ActorValueInfo.GetActorValueInfoByName("Enchanting")
	if avi && avi.GetSkillUseMult() > 0.0
		mult = avi.GetSkillUseMult()
	endif
	Actor p = Game.GetPlayer()
	float lv0 = p.GetBaseActorValue("Enchanting")
	float ex0 = 0.0
	if avi
		ex0 = avi.GetSkillExperience()
	endif
	Game.AdvanceSkill("Enchanting", xp / mult)
	if JsonUtil.GetIntValue(CfgFile(), "debugLog", 1) != 0
		float ex1 = 0.0
		float need = 0.0
		if avi
			ex1 = avi.GetSkillExperience()
			need = avi.GetExperienceForLevel(p.GetBaseActorValue("Enchanting") as int)
		endif
		MiscUtil.WriteToFile("Data/SKSE/Plugins/UnravelingMagic_debug.log", "ench xp: pedido " + xp + ", useMult " + mult + ", enviado " + (xp / mult) + " | nivel " + lv0 + " -> " + p.GetBaseActorValue("Enchanting") + " | exp " + ex0 + " -> " + ex1 + " (proximo nivel em " + need + ")\n", true, true)
	endif
EndFunction
