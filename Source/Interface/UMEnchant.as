/*
  Unraveling Magic - aba ENCHANTING do menu (JUICING, CONSUMING, UNRAVEL ENCHANTMENTS).
  Os dados vêm do UM_Enchant (Papyrus) por _root.umEnch; o formato está no topo do UM_Enchant.psc.
  Usa os helpers de layout do UMMenu (listas, botões, barra inferior).
*/
class UMEnchant
{
	var m:UMMenu;
	var loaded:Boolean = false;
	var pending:Array;
	var juice:Number = 0;      // em décimos
	var lvl:Number = 15;
	var pct:Number = 0;
	var hide:Boolean = true;
	var known:Number = 0;
	var total:Number = 0;
	var dll:Boolean = true;
	var gems:Array;
	var items:Array;
	var learned:String = "";
	var elog:Array;
	var selGem:String = "";
	var selItem:String = "";

	static var SUBS:Array = ["JUICING", "CONSUMING", "UNRAVEL ENCHANTMENTS"];
	static var COST:Number = 100;

	function UMEnchant(menu:UMMenu)
	{
		m = menu;
		gems = [];
		items = [];
		elog = [];
	}

	function onData(argList:Object):Void
	{
		var args:Object = argList;
		if (argList.length == 1 && argList[0] instanceof Array) args = argList[0];
		for (var i:Number = 0; i < args.length; i++) {
			var line:String = String(args[i]);
			var up:String = line.toUpperCase();
			if (up == "BEGIN") {
				pending = [];
			} else if (up == "END") {
				var first:Boolean = !loaded;
				if (pending != undefined) apply(pending);
				pending = undefined;
				loaded = true;
				m.busy = false;
				if (m.tab == "ENCHANTING") {
					if (!first && m.listClip != undefined && m.sub != "UNRAVEL ENCHANTMENTS") {
						m.renderTop();
						m.renderBottom();
						renderListAndDetail();
					} else {
						m.render();
					}
				}
			} else if (pending != undefined) {
				pending.push(line);
			}
		}
	}

	function apply(lines:Array):Void
	{
		gems = [];
		items = [];
		var newLog:Array = [];
		for (var i:Number = 0; i < lines.length; i++) {
			var p:Array = String(lines[i]).split("|");
			var k:String = String(p[0]).toUpperCase();
			if (k == "J") {
				juice = Number(p[1]);
				lvl = Number(p[2]);
				pct = Number(p[3]);
				hide = p[4] != "0";
				known = Number(p[5]);
				total = Number(p[6]);
				dll = p[7] != "0";
			} else if (k == "G") {
				gems.push({key: p[1], name: p[2], soul: p[3], count: Number(p[4]), juice: Number(p[5]), xp: Number(p[6]), frag: p[7] == "1", cap: Number(p[8]), black: p[9] == "1"});
			} else if (k == "X") {
				items.push({key: p[1], name: p[2], ench: p[3], known: p[4] == "1", count: Number(p[5]), value: Number(p[6]), kind: Number(p[7])});
			} else if (k == "W") {
				if (p[1] != undefined && p[1] != "") learned = p[1];
			} else if (k == "L") {
				newLog.push(p.slice(1));
			} else if (k == "P") {
				m.playSound(String(p[1]));
			}
		}
		if (newLog.length > 0) elog = newLog;
		gems.sortOn(["juice", "name"], [Array.NUMERIC | Array.DESCENDING, Array.CASEINSENSITIVE]);
		items.sortOn("name", Array.CASEINSENSITIVE);
	}

	// ---- números
	static function jfmt(tenths:Number):String
	{
		var t:Number = Math.round(tenths);
		var s:String = String(Math.floor(t / 10));
		if (t % 10 != 0) s += "." + (t % 10);
		return s;
	}

	// Ícone de cada soul gem: azul cada vez mais forte com o tamanho da gem; a Black em roxo.
	static var PURPLE:Number = 0x9A63F2;
	static function gemColor(g:Object):Number
	{
		if (g.frag) return 0xB9A6D9;
		if (g.black) return PURPLE;
		switch (g.cap) {
			case 1: return 0xBFE2FF;   // Petty
			case 2: return 0x8CC6FF;   // Lesser
			case 3: return 0x58A6FF;   // Common
			case 4: return 0x2F7FF2;   // Greater
			case 5: return 0x1A55E0;   // Grand
		}
		return UMDraw.C_MUTED;
	}

