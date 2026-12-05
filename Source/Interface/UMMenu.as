/*
  Unraveling Magic - menu principal (Scaleform / ActionScript 2, compilado com MTASC).

  Papyrus -> menu:  UI.InvokeStringA("CustomMenu", "_root.umData", linhas)
     BEGIN
     H|mystery|skill|skillPct|chance|hasJournal|hasAlembic|knowMax|mysteryCost
     E|Name|carried|TAG,TAG                 (uma por essência, na ordem do Config.json)
     I|regIdx|Name|e0,e1,e2,e3|discMask|studied
     V|invIdx|Name|count|regIdx             (regIdx -1 = não registrado)
     K|TAG|value
     L|KIND|...                              (registro da última ação)
     F|regIdx|bits                           (essências recém-descobertas, para destacar)
     END
  menu -> Papyrus:  skse.SendModEvent("UM_Action", texto)
     ready | close | abstract|invIdx|qty | produce|regIdx|qty | synth|a,b,c,d | transmute
     m|...  (aba MAGIC: tratada pelo UM_Magic; ver UMMagic.as)
     (qty -1 = tudo / máximo)
  menu -> DLL:  skse.SendModEvent("UM_Perk", "TAG|tier|1 ou 0")  (botão ON/OFF do perk; o Papyrus não escuta)
  DLL -> menu:  _root.umPerkOff("AIMED|100,FIRE|50")             (perks desligados; vazio = todos ligados)
*/
class UMMenu extends UMMenuBase
{
	// ---- layout (palco de 1280x720, o padrão dos menus do Skyrim)
	static var FX:Number = 80;
	static var FY:Number = 36;
	static var FW:Number = 1120;
	static var FH:Number = 648;
	static var TOP_H:Number = 58;
	static var SUB_H:Number = 36;
	static var BOT_H:Number = 40;
	static var LIST_W:Number = 380;
	static var ROW_H:Number = 27;





	static var TABS:Array = ["MAGIC", "ALCHEMY", "ENCHANTING", "KNOWLEDGE"];
	static var ALCH_SUBS:Array = ["INGREDIENTS", "ABSTRACTION", "PRODUCTION"];
	static var MAGIC_SUBS:Array = ["ARTIFACTS", "SCROLLS", "MAGIC EXPERIMENTS", "UNRAVEL MAGIC"];

	static function main(mc:MovieClip):Void
	{
		var m:UMMenu = new UMMenu(mc);
		_root["umData"] = function () { m.onData(arguments); };
		_root["umMagic"] = function () { m.magic.onData(arguments); };
		_root["umEnch"] = function () { m.ench.onData(arguments); };
		_root["umPerkOff"] = function () { m.onPerkOff(arguments); };
		m.startTicker();
	}

	// O objeto "skse" só é injetado no menu um pouco depois do carregamento.
	// Pede os dados UMA vez quando ele existir (repete só se nada chegar em ~5 s).
	// Pedidos repetidos faziam o Papyrus montar o estado várias vezes ao mesmo tempo.
	function startTicker():Void
	{
		var self:UMMenu = this;
		var ticker:MovieClip = root.createEmptyMovieClip("ticker", 5);
		ticker.onEnterFrame = function () { self.tick(); };
	}

	function tick():Void
	{
		frame++;
		if (closing) return;
		if (wheelAccum != 0) applyWheel();
		if (!gotData && _global["skse"] != undefined && readySent < 3 && (readySent == 0 || frame - lastReady > 300)) {
			if (readySent == 0) log("menu loaded, requesting data");
			send("ready");
			readySent++;
			lastReady = frame;
		}
		// perks ligados/desligados: pede à DLL ao abrir (repete se não vier resposta em ~4 s)
		if (!perkGot && _global["skse"] != undefined && perkAsks < 4 && (perkAsks == 0 || frame - perkAskFrame > 120)) {
			_global["skse"].SendModEvent("UM_Perk", "get", 0);
			perkAsks++;
			perkAskFrame = frame;
			log("perks: asking DLL for on/off state (" + perkAsks + ")");
		}
		// se uma ação nunca responder, libera o menu depois de ~6 s
		if (busy && frame - busySince > 360) {
			busy = false;
			log("action timed out");
		}
	}

	function canAct():Boolean
	{
		return loaded && fresh && !busy && !closing;
	}

	// Ações que mudam o jogo: uma por vez, só com o estado atualizado.
	function act(msg:String):Void
	{
		if (!canAct()) return;
		busy = true;
		busySince = frame;
		send(msg);
	}

	function UMMenu(mc:MovieClip)
	{
		super();
		root = mc;
		ess = [];
		ings = [];
		ingByIdx = {};
		inv = [];
		know = [];
		perkOff = {};
		logLines = [];
		slots = [-1, -1, -1, -1];
		scroll = {};
		subByTab = {ALCHEMY: "ABSTRACTION", MAGIC: "ARTIFACTS", ENCHANTING: "JUICING", KNOWLEDGE: "KNOWLEDGES"};
		magic = new UMMagic(this);
		ench = new UMEnchant(this);
		// sem navegação por TAB do Flash (o quadrado amarelo em volta dos botões)
		root["_focusrect"] = false;
		_global["_focusrect"] = false;
		root.tabChildren = false;
		root.tabEnabled = false;
		drawBackdrop();
		layer = root.createEmptyMovieClip("layer", 10);
		render();

		var self:UMMenu = this;
		keyListener = new Object();
		keyListener.onKeyDown = function () { self.onKey(); };
		Key.addListener(keyListener);
		mouseListener = new Object();
		mouseListener.onMouseWheel = function (delta:Number) { self.onWheel(delta); };
		Mouse.addListener(mouseListener);
		// se o jogo descarregar o menu por conta própria, os ouvintes saem junto
		root.onUnload = function () { self.detach(); };
	}

