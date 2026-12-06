/*
  Unraveling Magic - campos do menu e telas da aba ALCHEMY (listas e detalhes).
  O UMMenu estende esta classe; dividida em duas para cada classe ficar abaixo de 32 KB de bytecode.
  Os mÃ©todos vazios no fim sÃ£o implementados no UMMenu.
*/
class UMMenuBase
{
	var root:MovieClip;
	var layer:MovieClip;
	// ---- estado vindo do Papyrus
	var loaded:Boolean = false;
	var pending:Array;
	var mystery:Number = 0;
	var skill:Number = 0;
	var skillPct:Number = 0;
	var chance:Number = 40;
	var hasJournal:Boolean = true;
	var hasAlembic:Boolean = true;
	var knowMax:Number = 100;
	var mysteryCost:Number = 4;
	var ess:Array;     // {name, count, tags, color}
	var ings:Array;    // {idx, name, ess:[n,n,n,n], disc, studied}
	var ingByIdx:Object;
	var inv:Array;     // {idx, name, count, reg}
	var know:Array;    // {tag, value}
	var perkOff:Object; // perks desligados no menu: perkOff["AIMED|100"] = true (vem da DLL)
	var perkGot:Boolean = false; // a DLL já mandou a lista nesta abertura
	var perkAsks:Number = 0;
	var perkAskFrame:Number = 0;
	var logLines:Array;
	var flashReg:Number = -1;
	var flashBits:Number = 0;
	// ---- estado da interface
	var tab:String = "ALCHEMY";
	var sub:String = "ABSTRACTION";
	var selAbs:String = "";
	var selIng:String = "";
	var selEss:Number = 0;
	var slots:Array;
	var filter:String = "all";
	var query:String = "";
	var absQuery:String = "";
	var scroll:Object;
	var searchFocused:Boolean = false;
	var followSel:Boolean = true;
	var wheelAccum:Number = 0;
	var closing:Boolean = false;
	var textInputOn:Boolean = false;
	var frame:Number = 0;
	var gotData:Boolean = false;
	var readySent:Number = 0;
	var lastReady:Number = 0;
	var busy:Boolean = false;
	var busySince:Number = 0;
	var fresh:Boolean = false;
	var fullCount:Number = 0;
	var carriedMap:Object;
	var pendingDelta:Boolean = false;
	var dataRev:Number = 0;
	var absCache:Array;
	var absCacheKey:String = "";
	var ingCache:Array;
	var ingCacheKey:String = "";
	var keyListener:Object;
	var mouseListener:Object;
	var magic:UMMagic;
	var ench:UMEnchant;
	var kSort:String = "group";
	var subByTab:Object;
	// ---- clips da área de lista (refeitos sem perder o foco da busca)
	var listClip:MovieClip;
	var detailClip:MovieClip;
	var searchField:TextField;

	function UMMenuBase() { }

	// As listas filtradas ficam guardadas até os dados, a busca ou o filtro mudarem.
	function absItems():Array
	{
		var cacheKey:String = dataRev + "|" + absQuery;
		if (absCacheKey == cacheKey && absCache != undefined) return absCache;
		absCache = absItemsCompute();
		absCacheKey = cacheKey;
		return absCache;
	}

	function absItemsCompute():Array
	{
		var q:String = absQuery.toLowerCase();
		var out:Array = [];
		for (var i:Number = 0; i < inv.length; i++) {
			if (inv[i].count > 0 && (q == "" || String(inv[i].name).toLowerCase().indexOf(q) >= 0)) out.push(inv[i]);
		}
		return out;
	}

	// Posição do item selecionado na lista. Quando ele some (abstraído até acabar), a seleção vai
	// para o item que ficou no mesmo lugar (o seguinte) ou, se era o último, para o anterior.
	var selAbsPos:Number = 0;
	function absSelected(items:Array):Object
	{
		for (var i:Number = 0; i < items.length; i++) {
			if (items[i].name == selAbs) {
				selAbsPos = i;
				return items[i];
			}
		}
		if (items.length > 0) {
			var p:Number = Math.max(0, Math.min(items.length - 1, selAbsPos));
			selAbsPos = p;
			selAbs = items[p].name;
			return items[p];
		}
		return null;
	}