	// ---- teclas e barra inferior
	function keys():Array
	{
		if (!dll) return [["Lt/Rt", "Section"], ["Tab", "Close"]];
		if (m.sub == "JUICING") return [["E", "Juice"], ["R", "x 5"], ["A", "Juice everything"], ["Up/Dn", "Select"], ["Lt/Rt", "Section"], ["Tab", "Close"]];
		if (m.sub == "CONSUMING") return [["E", "Consume"], ["H", "Hide undiscovered"], ["Up/Dn", "Select"], ["Lt/Rt", "Section"], ["Tab", "Close"]];
		return [["E", "Consume juice"], ["Lt/Rt", "Section"], ["Tab", "Close"]];
	}

	function renderBottomRight(c:MovieClip, y:Number):Void
	{
		var rx:Number = UMMenu.FX + UMMenu.FW - 22;
		var jp:Number = Math.min(100, juice / 10 / COST * 100);
		UMDraw.text(c, "jv", rx - 50, y + 10, 50, 22, jfmt(juice), 14, UMDraw.C_TEXT, UMDraw.FONT, "left", 0);
		UMDraw.barC(c, rx - 210, y + 14, 150, 13, jp, UMDraw.JUICE);
		UMDraw.text(c, "jl", rx - 320, y + 10, 104, 22, "SOUL JUICE", 13, UMDraw.C_MUTED, UMDraw.FONT, "right", 2);
		UMDraw.text(c, "ev", rx - 370, y + 10, 40, 22, String(lvl), 14, UMDraw.C_TEXT, UMDraw.FONT, "left", 0);
		UMDraw.barC(c, rx - 530, y + 14, 150, 13, lvl >= 100 ? 100 : pct, UMDraw.PURPLE);
		UMDraw.text(c, "el", rx - 650, y + 10, 114, 22, "ENCHANTING", 13, UMDraw.C_MUTED, UMDraw.FONT, "right", 2);
	}

	// ---- corpo
	function renderBody(c:MovieClip):Void
	{
		if (!loaded) {
			m.gate(c, "Gathering your research...", "");
			return;
		}
		if (!dll) {
			m.gate(c, "The enchanting arts need UnravelingMagic.dll.", "Install the mod's SKSE plugin (SKSE/Plugins/UnravelingMagic.dll) and restart the game");
			return;
		}
		if (m.sub == "UNRAVEL ENCHANTMENTS") {
			renderStage(c);
			return;
		}
		UMDraw.vline(c, UMMenu.FX + UMMenu.LIST_W, m.bodyY(), m.bodyY() + m.bodyH(), UMDraw.C_LINE, 22);
		if (m.sub == "CONSUMING") makeHideChip(c);
		m.listClip = c.createEmptyMovieClip("list", 100);
		m.detailClip = c.createEmptyMovieClip("detail", 101);
		renderListAndDetail();
	}

	function renderListAndDetail():Void
	{
		var lc:MovieClip = m.listClip._parent.createEmptyMovieClip("list", 100);
		var dc:MovieClip = m.detailClip._parent.createEmptyMovieClip("detail", 101);
		m.listClip = lc;
		m.detailClip = dc;
		renderList(lc);
		if (m.sub == "JUICING") detailGem(dc); else detailItem(dc);
	}

	function renderListOnly():Void
	{
		var lc:MovieClip = m.listClip._parent.createEmptyMovieClip("list", 100);
		m.listClip = lc;
		renderList(lc);
	}

	function renderList(c:MovieClip):Void
	{
		if (m.sub == "JUICING") listGems(c); else listItems(c);
	}

	function x0():Number { return UMMenu.FX + UMMenu.LIST_W + 30; }
	function w0():Number { return UMMenu.FW - UMMenu.LIST_W - 60; }

	function title(c:MovieClip, t:String, subline:String):Void
	{
		var y:Number = m.bodyY() + 18;
		UMDraw.text(c, "t", x0(), y, w0(), 40, UMDraw.esc(t), 30, UMDraw.C_TEXT, UMDraw.FONT_DISPLAY, "left", 0.5);
		UMDraw.text(c, "st", x0(), y + 40, w0(), 18, subline, 13, UMDraw.C_MUTED, UMDraw.FONT, "left", 2);
	}