	function detach():Void
	{
		if (keyListener != undefined) Key.removeListener(keyListener);
		if (mouseListener != undefined) Mouse.removeListener(mouseListener);
		keyListener = undefined;
		mouseListener = undefined;
	}

	// =====================================================================
	// SKSE
	// =====================================================================

	function send(msg:String):Void
	{
		var sk = _global["skse"];
		if (sk != undefined) sk.SendModEvent("UM_Action", msg, 0);
	}

	// Não fecha daqui de dentro: remove os ouvintes e pede ao Papyrus (UI.CloseCustomMenu).
	// Fechar o menu de dentro do próprio evento de tecla derrubava o jogo.
	// Tira os ouvintes, avisa o Papyrus e fecha (o Papyrus também fecha como reserva).
	function closeMenu():Void
	{
		if (closing) return;
		closing = true;
		log("close requested");
		detach();
		allowText(false);
		send("close");
		var sk = _global["skse"];
		if (sk != undefined) sk.CloseMenu("CustomMenu");
	}

	function log(msg:String):Void
	{
		var sk = _global["skse"];
		if (sk != undefined && sk.Log != undefined) sk.Log("[UnravelingMagic] " + msg);
	}

	// AllowTextInput é um contador no SKSE: cada "false" precisa de um "true" antes.
	// Chamar "false" sem ter ligado deixava o contador negativo e derrubava o jogo ao fechar.
	function allowText(enable:Boolean):Void
	{
		if (enable == textInputOn) return;
		textInputOn = enable;
		var sk = _global["skse"];
		if (sk != undefined) sk.AllowTextInput(enable);
	}

	// =====================================================================
	// Dados
	// =====================================================================

	function onData(argList:Object):Void
	{
		// o SKSE pode entregar as linhas como argumentos separados ou como um único array
		var args:Object = argList;
		if (argList.length == 1 && argList[0] instanceof Array) args = argList[0];
		if (args.length > 0) gotData = true;
		for (var i:Number = 0; i < args.length; i++) {
			var line:String = String(args[i]);
			var up:String = line.toUpperCase();   // o Papyrus pode mudar maiúsculas ("Begin")
			if (up == "BEGIN" || up == "BEGIN|DELTA") {
				pending = [];
				pendingDelta = up == "BEGIN|DELTA";
			} else if (up == "END") {
				var wasLoaded:Boolean = loaded;
				var tParse:Number = getTimer();
				var nLines:Number = pending != undefined ? pending.length : 0;
				if (pending != undefined) applyData(pending, pendingDelta);
				tParse = getTimer() - tParse;
				var tDraw:Number = getTimer();
				pending = undefined;
				loaded = true;
				if (fresh) busy = false;
				// depois de uma ação, redesenha só o que muda (mais rápido que a tela inteira)
				if (pendingDelta && wasLoaded && listClip != undefined && tab == "ALCHEMY" && hasJournal && hasAlembic) {
					renderTop();
					renderBottom();
					renderListAndDetail();
				} else if (pendingDelta && wasLoaded && tab != "ALCHEMY") {
					renderTop();     // na aba MAGIC o corpo é do UMMagic (mantém janelas e busca)
					renderBottom();
				} else {
					render();
				}
				tDraw = getTimer() - tDraw;
				if (!pendingDelta || nLines > 60) log((pendingDelta ? "delta" : "full") + " state: " + nLines + " lines, read " + tParse + " ms, draw " + tDraw + " ms");
			} else if (pending != undefined) {
				pending.push(line);
			}
		}
	}