	function renderAbsList(c:MovieClip):Void
	{
		var items:Array = absItems();
		var sel:Object = absSelected(items);
		drawListHead(c, "INGREDIENT", "CARRIED  ·  KNOWN");
		if (items.length == 0) {
			emptyRow(c, absQuery != "" ? "No carried ingredient matches." : "You carry no alchemical ingredients.");
			return;
		}
		var selIndex:Number = -1;
		for (var s:Number = 0; s < items.length; s++) if (items[s] == sel) selIndex = s;
		var off:Number = ensureVisible(selIndex, items.length);
		var rows:Number = listRows();
		var self:UMMenuBase = this;
		for (var i:Number = off; i < Math.min(items.length, off + rows); i++) {
			var it:Object = items[i];
			var y:Number = listTop() + 14 + (i - off) * UMMenu.ROW_H;
			var r:MovieClip = makeRow(c, i, y, it == sel, false);
			var col:Number = it == sel ? UMDraw.C_TEXT : UMDraw.C_MUTED;
			UMDraw.text(r, "n", 18, 3, 230, 22, UMDraw.esc(it.name), 16, col, UMDraw.FONT_LIGHT, "left", 0.3);
			UMDraw.text(r, "c", 240, 4, 50, 22, String(it.count), 15, col, UMDraw.FONT_LIGHT, "right", 0);
			if (it.reg >= 0 && ingByIdx[String(it.reg)] != undefined) drawPips(r, ingByIdx[String(it.reg)], 312, UMMenu.ROW_H / 2);
			else UMDraw.text(r, "u", 296, 5, 70, 18, "UNKNOWN", 10, UMDraw.C_ACCENT, UMDraw.FONT, "right", 1.5);
			r["nm"] = it.name;
			r.onRelease = function () { self.selAbs = this["nm"]; self.renderListAndDetail(); };
		}
		drawScrollbar(c, off, items.length);
	}

	function renderAbsDetail(c:MovieClip):Void
	{
		var items:Array = absItems();
		var it:Object = absSelected(items);
		var x:Number = UMMenu.FX + UMMenu.LIST_W + 30;
		var w:Number = UMMenu.FW - UMMenu.LIST_W - 60;
		var y:Number = bodyY() + 22;
		if (it == null) return;
		var ing:Object = it.reg >= 0 ? ingByIdx[String(it.reg)] : null;
		UMDraw.text(c, "t", x, y, w, 40, UMDraw.esc(it.name), 30, UMDraw.C_TEXT, UMDraw.FONT_DISPLAY, "left", 0.5);
		UMDraw.text(c, "st", x, y + 40, w, 18, ing != null ? (knownCount(ing) + " OF 4 ESSENCES ABSTRACTED") : "UNREGISTERED SUBSTANCE",
			13, UMDraw.C_MUTED, UMDraw.FONT, "left", 2);
		y += 72;
		if (ing != null) {
			drawEssCards(c, ing, x, y, w, false, flashReg == ing.idx ? flashBits : 0);
			y += 128;
		} else {
			UMDraw.para(c, "un", x, y, w, 50, "Its pattern matches nothing in your research. Abstracting it yields no experience, but each essence roll may condense into Essence of Mystery.", 15, UMDraw.C_MUTED);
			y += 60;
		}
		stat(c, "s1", x, y, "SUCCESS PER ESSENCE", String(Math.round(chance)) + "%");
		stat(c, "s2", x + 200, y, "CARRIED", String(it.count));
		y += 58;
		var self:UMMenuBase = this;
		var nm:String = it.name; // as ações usam o nome (a lista pode mudar durante a releitura)
		var bx:Number = x;
		bx += button(c, "ABSTRACT", bx, y, true, fresh, function () { self.act("abstract|" + nm + "|1"); }) + 10;
		bx += button(c, "X 5", bx, y, false, fresh && it.count >= 5, function () { self.act("abstract|" + nm + "|5"); }) + 10;
		button(c, "ALL (" + it.count + ")", bx, y, false, fresh, function () { self.act("abstract|" + nm + "|-1"); });
		y += 46;
		UMDraw.fadeRule(c, x, y, w);
		drawLog(c, x, y + 14, w);
	}