	function stat(c:MovieClip, name:String, x:Number, y:Number, k:String, v:String, foot:String):Void
	{
		UMDraw.text(c, name + "k", x, y, 200, 16, k, 11, UMDraw.C_FAINT, UMDraw.FONT, "left", 2);
		UMDraw.text(c, name + "v", x, y + 15, 200, 30, v, 22, UMDraw.C_TEXT, UMDraw.FONT_LIGHT, "left", 0);
		if (foot != "") UMDraw.text(c, name + "f", x, y + 44, 200, 16, foot, 10, UMDraw.C_FAINT, UMDraw.FONT, "left", 1.5);
	}

	function drawLog(c:MovieClip, x:Number, y:Number, w:Number):Void
	{
		if (elog.length == 0) return;
		UMDraw.vline(c, x, y, y + elog.length * 21 + 4, UMDraw.C_LINE, 22);
		for (var i:Number = 0; i < elog.length; i++) {
			var p:Array = elog[i];
			var kind:String = String(p[0]).toUpperCase();
			var t:String = UMDraw.esc(p[1] != undefined ? p[1] : "");
			if (kind == "GOOD") t = UMDraw.colored(t, UMDraw.C_OK);
			else if (kind == "BAD") t = UMDraw.colored(t, UMDraw.C_DANGER);
			else if (kind == "GOLD") t = "<i>" + UMDraw.colored(t, UMDraw.C_ACCENT) + "</i>";
			UMDraw.text(c, "el" + i, x + 14, y + 2 + i * 21, w - 14, 22, t, 15, UMDraw.C_MUTED, UMDraw.FONT_LIGHT, "left", 0.3);
		}
	}

	// =====================================================================
	// JUICING
	// =====================================================================

	function selectedGem():Object
	{
		for (var i:Number = 0; i < gems.length; i++) if (gems[i].key == selGem) return gems[i];
		if (gems.length > 0) {
			selGem = gems[0].key;
			return gems[0];
		}
		return null;
	}

	function listGems(c:MovieClip):Void
	{
		var sel:Object = selectedGem();
		m.drawListHead(c, "FILLED SOUL GEM", "CARRIED");
		if (gems.length == 0) {
			m.emptyRow(c, "You carry no filled soul gems.");
			return;
		}
		var selIndex:Number = -1;
		for (var s:Number = 0; s < gems.length; s++) if (gems[s] == sel) selIndex = s;
		var off:Number = m.ensureVisible(selIndex, gems.length);
		var rows:Number = m.listRows();
		var self:UMEnchant = this;
		for (var i:Number = off; i < Math.min(gems.length, off + rows); i++) {
			var g:Object = gems[i];
			var y:Number = m.listTop() + 14 + (i - off) * UMMenu.ROW_H;
			var r:MovieClip = m.makeRow(c, i, y, g == sel, false);
			var col:Number = g == sel ? UMDraw.C_TEXT : UMDraw.C_MUTED;
			UMDraw.gem(r, 26, UMMenu.ROW_H / 2, 8, gemColor(g), g.frag);
			UMDraw.text(r, "n", 44, 3, 260, 22, UMDraw.esc(g.name), 16, col, UMDraw.FONT_LIGHT, "left", 0.3);
			UMDraw.text(r, "c", 300, 4, 60, 22, String(g.count), 15, col, UMDraw.FONT_LIGHT, "right", 0);
			r["k"] = g.key;
			r.onRelease = function () { self.selGem = this["k"]; self.renderListAndDetail(); };
		}
		m.drawScrollbar(c, off, gems.length);
	}