	// delta = envio parcial depois de uma ação: só vêm os ingredientes que mudaram
	// (e o knowledge só se mudou); o resto da lista de ingredientes é mantido.
	function applyData(lines:Array, delta:Boolean):Void
	{
		ess = [];
		if (!delta) {
			ings = [];
			ingByIdx = {};
		}
		var invUpd:Array = [];
		var vAll:Boolean = false;
		var newKnow:Array = [];
		var added:Boolean = false;
		var newLog:Array = [];
		var newFlashReg:Number = -1;
		var newFlashBits:Number = 0;
		for (var i:Number = 0; i < lines.length; i++) {
			var p:Array = String(lines[i]).split("|");
			var k:String = String(p[0]).toUpperCase();
			if (k == "H") {
				mystery = Number(p[1]);
				skill = Number(p[2]);
				skillPct = Number(p[3]);
				chance = Number(p[4]);
				hasJournal = p[5] == "1";
				hasAlembic = p[6] == "1";
				knowMax = Number(p[7]);
				mysteryCost = Number(p[8]);
				fresh = p[9] != "0";
			} else if (k == "E") {
				// o Papyrus pode mudar maiúsculas ("time"): normaliza para "Time"
				var en:String = String(p[1]);
				en = en.charAt(0).toUpperCase() + en.substr(1).toLowerCase();
				ess.push({name: en, count: Number(p[2]), tags: String(p[3]).toUpperCase().split(","), color: essColor(en)});
			} else if (k == "I") {
				var el:Array = String(p[3]).split(",");
				var old:Object = ingByIdx[String(p[1])];
				if (delta && old != undefined) {
					old.disc = Number(p[4]);
					old.studied = p[5] == "1";
				} else {
					var ing:Object = {idx: Number(p[1]), name: p[2], ess: [Number(el[0]), Number(el[1]), Number(el[2]), Number(el[3])],
						disc: Number(p[4]), studied: p[5] == "1"};
					ings.push(ing);
					ingByIdx[String(ing.idx)] = ing;
					added = true;
				}
			} else if (k == "V") {
				invUpd.push({idx: Number(p[1]), name: p[2], count: Number(p[3]), reg: Number(p[4])});
			} else if (k == "VALL") {
				vAll = true;
			} else if (k == "K") {
				newKnow.push({tag: String(p[1]).toUpperCase(), value: Number(p[2]), pct: Number(p[3])});
			} else if (k == "L") {
				newLog.push(p.slice(1));
			} else if (k == "F") {
				newFlashReg = Number(p[1]);
				newFlashBits = Number(p[2]);
			} else if (k == "P") {
				playSound(String(p[1]));
			}
		}
		// um estado sem registro (ex.: reabrir o menu) mantém o último resultado na tela
		if (newLog.length > 0) {
			logLines = newLog;
			flashReg = newFlashReg;
			flashBits = newFlashBits;
		}
		if (!delta || newKnow.length > 0) know = newKnow;
		if (delta && added) ings.sortOn("idx", Array.NUMERIC);
		// inventário: completo ao abrir (ou "VALL"); nas ações vêm só os itens que mudaram
		if (!delta || vAll) {
			inv = [];
			for (var a:Number = 0; a < invUpd.length; a++) if (invUpd[a].count > 0) inv.push(invUpd[a]);
		} else {
			for (var b:Number = 0; b < invUpd.length; b++) {
				var u:Object = invUpd[b];
				var pos:Number = -1;
				for (var c:Number = 0; c < inv.length; c++) if (inv[c].name == u.name) { pos = c; break; }
				if (pos >= 0) {
					if (u.count > 0) inv[pos] = u; else inv.splice(pos, 1);
				} else if (u.count > 0) {
					inv.push(u);
				}
			}
		}
		carriedMap = {};
		for (var m:Number = 0; m < inv.length; m++) carriedMap[String(inv[m].name)] = inv[m].count;
		inv.sortOn("name", Array.CASEINSENSITIVE);
		dataRev++;
		fullCount = 0;
		for (var f:Number = 0; f < ings.length; f++) if (knownCount(ings[f]) == 4) fullCount++;
		// slots que ficaram sem essência são esvaziados
		for (var s:Number = 0; s < 4; s++) {
			if (slots[s] >= 0 && (ess[slots[s]] == undefined || ess[slots[s]].count < 1)) slots[s] = -1;
		}
	}

	// Som do jogo pelo EditorID do sound descriptor (ex.: "UIAlchemyCreatePotion").
	// O CustomMenu do SKSE atende "PlaySound" como os menus do jogo (o 2º valor é o id da resposta).
	function playSound(name:String):Void
	{
		if (name == undefined || name == "" || name == "undefined") return;
		flash.external.ExternalInterface.call.apply(null, ["PlaySound", 0, name]);
	}

	function knowOf(tag:String):Object
	{
		for (var i:Number = 0; i < know.length; i++) if (know[i].tag == tag) return know[i];
		return null;
	}

	// DLL -> menu: lista dos perks desligados ("AIMED|100,FIRE|50"; vazio = todos ligados)
	function onPerkOff(argList:Object):Void
	{
		var s:String = argList.length > 0 ? String(argList[0]) : "";
		perkOff = {};
		if (s != "" && s != "undefined" && s != "null") {
			var a:Array = s.split(",");
			for (var i:Number = 0; i < a.length; i++) perkOff[String(a[i])] = true;
		}
		if (!perkGot) log("perks: on/off state received (off: " + (s == "" ? "none" : s) + ")");
		perkGot = true;
		if (tab == "KNOWLEDGE" && sub == "PERKS") render();
	}

	// botão ON/OFF do perk: muda na hora no menu e avisa a DLL (que confirma com umPerkOff)
	// pair = perk I/II: ligar um desliga o outro (a DLL faz o mesmo)
	function togglePerk(tag:String, lvl:Number, turnOn:Boolean, pair:Boolean):Void
	{
		var key:String = tag + "|" + lvl;
		if (turnOn) delete perkOff[key]; else perkOff[key] = true;
		if (turnOn && pair) perkOff[tag + "|" + (lvl == 50 ? 100 : 50)] = true;
		var sk = _global["skse"];
		if (sk != undefined) sk.SendModEvent("UM_Perk", key + "|" + (turnOn ? "1" : "0"), 0);
		log("perk " + key + (turnOn ? " on" : " off"));
		render();
	}

	// atualização vinda da aba MAGIC (só as tags que mudaram)
	function setKnow(tag:String, lvl:Number, pct:Number):Void
	{
		var k:Object = knowOf(tag);
		if (k != null) { k.value = lvl; k.pct = pct; }
		else know.push({tag: tag, value: lvl, pct: pct});
	}

	static function essColor(name:String):Number
	{
		switch (String(name).toLowerCase()) {
			case "frost": return 0xA9D6FF;
			case "fire": return 0xFF9A5C;
			case "lightning": return 0xC3B3FF;
			case "life": return 0xE8565A;
			case "death": return 0xB9A0A8;
			case "mind": return 0xE0A6FF;
			case "balance": return 0xEADCB0;
			case "energy": return 0xFFD95A;
			case "time": return 0x86E3D4;
			case "dimension": return 0x5FD98A;
		}
		return UMDraw.C_MUTED;
	}