	function stat(c:MovieClip, name:String, x:Number, y:Number, k:String, v:String):Void
	{
		UMDraw.text(c, name + "k", x, y, 200, 16, k, 11, UMDraw.C_FAINT, UMDraw.FONT, "left", 2);
		UMDraw.text(c, name + "v", x, y + 15, 200, 30, v, 22, UMDraw.C_TEXT, UMDraw.FONT_LIGHT, "left", 0);
	}

	function drawEssCards(c:MovieClip, ing:Object, x:Number, y:Number, w:Number, showCounts:Boolean, flash:Number):Void
	{
		var gap:Number = 10;
		var cw:Number = (w - gap * 3) / 4;
		var ch:Number = showCounts ? 122 : 112;
		for (var k:Number = 0; k < 4; k++) {
			var cx:Number = x + k * (cw + gap);
			var isOn:Boolean = known(ing, k);
			var e:Object = essOf(ing, k);
			var hl:Boolean = ((flash >> k) & 1) == 1;
			UMDraw.rect(c, cx, y, cw, ch, hl ? UMDraw.C_ACCENT : 0x000000, hl ? 16 : 25);
			UMDraw.frame(c, cx, y, cw, ch, hl ? UMDraw.C_ACCENT : UMDraw.C_LINE, hl ? 90 : 22, false);
			UMDraw.glyph(c, isOn ? e.name : "Mystery", cx + cw / 2 - 21, y + 16, 42, isOn ? e.color : UMDraw.C_FAINT, isOn ? 100 : 45);
			UMDraw.text(c, "en" + k, cx, y + 68, cw, 18, isOn ? String(e.name).toUpperCase() : "UNKNOWN", 13,
				isOn ? e.color : UMDraw.C_FAINT, UMDraw.FONT, "center", 2);
			if (showCounts && isOn) {
				UMDraw.text(c, "ec" + k, cx, y + 90, cw, 16, "CARRIED " + e.count, 11, e.count < 1 ? UMDraw.C_DANGER : UMDraw.C_MUTED,
					UMDraw.FONT, "center", 1.5);
			}
		}
	}

	// Essência do slot k de um ingrediente. Se o índice não existir na lista do menu, mostra "?"
	// (em vez de "UNDEFINED") e anota no log do SKSE uma vez por ingrediente/slot, para diagnóstico.
	var badEss:Object;
	function essOf(ing:Object, k:Number):Object
	{
		var e:Object = ess[ing.ess[k]];
		if (e != undefined) return e;
		if (badEss == undefined) badEss = {};
		var key:String = ing.idx + "|" + k;
		if (badEss[key] == undefined) {
			badEss[key] = true;
			log("missing essence: ingredient " + ing.idx + " '" + ing.name + "' slot " + k + ", ess=" + ing.ess.join(",") + ", disc=" + ing.disc + ", essences in menu=" + ess.length);
		}
		return {name: "?", count: 0, tags: [], color: UMDraw.C_MUTED};
	}

	function drawLog(c:MovieClip, x:Number, y:Number, w:Number):Void
	{
		if (logLines.length == 0) return;
		UMDraw.vline(c, x, y, y + logLines.length * 21 + 4, UMDraw.C_LINE, 22);
		for (var i:Number = 0; i < logLines.length; i++) {
			UMDraw.text(c, "log" + i, x + 14, y + 2 + i * 21, w - 14, 22, logHtml(logLines[i]), 15, UMDraw.C_MUTED, UMDraw.FONT_LIGHT, "left", 0.3);
		}
	}