	function detailGem(c:MovieClip):Void
	{
		var g:Object = selectedGem();
		var x:Number = x0();
		var w:Number = w0();
		if (g == null) {
			UMDraw.text(c, "e", x, m.bodyY() + 30, w, 22, "You carry no filled soul gems or fragments.", 16, UMDraw.C_MUTED, UMDraw.FONT_LIGHT, "left", 0);
			drawLog(c, x, m.bodyY() + 70, w);
			return;
		}
		title(c, g.name, g.frag ? "A SHARD STILL HUMMING WITH POWER" : (String(g.soul).toUpperCase() + " SOUL INSIDE  ·  REWARDS FOLLOW THE SOUL, NOT THE GEM"));
		var y:Number = m.bodyY() + 92;
		stat(c, "s1", x, y, "SOUL JUICE EACH", "+" + g.juice, "");
		stat(c, "s2", x + 200, y, "ENCHANTING XP EACH", "+" + g.xp, "");
		stat(c, "s3", x + 400, y, "CARRIED", String(g.count), "");
		y += 64;
		var self:UMEnchant = this;
		var key:String = g.key;
		var bx:Number = x;
		bx += m.button(c, "JUICE", bx, y, true, true, function () { self.m.act("e|juice|" + key + "|1"); }) + 10;
		bx += m.button(c, "X 5", bx, y, false, g.count >= 5, function () { self.m.act("e|juice|" + key + "|5"); }) + 10;
		bx += m.button(c, "ALL (" + g.count + ")", bx, y, false, true, function () { self.m.act("e|juice|" + key + "|-1"); }) + 10;
		m.button(c, "JUICE EVERYTHING", bx, y, false, true, function () { self.m.act("e|juiceall"); });
		y += 46;
		var tj:Number = 0;
		var tx:Number = 0;
		for (var i:Number = 0; i < gems.length; i++) {
			tj += gems[i].juice * gems[i].count;
			tx += gems[i].xp * gems[i].count;
		}
		UMDraw.text(c, "tot", x, y, w, 20, "Everything listed: +" + tj + " juice  ·  +" + tx + " Enchanting XP", 14, UMDraw.C_MUTED, UMDraw.FONT_LIGHT, "left", 0.3);
		y += 30;
		UMDraw.fadeRule(c, x, y, w);
		drawLog(c, x, y + 14, w);
	}

	// =====================================================================
	// CONSUMING
	// =====================================================================

	function visibleItems():Array
	{
		var out:Array = [];
		for (var i:Number = 0; i < items.length; i++) if (!hide || items[i].known) out.push(items[i]);
		return out;
	}

	function selectedItem(list:Array):Object
	{
		for (var i:Number = 0; i < list.length; i++) if (list[i].key == selItem) return list[i];
		if (list.length > 0) {
			selItem = list[0].key;
			return list[0];
		}
		return null;
	}

	function makeHideChip(c:MovieClip):Void
	{
		var label:String = "HIDE UNDISCOVERED ENCHANTMENTS";   // ligado = chip preenchido
		var w:Number = label.length * 7.6 + 18;
		var b:MovieClip = c.createEmptyMovieClip("hideChip", c.getNextHighestDepth());
		b._x = UMMenu.FX + 16;
		b._y = m.bodyY() + 11;
		if (hide) UMDraw.rect(b, 0, 0, w, 20, UMDraw.C_TEXT, 100);
		else {
			UMDraw.rect(b, 0, 0, w, 20, 0x000000, 1);
			UMDraw.frame(b, 0, 0, w, 20, UMDraw.C_LINE, 30, false);
		}
		UMDraw.text(b, "l", 0, 2, w, 18, label, 11, hide ? UMDraw.C_BG : UMDraw.C_MUTED, UMDraw.FONT, "center", 1.5);
		var self:UMEnchant = this;
		b.onRelease = function () { self.toggleHide(); };
	}

	function toggleHide():Void
	{
		hide = !hide;
		m.send("e|hide|" + (hide ? "1" : "0"));   // só grava a preferência; o menu já redesenha
		m.render();
	}

	function listItems(c:MovieClip):Void
	{
		var list:Array = visibleItems();
		var sel:Object = selectedItem(list);
		m.drawListHead(c, "ENCHANTED ITEM", "VALUE  ·  CARRIED");
		if (list.length == 0) {
			m.emptyRow(c, items.length > 0 ? "Every enchanted item you carry holds an unknown enchantment." : "You carry no enchanted items.");
			return;
		}
		var selIndex:Number = -1;
		for (var s:Number = 0; s < list.length; s++) if (list[s] == sel) selIndex = s;
		var off:Number = m.ensureVisible(selIndex, list.length);
		var rows:Number = m.listRows();
		var self:UMEnchant = this;
		for (var i:Number = off; i < Math.min(list.length, off + rows); i++) {
			var it:Object = list[i];
			var y:Number = m.listTop() + 14 + (i - off) * UMMenu.ROW_H;
			var r:MovieClip = m.makeRow(c, i, y, it == sel, false);
			var col:Number = it == sel ? UMDraw.C_TEXT : UMDraw.C_MUTED;
			UMDraw.itemIcon(r, 18, 6, 15, it.kind, UMDraw.C_MUTED);
			UMDraw.text(r, "n", 42, 3, 220, 22, UMDraw.esc(it.name), 16, col, UMDraw.FONT_LIGHT, "left", 0.3);
			UMDraw.text(r, "v", 250, 4, 60, 22, String(it.value), 15, col, UMDraw.FONT_LIGHT, "right", 0);
			if (it.known) UMDraw.text(r, "c", 316, 4, 46, 22, String(it.count), 15, col, UMDraw.FONT_LIGHT, "right", 0);
			else UMDraw.text(r, "c", 300, 5, 62, 18, "NEW · " + it.count, 10, UMDraw.C_ACCENT, UMDraw.FONT, "right", 1.5);
			r["k"] = it.key;
			r.onRelease = function () { self.selItem = this["k"]; self.renderListAndDetail(); };
		}
		m.drawScrollbar(c, off, list.length);
		var hidden:Number = items.length - list.length;
		if (hidden > 0) {
			UMDraw.text(c, "hid", UMMenu.FX + 18, m.bodyY() + m.bodyH() - 26, UMMenu.LIST_W - 36, 18,
				hidden + " item" + (hidden > 1 ? "s" : "") + " hidden: undiscovered enchantment" + (hidden > 1 ? "s" : "") + ".", 12, UMDraw.C_FAINT, UMDraw.FONT, "left", 1);
		}
	}