	function essName(i:Number):String
	{
		return ess[i] != undefined ? ess[i].name : "?";
	}

	function essUpper(i:Number):String
	{
		return UMDraw.colored(essName(i).toUpperCase(), ess[i] != undefined ? ess[i].color : UMDraw.C_MUTED);
	}

	function known(ing:Object, k:Number):Boolean
	{
		return ((ing.disc >> k) & 1) == 1;
	}

	function knownCount(ing:Object):Number
	{
		var n:Number = 0;
		for (var k:Number = 0; k < 4; k++) if (known(ing, k)) n++;
		return n;
	}

	function findIngByName(name:String):Object
	{
		for (var i:Number = 0; i < ings.length; i++) if (ings[i].name == name) return ings[i];
		return null;
	}

	function carried(name:String):Number
	{
		var c = carriedMap != undefined ? carriedMap[name] : undefined;
		return c != undefined ? Number(c) : 0;
	}

	function producible(ing:Object):Number
	{
		var m:Number = 9999;
		for (var k:Number = 0; k < 4; k++) {
			var e:Object = ess[ing.ess[k]];
			m = Math.min(m, e != undefined ? e.count : 0);
		}
		return m;
	}

	// =====================================================================
	// Desenho fixo
	// =====================================================================

	function drawBackdrop():Void
	{
		var bg:MovieClip = root.createEmptyMovieClip("bg", 1);
		UMDraw.rect(bg, 0, 0, 1280, 720, 0x000000, 55);
		UMDraw.rect(bg, FX, FY, FW, FH, 0x0B0D0F, 82);
		UMDraw.hline(bg, FX, FX + FW, FY, UMDraw.C_LINE, 55);
		UMDraw.hline(bg, FX, FX + FW, FY + FH, UMDraw.C_LINE, 55);
	}

	function render():Void
	{
		layer.removeMovieClip();
		layer = root.createEmptyMovieClip("layer", 10);
		layer.tabChildren = false;
		listClip = undefined;
		detailClip = undefined;
		searchField = undefined;
		renderTop();
		renderSubtabs();
		renderBottom();
		renderBody();
	}

	function renderTop():Void
	{
		var c:MovieClip = layer.createEmptyMovieClip("top", 1);
		UMDraw.text(c, "brand", FX + 22, FY + 18, 260, 24, "UNRAVELING MAGIC", 15, UMDraw.C_MUTED, UMDraw.FONT_DISPLAY, "left", 3);
		UMDraw.hline(c, FX, FX + FW, FY + TOP_H, UMDraw.C_LINE, 22);

		var widths:Array = [118, 150, 160, 160];
		var total:Number = 0;
		for (var i:Number = 0; i < TABS.length; i++) total += widths[i];
		var x:Number = FX + (FW - total) / 2;
		var self:UMMenu = this;
		for (var t:Number = 0; t < TABS.length; t++) {
			var name:String = TABS[t];
			var w:Number = widths[t];
			var b:MovieClip = c.createEmptyMovieClip("tab" + t, c.getNextHighestDepth());
			b._x = x;
			b._y = FY + 8;
			var selected:Boolean = tab == name;
			UMDraw.rect(b, 0, 0, w, 44, 0x000000, 1);
			var color:Number;
			if (name == "ALCHEMY") { UMDraw.halo(b, -6, 2, w + 12, 40, selected); color = selected ? 0xF2FBEF : 0xD3E6D0; }
			else if (name == "MAGIC") { UMDraw.haloBlue(b, -6, 2, w + 12, 40, selected); color = selected ? 0xEFF5FC : 0xD0DCEB; }
			else if (name == "ENCHANTING") { UMDraw.haloPurple(b, -6, 2, w + 12, 40, selected); color = selected ? 0xF6F0FD : 0xDDD2EC; }
			else { UMDraw.haloGold(b, -6, 2, w + 12, 40, selected); color = selected ? 0xFCF6E6 : 0xE8DCC0; }
			UMDraw.text(b, "l", 0, 11, w, 26, name, 19, color, UMDraw.FONT, "center", 3);
			b["tabName"] = name;
			b.onRelease = function () { self.setTab(this["tabName"]); };
			x += w;
		}

		// Essence of Mystery (canto superior direito)
		var mx:Number = FX + FW - 22;
		UMDraw.text(c, "mv", mx - 60, FY + 12, 60, 34, String(mystery), 28, UMDraw.C_TEXT, UMDraw.FONT_LIGHT, "right", 0);
		UMDraw.glyph(c, "Mystery", mx - 100, FY + 14, 30, UMDraw.C_ACCENT, 100);
		UMDraw.text(c, "ml1", mx - 210, FY + 13, 104, 16, "ESSENCE OF", 11, UMDraw.C_MUTED, UMDraw.FONT, "right", 2);
		UMDraw.text(c, "ml2", mx - 210, FY + 27, 104, 16, "MYSTERY", 11, UMDraw.C_MUTED, UMDraw.FONT, "right", 2);
	}