	function logHtml(p:Array):String
	{
		var kind:String = String(p[0]).toUpperCase();
		if (kind == "ESS") return UMDraw.colored("+" + p[2] + " ESSENCE OF ", UMDraw.C_OK) + essUpper(Number(p[1]));
		if (kind == "GOOD") return UMDraw.colored(UMDraw.esc(p[1]), UMDraw.C_OK);
		if (kind == "BAD") return UMDraw.colored(UMDraw.esc(p[1]), UMDraw.C_DANGER);
		if (kind == "GOLD") return UMDraw.colored(UMDraw.esc(p[1]), UMDraw.C_ACCENT);
		if (kind == "LEARN") return "<i>" + UMDraw.colored("You've learned a little more about magic.", UMDraw.C_ACCENT) + "</i>";
		if (kind == "MYST") return UMDraw.colored("Essence of Mystery +" + p[1], UMDraw.C_ACCENT);
		if (kind == "DISC") {
			var ids:Array = String(p[1]).split(",");
			var s:String = UMDraw.colored("Discovered: ", UMDraw.C_ACCENT);
			for (var i:Number = 0; i < ids.length; i++) s += (i > 0 ? ", " : "") + essUpper(Number(ids[i]));
			return s;
		}
		if (kind == "CONS") {
			var cs:Array = String(p[1]).split(",");
			var o:String = "Consumed: ";
			for (var j:Number = 0; j < cs.length; j++) o += (j > 0 ? ", " : "") + essUpper(Number(cs[j])) + " x " + p[2];
			return o;
		}
		return UMDraw.esc(p[1] != undefined ? p[1] : "");
	}

	// =====================================================================
	// INGREDIENTS
	// =====================================================================

	function ingItems():Array
	{
		var cacheKey:String = dataRev + "|" + query + "|" + filter;
		if (ingCacheKey == cacheKey && ingCache != undefined) return ingCache;
		ingCache = ingItemsCompute();
		ingCacheKey = cacheKey;
		return ingCache;
	}

	function ingItemsCompute():Array
	{
		var q:String = query.toLowerCase();
		var out:Array = [];
		for (var i:Number = 0; i < ings.length; i++) {
			var g:Object = ings[i];
			if (q != "" && String(g.name).toLowerCase().indexOf(q) < 0) continue;
			if (filter == "studied" && !g.studied) continue;
			if (filter == "complete" && knownCount(g) < 4) continue;
			out.push(g);
		}
		return out;
	}

	function ingSelected(items:Array):Object
	{
		for (var i:Number = 0; i < items.length; i++) if (items[i].name == selIng) return items[i];
		if (items.length > 0) {
			selIng = items[0].name;
			return items[0];
		}
		return null;
	}

	function renderIngList(c:MovieClip):Void
	{
		var items:Array = ingItems();
		var sel:Object = ingSelected(items);
		var full:Number = fullCount;
		drawListHead(c, items.length + " INGREDIENTS", "ABSTRACTED " + full + "/" + ings.length);
		if (items.length == 0) {
			emptyRow(c, "No ingredient matches.");
			return;
		}
		var selIndex:Number = -1;
		for (var s:Number = 0; s < items.length; s++) if (items[s] == sel) selIndex = s;
		var off:Number = ensureVisible(selIndex, items.length);
		var rows:Number = listRows();
		var self:UMMenuBase = this;
		for (var i:Number = off; i < Math.min(items.length, off + rows); i++) {
			var g:Object = items[i];
			var y:Number = listTop() + 14 + (i - off) * UMMenu.ROW_H;
			var r:MovieClip = makeRow(c, i, y, g == sel, false);
			UMDraw.text(r, "n", 18, 3, 270, 22, UMDraw.esc(g.name), 16, g == sel ? UMDraw.C_TEXT : UMDraw.C_MUTED, UMDraw.FONT_LIGHT, "left", 0.3);
			drawPips(r, g, 312, UMMenu.ROW_H / 2);
			r["nm"] = g.name;
			r.onRelease = function () { self.selIng = this["nm"]; self.logLines = []; self.renderListAndDetail(); };
		}
		drawScrollbar(c, off, items.length);
	}