	function detailItem(c:MovieClip):Void
	{
		var list:Array = visibleItems();
		var it:Object = selectedItem(list);
		var x:Number = x0();
		var w:Number = w0();
		if (it == null) {
			UMDraw.text(c, "e", x, m.bodyY() + 30, w, 22, items.length > 0 ? "Uncheck \"Hide undiscovered enchantments\" to see the rest." : "You carry no enchanted items.",
				16, items.length > 0 ? 0xC9A8F5 : UMDraw.C_MUTED, UMDraw.FONT_LIGHT, "left", 0);
			drawLog(c, x, m.bodyY() + 70, w);
			return;
		}
		title(c, it.name, (it.kind == 0 ? "WEAPON" : "APPAREL") + "  ·  " + String(it.ench).toUpperCase() + "  ·  "
			+ (it.known ? "KNOWN ENCHANTMENT" : UMDraw.colored("UNDISCOVERED ENCHANTMENT", UMDraw.C_ACCENT)));
		var y:Number = m.bodyY() + 92;
		stat(c, "s1", x, y, "SOUL JUICE", "+" + jfmt(it.value * 0.5), "5% OF VALUE");
		stat(c, "s2", x + 200, y, "ENCHANTING XP", "+" + it.value, "EQUAL TO VALUE");
		stat(c, "s3", x + 400, y, "CARRIED", String(it.count), "");
		y += 72;
		if (!it.known) {
			UMDraw.para(c, "warn", x, y, w, 40, UMDraw.colored("You have not learned " + UMDraw.esc(it.ench) + " yet. Disenchant this item at an Arcane Enchanter instead to learn it, or consume it and lose the chance.", UMDraw.C_ACCENT), 14, UMDraw.C_ACCENT);
			y += 44;
		}
		var self:UMEnchant = this;
		var key:String = it.key;
		var bx:Number = x;
		bx += m.button(c, "CONSUME", bx, y, true, true, function () { self.m.act("e|consume|" + key + "|1"); }) + 10;
		m.button(c, "ALL (" + it.count + ")", bx, y, false, it.count >= 2, function () { self.m.act("e|consume|" + key + "|-1"); });
		y += 46;
		UMDraw.fadeRule(c, x, y, w);
		drawLog(c, x, y + 14, w);
	}

	// =====================================================================
	// UNRAVEL ENCHANTMENTS
	// =====================================================================