	function renderSubtabs():Void
	{
		var c:MovieClip = layer.createEmptyMovieClip("subs", 2);
		var y:Number = FY + TOP_H;
		UMDraw.hline(c, FX, FX + FW, y + SUB_H, UMDraw.C_LINE, 22);
		var list:Array = subsOf(tab);
		if (list == null) return;
		var enabled:Boolean = true;
		var widths:Array = [];
		var total:Number = 0;
		for (var i:Number = 0; i < list.length; i++) {
			widths[i] = String(list[i]).length * 10 + 36;
			total += widths[i] + 4;
		}
		var x:Number = FX + (FW - total) / 2;
		keyBox(c, "Lt", x - 34, y + 9);
		var self:UMMenu = this;
		for (var s:Number = 0; s < list.length; s++) {
			var b:MovieClip = c.createEmptyMovieClip("s" + s, c.getNextHighestDepth());
			b._x = x;
			b._y = y + 6;
			var sel:Boolean = enabled && sub == list[s];
			UMDraw.rect(b, 0, 0, widths[s], 24, 0xFFFFFF, sel ? 8 : 1);
			if (sel) UMDraw.frame(b, 0, 0, widths[s], 24, UMDraw.C_LINE, 22, false);
			UMDraw.text(b, "l", 0, 3, widths[s], 20, list[s], 14,
				!enabled ? UMDraw.C_FAINT : (sel ? UMDraw.C_TEXT : UMDraw.C_MUTED), UMDraw.FONT, "center", 3);
			if (enabled) {
				b["subName"] = list[s];
				b.onRelease = function () { self.setSub(this["subName"]); };
			}
			x += widths[s] + 4;
		}
		keyBox(c, "Rt", x + 8, y + 9);
	}

	function keyBox(c:MovieClip, k:String, x:Number, y:Number):Void
	{
		var w:Number = Math.max(20, k.length * 8 + 10);
		UMDraw.frame(c, x, y, w, 19, UMDraw.C_LINE, 55, false);
		UMDraw.text(c, "k" + c.getNextHighestDepth(), x, y + 1, w, 18, k, 11, UMDraw.C_TEXT, UMDraw.FONT, "center", 0);
	}

	function renderBottom():Void
	{
		var c:MovieClip = layer.createEmptyMovieClip("bottom", 3);
		var y:Number = FY + FH - BOT_H;
		UMDraw.hline(c, FX, FX + FW, y, UMDraw.C_LINE, 22);
		// legendas das teclas desligadas por enquanto (sobrepunham as barras de nível); volta com currentKeys()
		var keys:Array = [];
		var x:Number = FX + 22;
		if (loaded && !fresh) {
			UMDraw.text(c, "upd", x, y + 11, 400, 20, "UPDATING YOUR RESEARCH...", 12, UMDraw.C_ACCENT, UMDraw.FONT, "left", 2);
			keys = [];
		}
		for (var i:Number = 0; i < keys.length; i++) {
			keyBox(c, keys[i][0], x, y + 11);
			var kw:Number = Math.max(20, String(keys[i][0]).length * 8 + 10);
			UMDraw.text(c, "kt" + i, x + kw + 6, y + 11, 160, 20, String(keys[i][1]).toUpperCase(), 12, UMDraw.C_MUTED, UMDraw.FONT, "left", 2);
			x += kw + 18 + String(keys[i][1]).length * 8.5;
		}
		if (tab == "MAGIC" && loaded && hasJournal) {
			if (magic.loaded) magic.renderBottomRight(c, y);
			return;
		}
		if (tab == "ENCHANTING") {
			if (loaded && hasJournal && ench.loaded) ench.renderBottomRight(c, y);
			return;
		}
		if (tab == "KNOWLEDGE") {
			if (loaded && hasJournal && sub != "PERKS") renderKnowledgeBottom(c, y);
			return;
		}
		// Alchemy + barra azul + chance
		var rx:Number = FX + FW - 22;
		UMDraw.text(c, "ch", rx - 150, y + 10, 150, 22, "EXTRACTION " + UMDraw.colored(String(Math.round(chance)) + "%", UMDraw.C_TEXT),
			13, UMDraw.C_MUTED, UMDraw.FONT, "right", 2);
		UMDraw.text(c, "lv", rx - 200, y + 10, 40, 22, String(skill), 14, UMDraw.C_TEXT, UMDraw.FONT, "left", 0);
		UMDraw.skillBar(c, rx - 400, y + 14, 190, 13, skillPct);
		UMDraw.text(c, "al", rx - 490, y + 10, 84, 22, "ALCHEMY", 13, UMDraw.C_MUTED, UMDraw.FONT, "right", 2);
	}

	function currentKeys():Array
	{
		if (!loaded || !hasJournal) return [["Tab", "Close"]];
		if (tab == "ALCHEMY" && !hasAlembic) return [["Tab", "Close"]];
		if (tab == "MAGIC") return magic.loaded ? magic.keys() : [["Tab", "Close"]];
		if (tab == "ENCHANTING") return ench.loaded ? ench.keys() : [["Tab", "Close"]];
		if (tab == "KNOWLEDGE") return sub == "PERKS" ? [["Lt/Rt", "Section"], ["Tab", "Close"]] : [["S", "Sort"], ["Lt/Rt", "Section"], ["Tab", "Close"]];
		if (tab == "ALCHEMY") {
			if (sub == "ABSTRACTION") return [["E", "Abstract"], ["R", "x 5"], ["Up/Dn", "Select"], ["Lt/Rt", "Section"], ["Tab", "Close"]];
			if (sub == "INGREDIENTS") return [["E", "Produce"], ["Up/Dn", "Select"], ["Lt/Rt", "Section"], ["Tab", "Close"]];
			return [["E", "Place essence"], ["S", "Synthesize"], ["Up/Dn", "Select"], ["Lt/Rt", "Section"], ["Tab", "Close"]];
		}
		return [["Tab", "Close"]];
	}