	function renderIngDetail(c:MovieClip):Void
	{
		var g:Object = ingSelected(ingItems());
		if (g == null) return;
		var x:Number = UMMenu.FX + UMMenu.LIST_W + 30;
		var w:Number = UMMenu.FW - UMMenu.LIST_W - 60;
		var y:Number = bodyY() + 22;
		var kc:Number = knownCount(g);
		UMDraw.text(c, "t", x, y, w, 40, UMDraw.esc(g.name), 30, UMDraw.C_TEXT, UMDraw.FONT_DISPLAY, "left", 0.5);
		UMDraw.text(c, "st", x, y + 40, w, 18, kc == 4 ? "FULLY ABSTRACTED" : (g.studied ? "PARTIALLY ABSTRACTED" : "NOT YET STUDIED"),
			13, UMDraw.C_MUTED, UMDraw.FONT, "left", 2);
		y += 72;
		drawEssCards(c, g, x, y, w, true, 0);
		y += 136;
		if (kc == 4) {
			var can:Number = producible(g);
			var self:UMMenuBase = this;
			var idx:Number = g.idx;
			var bx:Number = x;
			bx += button(c, "PRODUCE", bx, y, true, fresh && can >= 1, function () { self.act("produce|" + idx + "|1"); }) + 10;
			bx += button(c, "MAX (" + can + ")", bx, y, false, fresh && can >= 2, function () { self.act("produce|" + idx + "|-1"); }) + 14;
			UMDraw.text(c, "pc", bx, y + 6, w - (bx - x), 22,
				can < 1 ? "Missing essences to produce this ingredient." : ("You can produce " + can + ". Carried: " + carried(g.name)),
				14, can < 1 ? UMDraw.C_DANGER : UMDraw.C_MUTED, UMDraw.FONT_LIGHT, "left", 0.5);
			y += 44;
		}
		if (logLines.length > 0) {
			drawLog(c, x, y, w);
			y += logLines.length * 21 + 14;
		}
		UMDraw.text(c, "kh", x, y, w, 16, "KNOWLEDGE PER ESSENCE", 11, UMDraw.C_FAINT, UMDraw.FONT, "left", 2);
		for (var k:Number = 0; k < 4; k++) {
			var e:Object = essOf(g, k);
			var line:String = known(g, k)
				? UMDraw.colored(String(e.name).toUpperCase() + ":", e.color) + " " + e.tags.join(" · ")
				: UMDraw.colored("UNKNOWN:", UMDraw.C_FAINT) + " · · ·";
			UMDraw.text(c, "kl" + k, x, y + 18 + k * 20, w, 20, line, 14, UMDraw.C_TEXT, UMDraw.FONT, "left", 1.5);
		}
	}

	// =====================================================================
	// PRODUCTION
	// =====================================================================

	function renderProdList(c:MovieClip):Void
	{
		drawListHead(c, "ESSENCE", "CARRIED");
		var self:UMMenuBase = this;
		for (var i:Number = 0; i < ess.length; i++) {
			var e:Object = ess[i];
			var used:Boolean = false;
			for (var s:Number = 0; s < 4; s++) if (slots[s] == i) used = true;
			var y:Number = listTop() + 14 + i * UMMenu.ROW_H;
			var r:MovieClip = makeRow(c, i, y, selEss == i, e.count < 1 || used);
			UMDraw.glyph(r, e.name, 16, 3, 20, e.color, 100);
			UMDraw.text(r, "n", 46, 3, 230, 22, "Essence of " + e.name, 16, selEss == i ? UMDraw.C_TEXT : UMDraw.C_MUTED, UMDraw.FONT_LIGHT, "left", 0.3);
			UMDraw.text(r, "c", 290, 4, 70, 22, String(e.count), 15, UMDraw.C_MUTED, UMDraw.FONT_LIGHT, "right", 0);
			r["ei"] = i;
			r.onRelease = function () { self.selEss = this["ei"]; self.placeEssence(this["ei"]); };
		}
	}