	function renderStage(c:MovieClip):Void
	{
		var cx:Number = UMMenu.FX + UMMenu.FW / 2;
		var y:Number = m.bodyY() + 40;
		var done:Boolean = total > 0 && known >= total;
		var can:Boolean = !done && juice >= COST * 10;
		UMDraw.text(c, "lead", UMMenu.FX, y, UMMenu.FW, 24, "Drink " + COST + " Soul Juice and let it whisper one enchantment you have never known.",
			17, UMDraw.C_MUTED, UMDraw.FONT_LIGHT, "center", 0.3);
		y += 50;
		var self:UMEnchant = this;
		var bw:Number = 300;
		var b:MovieClip = c.createEmptyMovieClip("big", c.getNextHighestDepth());
		b._x = cx - bw / 2;
		b._y = y;
		UMDraw.haloTint(b, -30, -14, bw + 60, 84, can, [0xB07CF2, 0x6A3CB4, 0x2A1650, 0x2A1650]);
		UMDraw.rect(b, 0, 0, bw, 56, can ? 0x2A1A40 : 0x000000, can ? 90 : 30);
		UMDraw.frame(b, 0, 0, bw, 56, can ? 0xC9A8F5 : UMDraw.C_LINE, can ? 90 : 30, false);
		UMDraw.text(b, "l", 0, 15, bw, 30, "CONSUME JUICE", 20, can ? UMDraw.C_TEXT : UMDraw.C_FAINT, UMDraw.FONT, "center", 4);
		if (can) {
			b.onRelease = function () { self.m.act("e|drink"); };
			b.onRollOver = function () { this._alpha = 85; };
			b.onRollOut = function () { this._alpha = 100; };
		}
		y += 76;
		var note:String = done ? "The juice already taught you everything."
			: (juice < COST * 10 ? "You need " + jfmt(COST * 10 - juice) + " more Soul Juice." : "Costs " + COST + " Soul Juice.");
		UMDraw.text(c, "note", UMMenu.FX, y, UMMenu.FW, 22, note, 14, UMDraw.C_FAINT, UMDraw.FONT, "center", 1);
		y += 40;
		var mw:Number = 420;
		var mx:Number = cx - mw / 2;
		UMDraw.text(c, "jl", mx, y - 3, 110, 20, "SOUL JUICE", 12, UMDraw.C_MUTED, UMDraw.FONT, "left", 2);
		UMDraw.barC(c, mx + 112, y, 240, 13, Math.min(100, juice / 10 / COST * 100), UMDraw.JUICE);
		UMDraw.text(c, "jv", mx + 362, y - 3, 60, 20, jfmt(juice), 13, UMDraw.C_TEXT, UMDraw.FONT, "left", 0);
		y += 26;
		UMDraw.text(c, "kn", UMMenu.FX, y, UMMenu.FW, 20, "ENCHANTMENTS KNOWN " + known + " / " + total, 12, UMDraw.C_FAINT, UMDraw.FONT, "center", 2);
		y += 40;
		if (learned != "") {
			UMDraw.text(c, "lr", UMMenu.FX, y, UMMenu.FW, 40, UMDraw.esc(learned), 30, 0xC9A8F5, UMDraw.FONT_DISPLAY, "center", 1);
			y += 52;
		}
		drawLog(c, cx - 260, y, 520);
	}

	// =====================================================================
	// Navegação
	// =====================================================================

	function moveSelection(dir:Number):Void
	{
		if (m.sub == "JUICING") {
			selectedGem();
			var i:Number = 0;
			for (var s:Number = 0; s < gems.length; s++) if (gems[s].key == selGem) i = s;
			i = Math.max(0, Math.min(gems.length - 1, i + dir));
			if (gems.length > 0) selGem = gems[i].key;
		} else if (m.sub == "CONSUMING") {
			var list:Array = visibleItems();
			selectedItem(list);
			var j:Number = 0;
			for (var t:Number = 0; t < list.length; t++) if (list[t].key == selItem) j = t;
			j = Math.max(0, Math.min(list.length - 1, j + dir));
			if (list.length > 0) selItem = list[j].key;
		} else {
			return;
		}
		renderListAndDetail();
	}

	function activate():Void
	{
		if (!dll) return;
		if (m.sub == "JUICING") {
			var g:Object = selectedGem();
			if (g != null) m.act("e|juice|" + g.key + "|1");
		} else if (m.sub == "CONSUMING") {
			var it:Object = selectedItem(visibleItems());
			if (it != null) m.act("e|consume|" + it.key + "|1");
		} else if (juice >= COST * 10 && known < total) {
			m.act("e|drink");
		}
	}

	// Teclas próprias da aba. Retorna true se tratou.
	function onKey(code:Number):Boolean
	{
		if (!dll) return false;
		if (code == 82 && m.sub == "JUICING") {           // R
			var g:Object = selectedGem();
			if (g != null && g.count >= 5) m.act("e|juice|" + g.key + "|5");
			return true;
		}
		if (code == 65 && m.sub == "JUICING") {           // A
			if (gems.length > 0) m.act("e|juiceall");
			return true;
		}
		if (code == 72 && m.sub == "CONSUMING") {         // H
			toggleHide();
			return true;
		}
		return false;
	}
}