	// =====================================================================
	// Corpo
	// =====================================================================

	function bodyY():Number { return FY + TOP_H + SUB_H; }
	function bodyH():Number { return FH - TOP_H - SUB_H - BOT_H; }

	function renderBody():Void
	{
		var c:MovieClip = layer.createEmptyMovieClip("body", 4);
		if (!loaded) {
			gate(c, "Gathering your research...", "");
			return;
		}
		if (!hasJournal) {
			gate(c, "You need a research journal to unravel Magic.", "Sold by court wizards and the mages of Winterhold");
			return;
		}
		if (tab == "ALCHEMY" && !hasAlembic) {
			gate(c, "You need an alembic to practice the alchemical arts.", "Alembics are sold alongside research journals");
			return;
		}
		if (tab == "ALCHEMY") {
			UMDraw.vline(c, FX + LIST_W, bodyY(), bodyY() + bodyH(), UMDraw.C_LINE, 22);
			if (sub == "INGREDIENTS" || sub == "ABSTRACTION") makeSearch(c);
			if (sub == "INGREDIENTS") makeFilterChips(c);
			listClip = c.createEmptyMovieClip("list", 100);
			detailClip = c.createEmptyMovieClip("detail", 101);
			renderListAndDetail();
		} else if (tab == "MAGIC") {
			magic.renderBody(c);
		} else if (tab == "KNOWLEDGE") {
			renderKnowledge(c);
		} else {
			ench.renderBody(c);
		}
	}

	function gate(c:MovieClip, title:String, small:String):Void
	{
		var y:Number = bodyY() + bodyH() / 2 - 40;
		UMDraw.text(c, "g", FX, y, FW, 36, title, 24, UMDraw.C_TEXT, UMDraw.FONT_DISPLAY, "center", 0.5);
		if (small != "") UMDraw.text(c, "gs", FX, y + 42, FW, 22, small, 14, UMDraw.C_MUTED, UMDraw.FONT_LIGHT, "center", 1);
	}

	function renderListAndDetail():Void
	{
		var lc:MovieClip = listClip._parent.createEmptyMovieClip("list", 100);
		var dc:MovieClip = detailClip._parent.createEmptyMovieClip("detail", 101);
		listClip = lc;
		detailClip = dc;
		if (sub == "ABSTRACTION") {
			renderAbsList(lc);
			renderAbsDetail(dc);
		} else if (sub == "INGREDIENTS") {
			renderIngList(lc);
			renderIngDetail(dc);
		} else {
			renderProdList(lc);
			renderProdDetail(dc);
		}
	}

	// ---- busca
	function makeSearch(c:MovieClip):Void
	{
		var x:Number = FX + 16;
		var y:Number = bodyY() + 10;
		var w:Number = sub == "INGREDIENTS" ? 150 : LIST_W - 32;
		var tf:TextField = UMDraw.input(c, "search", x, y, w, 24, 15, UMDraw.C_TEXT);
		tf.text = sub == "INGREDIENTS" ? query : absQuery;
		UMDraw.hline(c, x, x + w, y + 25, UMDraw.C_LINE, 30);
		var hint:TextField = UMDraw.text(c, "searchHint", x + 2, y + 2, w, 22, sub == "INGREDIENTS" ? "Search ingredients" : "Search carried ingredients",
			15, UMDraw.C_FAINT, UMDraw.FONT_LIGHT, "left", 0);
		hint._visible = tf.text == "";
		var self:UMMenu = this;
		tf.onSetFocus = function () { self.searchFocused = true; self.allowText(true); };
		tf.onKillFocus = function () { self.searchFocused = false; self.allowText(false); };
		tf.onChanged = function () {
			hint._visible = this.text == "";
			if (self.sub == "INGREDIENTS") self.query = this.text; else self.absQuery = this.text;
			self.scroll[self.sub] = 0;
			self.renderListAndDetail();
		};
		searchField = tf;
	}

	function makeFilterChips(c:MovieClip):Void
	{
		var opts:Array = [["all", "ALL"], ["studied", "STUDIED"], ["complete", "COMPLETE"]];
		var x:Number = FX + 180;
		var y:Number = bodyY() + 11;
		var self:UMMenu = this;
		for (var i:Number = 0; i < opts.length; i++) {
			var w:Number = String(opts[i][1]).length * 8 + 16;
			var b:MovieClip = c.createEmptyMovieClip("chip" + i, c.getNextHighestDepth());
			b._x = x;
			b._y = y;
			var isOn:Boolean = filter == opts[i][0];
			if (isOn) UMDraw.rect(b, 0, 0, w, 20, UMDraw.C_TEXT, 100);
			else {
				UMDraw.rect(b, 0, 0, w, 20, 0x000000, 1);
				UMDraw.frame(b, 0, 0, w, 20, UMDraw.C_LINE, 30, false);
			}
			UMDraw.text(b, "l", 0, 2, w, 18, opts[i][1], 11, isOn ? UMDraw.C_BG : UMDraw.C_MUTED, UMDraw.FONT, "center", 1.5);
			b["f"] = opts[i][0];
			b.onRelease = function () { self.filter = this["f"]; self.scroll["INGREDIENTS"] = 0; self.renderListAndDetail(); self.redrawChips(); };
			x += w + 6;
		}
	}

	function redrawChips():Void
	{
		var body:MovieClip = layer["body"];
		for (var i:Number = 0; i < 3; i++) body["chip" + i].removeMovieClip();
		makeFilterChips(body);
	}