	function placeEssence(i:Number):Void
	{
		var e:Object = ess[i];
		if (e == undefined || e.count < 1) { renderListAndDetail(); return; }
		for (var s:Number = 0; s < 4; s++) if (slots[s] == i) { renderListAndDetail(); return; }
		for (var t:Number = 0; t < 4; t++) {
			if (slots[t] < 0) {
				slots[t] = i;
				break;
			}
		}
		renderListAndDetail();
	}

	function renderProdDetail(c:MovieClip):Void
	{
		var x:Number = UMMenu.FX + UMMenu.LIST_W + 30;
		var w:Number = UMMenu.FW - UMMenu.LIST_W - 60;
		var y:Number = bodyY() + 22;
		UMDraw.text(c, "t", x, y, w, 40, "Synthesis", 30, UMDraw.C_TEXT, UMDraw.FONT_DISPLAY, "left", 0.5);
		UMDraw.text(c, "st", x, y + 40, w, 18, "BIND FOUR DIFFERENT ESSENCES INTO AN INGREDIENT", 13, UMDraw.C_MUTED, UMDraw.FONT, "left", 2);
		y += 74;
		var gap:Number = 12;
		var sw:Number = Math.min(130, (w - gap * 3) / 4);
		var self:UMMenuBase = this;
		var filled:Number = 0;
		var nextFree:Number = -1;
		for (var s:Number = 0; s < 4; s++) {
			if (slots[s] >= 0) filled++;
			else if (nextFree < 0) nextFree = s;
		}
		for (var k:Number = 0; k < 4; k++) {
			var b:MovieClip = c.createEmptyMovieClip("slot" + k, c.getNextHighestDepth());
			b._x = x + k * (sw + gap);
			b._y = y;
			var id:Number = slots[k];
			UMDraw.rect(b, 0, 0, sw, sw, 0x000000, id >= 0 ? 30 : 1);
			UMDraw.frame(b, 0, 0, sw, sw, k == nextFree ? UMDraw.C_ACCENT : UMDraw.C_LINE, id >= 0 ? 55 : 45, id < 0);
			if (id >= 0) {
				var e:Object = ess[id];
				UMDraw.glyph(b, e.name, sw / 2 - 23, sw / 2 - 34, 46, e.color, 100);
				UMDraw.text(b, "n", 0, sw / 2 + 18, sw, 18, String(e.name).toUpperCase(), 12, e.color, UMDraw.FONT, "center", 2);
			} else {
				UMDraw.text(b, "n", 0, sw / 2 - 9, sw, 18, "SLOT " + (k + 1), 12, UMDraw.C_MUTED, UMDraw.FONT, "center", 2);
			}
			b["k"] = k;
			b.onRelease = function () { self.slots[this["k"]] = -1; self.renderListAndDetail(); };
		}
		y += sw + 18;
		UMDraw.para(c, "p", x, y, w, 40, "A true pattern always takes shape. A false one consumes every essence placed here.", 15, UMDraw.C_MUTED);
		y += 36;
		var bx:Number = x;
		bx += button(c, "SYNTHESIZE", bx, y, true, fresh && filled == 4, function () { self.synthesize(); }) + 10;
		bx += button(c, "CLEAR SLOTS", bx, y, false, filled > 0, function () { self.slots = [-1, -1, -1, -1]; self.renderListAndDetail(); }) + 10;
		button(c, "TRANSMUTE " + mysteryCost + " MYSTERY", bx, y, false, fresh && mystery >= mysteryCost, function () { self.act("transmute"); });
		y += 46;
		UMDraw.fadeRule(c, x, y, w);
		drawLog(c, x, y + 14, w);
	}

	function synthesize():Void
	{
		for (var s:Number = 0; s < 4; s++) if (slots[s] < 0) return;
		act("synth|" + slots.join(","));
	}

	// =====================================================================
	// KNOWLEDGE › KNOWLEDGES (todas as tags, menos as de dificuldade)
	// =====================================================================

	function subsOf(t:String):Array
	{
		if (t == "ALCHEMY") return UMMenu.ALCH_SUBS;
		if (t == "MAGIC") return UMMenu.MAGIC_SUBS;
		if (t == "ENCHANTING") return UMEnchant.SUBS;
		if (t == "KNOWLEDGE") return ["KNOWLEDGES", "PERKS"];
		return null;
	}