	// ---- lista genérica com rolagem
	function listTop():Number { return bodyY() + 46; }
	function listRows():Number { return Math.floor((bodyH() - 46 - 30) / ROW_H); }

	function drawListHead(c:MovieClip, left:String, right:String):Void
	{
		UMDraw.text(c, "hl", FX + 18, listTop() - 4, 200, 16, left, 11, UMDraw.C_FAINT, UMDraw.FONT, "left", 2);
		UMDraw.text(c, "hr", FX + LIST_W - 218, listTop() - 4, 200, 16, right, 11, UMDraw.C_FAINT, UMDraw.FONT, "right", 2);
	}

	function ensureVisible(selIndex:Number, total:Number):Number
	{
		var rows:Number = listRows();
		var off:Number = scroll[sub] != undefined ? scroll[sub] : 0;
		if (selIndex >= 0 && followSel) {
			if (selIndex < off) off = selIndex;
			if (selIndex >= off + rows) off = selIndex - rows + 1;
		}
		off = Math.max(0, Math.min(off, Math.max(0, total - rows)));
		scroll[sub] = off;
		return off;
	}

	function makeRow(c:MovieClip, i:Number, y:Number, selected:Boolean, dim:Boolean):MovieClip
	{
		var r:MovieClip = c.createEmptyMovieClip("r" + i, c.getNextHighestDepth());
		r._x = FX;
		r._y = y;
		UMDraw.rect(r, 1, 0, LIST_W - 2, ROW_H, 0xFFFFFF, selected ? 8 : 1);
		if (selected) UMDraw.rect(r, 0, 0, 2, ROW_H, UMDraw.C_TEXT, 100);
		if (dim) r._alpha = 45;
		return r;
	}

	function drawScrollbar(c:MovieClip, off:Number, total:Number):Void
	{
		var rows:Number = listRows();
		if (total <= rows) return;
		var top:Number = listTop() + 14;
		var h:Number = rows * ROW_H;
		var x:Number = FX + LIST_W - 4;
		UMDraw.rect(c, x, top, 2, h, UMDraw.C_LINE, 10);
		var th:Number = Math.max(24, h * rows / total);
		var ty:Number = top + (h - th) * off / (total - rows);
		UMDraw.rect(c, x, ty, 2, th, UMDraw.C_LINE, 60);
	}

	function emptyRow(c:MovieClip, msg:String):Void
	{
		UMDraw.text(c, "empty", FX + 18, listTop() + 18, LIST_W - 36, 22, msg, 15, UMDraw.C_FAINT, UMDraw.FONT_LIGHT, "left", 0);
	}

	function drawPips(c:MovieClip, ing:Object, x:Number, y:Number):Void
	{
		for (var k:Number = 0; k < 4; k++) {
			var isOn:Boolean = known(ing, k);
			UMDraw.pip(c, x + k * 11, y, isOn, isOn ? ess[ing.ess[k]].color : 0);
		}
	}

	// =====================================================================
	// ABSTRACTION
	// =====================================================================

	// telas da aba ALCHEMY: ver UMMenuBase.as

	// =====================================================================
	// Botões
	// =====================================================================

	// Retorna a largura usada
	function button(parent:MovieClip, label:String, x:Number, y:Number, primary:Boolean, enabled:Boolean, action:Function):Number
	{
		var w:Number = label.length * 9.5 + 34;
		var b:MovieClip = parent.createEmptyMovieClip("btn" + parent.getNextHighestDepth(), parent.getNextHighestDepth());
		b._x = x;
		b._y = y;
		if (primary && enabled) {
			UMDraw.rect(b, 0, 0, w, 32, UMDraw.C_TEXT, 100);
		} else {
			UMDraw.rect(b, 0, 0, w, 32, 0x000000, 1);
			UMDraw.frame(b, 0, 0, w, 32, UMDraw.C_LINE, enabled ? 55 : 22, false);
		}
		UMDraw.text(b, "l", 0, 7, w, 22, label, 14, (primary && enabled) ? UMDraw.C_BG : (enabled ? UMDraw.C_TEXT : UMDraw.C_FAINT),
			UMDraw.FONT, "center", 2.5);
		if (enabled) {
			b.onRelease = action;
			b.onRollOver = function () { this._alpha = 82; };
			b.onRollOut = function () { this._alpha = 100; };
		}
		return w;
	}

	// =====================================================================
	// Navegação
	// =====================================================================

	function setTab(name:String):Void
	{
		if (subByTab[tab] != undefined) subByTab[tab] = sub;
		magic.closeModal();
		tab = name;
		if (subByTab[tab] != undefined) sub = subByTab[tab];
		logLines = [];
		render();
	}

	function setSub(name:String):Void
	{
		magic.closeModal();
		sub = name;
		if (subByTab[tab] != undefined) subByTab[tab] = name;
		logLines = [];
		magic.mlog = [];
		flashReg = -1;
		render();
	}

	function cycleSub(dir:Number):Void
	{
		var list:Array = subsOf(tab);
		if (list == null) return;
		var i:Number = 0;
		for (var s:Number = 0; s < list.length; s++) if (list[s] == sub) i = s;
		setSub(list[(i + dir + list.length) % list.length]);
	}