	// {tag, lvl, group}: todas as tags das magias registradas; sem dado, ficam no nível inicial
	function knowRows():Array
	{
		var out:Array = [];
		var seen:Object = {};
		var groups:Array = UMMagicBase.GROUPS;
		for (var g:Number = 0; g < groups.length; g++) {
			var tags:Array = magic.groupTags[groups[g]];
			for (var t:Number = 0; tags != undefined && t < tags.length; t++) {
				var k:Object = knowOf(tags[t]);
				out.push({tag: tags[t], lvl: k != null ? Math.floor(k.value) : magic.startLvl, group: groups[g]});
				seen[tags[t]] = true;
			}
		}
		for (var i:Number = 0; i < know.length; i++) {
			if (seen[know[i].tag] == true) continue;
			var gr:String = magic.groupOf(know[i].tag);
			if (gr == "DIFFICULTY") continue;
			out.push({tag: know[i].tag, lvl: Math.floor(know[i].value), group: gr});
		}
		return out;
	}

	function renderKnowledge(c:MovieClip):Void
	{
		if (sub == "PERKS") {
			UMPerks.render(this, c);
			return;
		}
		var x:Number = UMMenu.FX + 40;
		var w:Number = UMMenu.FW - 80;
		var y:Number = bodyY() + 16;
		UMDraw.text(c, "t", x, y, 500, 40, "Knowledges", 30, UMDraw.C_TEXT, UMDraw.FONT_DISPLAY, "left", 0.5);
		UMDraw.text(c, "st", x, y + 40, 600, 18, "WHAT YOU UNDERSTAND OF EACH FACET OF MAGIC  ·  10 TO 100", 13, UMDraw.C_MUTED, UMDraw.FONT, "left", 2);
		// ordenar por grupo / por valor (tecla S alterna)
		var opts:Array = [["group", "BY GROUP"], ["value", "BY VALUE"]];
		var cx:Number = x + w;
		var self:UMMenuBase = this;
		for (var o:Number = opts.length - 1; o >= 0; o--) {
			var cw:Number = String(opts[o][1]).length * 8 + 18;
			cx -= cw;
			var b:MovieClip = c.createEmptyMovieClip("ks" + o, c.getNextHighestDepth());
			b._x = cx;
			b._y = y + 30;
			var sortOn:Boolean = kSort == opts[o][0];
			if (sortOn) UMDraw.rect(b, 0, 0, cw, 20, UMDraw.C_TEXT, 100);
			else {
				UMDraw.rect(b, 0, 0, cw, 20, 0x000000, 1);
				UMDraw.frame(b, 0, 0, cw, 20, UMDraw.C_LINE, 30, false);
			}
			UMDraw.text(b, "l", 0, 2, cw, 18, opts[o][1], 11, sortOn ? UMDraw.C_BG : UMDraw.C_MUTED, UMDraw.FONT, "center", 1.5);
			b["s"] = opts[o][0];
			b.onRelease = function () { self.kSort = this["s"]; self.render(); };
			cx -= 6;
		}
		y += 74;
		var rows:Array = knowRows();
		if (rows.length == 0) {
			UMDraw.text(c, "e", x, y, w, 22, "Open the MAGIC tab once to gather your knowledge.", 16, UMDraw.C_MUTED, UMDraw.FONT_LIGHT, "left", 0);
			return;
		}
		var colW:Number = (w - 40) / 3;
		var rowH:Number = 23;
		if (kSort == "value") {
			rows.sortOn(["lvl", "tag"], [Array.NUMERIC | Array.DESCENDING, 0]);
			var per:Number = Math.ceil(rows.length / 3);
			for (var i:Number = 0; i < rows.length; i++) {
				var col:Number = Math.floor(i / per);
				knowRow(c, "r" + i, x + col * (colW + 20), y + (i - col * per) * rowH, colW, rows[i]);
			}
			return;
		}
		// por grupo: cada grupo vai para a coluna mais curta
		var colY:Array = [y, y, y];
		var groups:Array = UMMagicBase.GROUPS;
		for (var g:Number = 0; g < groups.length; g++) {
			var list:Array = [];
			for (var r:Number = 0; r < rows.length; r++) if (rows[r].group == groups[g]) list.push(rows[r]);
			if (list.length == 0) continue;
			var best:Number = 0;
			for (var q:Number = 1; q < 3; q++) if (colY[q] < colY[best]) best = q;
			var gx:Number = x + best * (colW + 20);
			UMDraw.groupHeader(c, "gh" + g, gx, colY[best], colW, groups[g]);
			colY[best] += 18;
			for (var j:Number = 0; j < list.length; j++) {
				knowRow(c, "g" + g + "r" + j, gx, colY[best], colW, list[j]);
				colY[best] += rowH;
			}
			colY[best] += 12;
		}
	}