	function moveSelection(dir:Number):Void
	{
		if (tab == "MAGIC" && hasJournal && magic.loaded) { magic.moveSelection(dir); return; }
		if (tab == "ENCHANTING" && hasJournal && ench.loaded && ench.dll) { ench.moveSelection(dir); return; }
		if (tab != "ALCHEMY" || !hasAlembic) return;
		if (sub == "ABSTRACTION") {
			var a:Array = absItems();
			var i:Number = indexByName(a, selAbs);
			i = Math.max(0, Math.min(a.length - 1, i + dir));
			if (a.length > 0) selAbs = a[i].name;
		} else if (sub == "INGREDIENTS") {
			var b:Array = ingItems();
			var j:Number = indexByName(b, selIng);
			j = Math.max(0, Math.min(b.length - 1, j + dir));
			if (b.length > 0) selIng = b[j].name;
			logLines = [];
		} else {
			selEss = Math.max(0, Math.min(ess.length - 1, selEss + dir));
		}
		renderListAndDetail();
	}

	function indexByName(arr:Array, name:String):Number
	{
		for (var i:Number = 0; i < arr.length; i++) if (arr[i].name == name) return i;
		return 0;
	}

	function activate():Void
	{
		if (tab == "MAGIC" && hasJournal && loaded) { magic.activate(); return; }
		if (tab == "ENCHANTING" && hasJournal && ench.loaded) { ench.activate(); return; }
		if (tab != "ALCHEMY" || !hasAlembic || !loaded) return;
		if (sub == "ABSTRACTION") {
			var it:Object = absSelected(absItems());
			if (it != null) act("abstract|" + it.name + "|1");
		} else if (sub == "INGREDIENTS") {
			var g:Object = ingSelected(ingItems());
			if (g != null && knownCount(g) == 4 && producible(g) >= 1) act("produce|" + g.idx + "|1");
		} else {
			placeEssence(selEss);
		}
	}

	function onWheel(delta:Number):Void
	{
		if (tab == "KNOWLEDGE" || listClip == undefined || magic.modal != null) return;
		if (root._xmouse > FX + LIST_W || root._xmouse < FX) return;
		// Só acumula: refazer a lista dentro do evento do mouse (com o cursor sobre as
		// linhas que estavam sendo destruídas) derrubava o jogo ao rolar rápido.
		wheelAccum += delta > 0 ? -3 : 3;
	}

	// Aplica a rolagem acumulada no quadro seguinte, no máximo uma vez por quadro.
	function applyWheel():Void
	{
		var step:Number = wheelAccum;
		wheelAccum = 0;
		if (step == 0 || tab == "KNOWLEDGE" || listClip == undefined) return;
		var off:Number = scroll[sub] != undefined ? scroll[sub] : 0;
		scroll[sub] = Math.max(0, off + step);
		followSel = false; // rola sem puxar de volta para a seleção
		renderListOnly();
		followSel = true;
	}

	// Refaz só a lista (a seleção não muda ao rolar, então o painel de detalhes fica).
	function renderListOnly():Void
	{
		if (tab == "MAGIC") { magic.renderListOnly(); return; }
		if (tab == "ENCHANTING") { ench.renderListOnly(); return; }
		var lc:MovieClip = listClip._parent.createEmptyMovieClip("list", 100);
		listClip = lc;
		if (sub == "ABSTRACTION") renderAbsList(lc);
		else if (sub == "INGREDIENTS") renderIngList(lc);
		else renderProdList(lc);
	}

	function onKey():Void
	{
		if (closing) return;
		var code:Number = Key.getCode();
		var sk = _global["skse"];
		var dx:Number = -1;
		// GetLastKeycode exige 1 argumento (keyUp); sem ele o SKSE dispara uma assertion e o jogo fecha
		if (sk != undefined && sk.GetLastKeycode != undefined) dx = Number(sk.GetLastKeycode(false));

		// O Skyrim traduz as teclas antes de chegarem aqui (visto no log):
		//   ESC e TAB -> 9 ("cancelar"), E -> 13 ("aceitar"), setas -> 37..40.
		// Por isso o código do Flash é o que vale; o dx do SKSE chega atrasado.
		var isClose:Boolean = code == 9 || code == 27;
		var isEnter:Boolean = code == 13;

		if (searchFocused) {
			if (isClose || isEnter) Selection.setFocus(null);
			return;
		}
		// O K (hotkey) é tratado só pelo Papyrus: aqui ele fechava o menu recém-aberto
		// quando a tecla era segurada ou solta devagar.
		if (tab == "MAGIC" && loaded && magic.loaded && magic.onKey(code)) return;   // janelas e atalhos da aba MAGIC
		if (tab == "ENCHANTING" && loaded && ench.loaded && ench.onKey(code)) return;
		if (tab == "KNOWLEDGE" && code == 83) { kSort = kSort == "value" ? "group" : "value"; render(); return; }  // S
		if (isClose) { closeMenu(); return; }                          // ESC ou TAB
		if (code == 37 || code == 81) { cycleSub(-1); return; }        // seta esquerda ou Q
		if (code == 39) { cycleSub(1); return; }                       // seta direita
		if (code == 38) { moveSelection(-1); return; }                 // seta cima
		if (code == 40) { moveSelection(1); return; }                  // seta baixo
		if (isEnter) { activate(); return; }                           // E / Enter
		if (code == 82 && tab == "ALCHEMY" && sub == "ABSTRACTION") {  // R
			var it:Object = absSelected(absItems());
			if (it != null && it.count >= 5) act("abstract|" + it.name + "|5");
			return;
		}
		if (code == 83 && tab == "ALCHEMY" && sub == "PRODUCTION") { synthesize(); return; }  // S
	}
}