	function knowRow(c:MovieClip, name:String, x:Number, y:Number, w:Number, row:Object):Void
	{
		var col:Number = UMDraw.groupColor(row.group, row.tag);
		UMDraw.tagIcon(c, row.tag, x, y + 1, 16, col);
		UMDraw.text(c, name + "t", x + 22, y, 120, 20, row.tag, 12, UMDraw.C_TEXT, UMDraw.FONT, "left", 1.5);
		UMDraw.barC(c, x + 140, y + 4, w - 180, 11, row.lvl, UMDraw.GOLD);
		UMDraw.text(c, name + "v", x + w - 34, y, 34, 20, String(row.lvl), 13, row.lvl >= 100 ? UMDraw.C_ACCENT : UMDraw.C_TEXT, UMDraw.FONT, "right", 0);
	}

	function renderKnowledgeBottom(c:MovieClip, y:Number):Void
	{
		var rows:Array = knowRows();
		var mastered:Number = 0;
		var sum:Number = 0;
		for (var i:Number = 0; i < rows.length; i++) {
			if (rows[i].lvl >= 100) mastered++;
			sum += rows[i].lvl;
		}
		var avg:Number = rows.length > 0 ? Math.round(sum / rows.length) : 0;
		var rx:Number = UMMenu.FX + UMMenu.FW - 22;
		UMDraw.text(c, "kb", rx - 420, y + 10, 420, 22, "TAGS MASTERED " + UMDraw.colored(mastered + " / " + rows.length, UMDraw.C_TEXT)
			+ "      AVERAGE " + UMDraw.colored(String(avg), UMDraw.C_TEXT), 13, UMDraw.C_MUTED, UMDraw.FONT, "right", 2);
	}

	// implementados no UMMenu
	function act(msg:String):Void { }
	function log(msg:String):Void { }
	function render():Void { }
	function knowOf(tag:String):Object { return null; }
	function togglePerk(tag:String, lvl:Number, turnOn:Boolean, pair:Boolean):Void { }
	function bodyH():Number { return null; }
	function essUpper(i:Number):String { return null; }
	function known(ing:Object, k:Number):Boolean { return null; }
	function knownCount(ing:Object):Number { return null; }
	function carried(name:String):Number { return null; }
	function producible(ing:Object):Number { return null; }
	function bodyY():Number { return null; }
	function renderListAndDetail():Void { }
	function listTop():Number { return null; }
	function listRows():Number { return null; }
	function drawListHead(c:MovieClip, left:String, right:String):Void { }
	function ensureVisible(selIndex:Number, total:Number):Number { return null; }
	function makeRow(c:MovieClip, i:Number, y:Number, selected:Boolean, dim:Boolean):MovieClip { return null; }
	function drawScrollbar(c:MovieClip, off:Number, total:Number):Void { }
	function emptyRow(c:MovieClip, msg:String):Void { }
	function drawPips(c:MovieClip, ing:Object, x:Number, y:Number):Void { }
	function button(parent:MovieClip, label:String, x:Number, y:Number, primary:Boolean, enabled:Boolean, action:Function):Number { return null; }
}
