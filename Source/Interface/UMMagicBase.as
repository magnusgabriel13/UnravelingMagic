/*
  Unraveling Magic - aba MAGIC, parte 1: dados, listas e regras.
  O UMMagic estende esta classe com os detalhes, janelas e teclas.
  Dividida em duas para cada classe ficar abaixo de 32 KB de bytecode.
*/
class UMMagicBase
{
	var m:UMMenu;

	// ---- estado vindo do Papyrus
	var loaded:Boolean = false;
	var pending:Array;
	var pendingDelta:Boolean = false;
	var burn:Number = 0;
	var limit:Number = 100;
	var diseased:Boolean = false;
	var startLvl:Number = 15;
	var paper:Number = 0;
	var ink:Number = 0;
	var day:Number = 0;
	var hour:Number = 0;
	var schools:Object;
	var spells:Array;
	var spellByIdx:Object;
	var tagGroup:Object;
	var groupTags:Object;
	var arts:Array;
	var scrolls:Array;
	var used:Array;
	var theses:Array;
	var mlog:Array;

	// ---- interface
	var selArt:String = "";
	var selScroll:String = "";
	var selUsed:String = "";
	var scrollView:String = "carried";
	var selSpell:Number = -1;
	var expQuery:String = "";
	var expTags:Array;
	var thesisSel:Array;   // {tag, diff}
	var thCursor:Number = 0;
	var modal:Object = null;
	var modalClip:MovieClip;

	static var GROUPS:Array = ["SCHOOL", "ELEMENT", "TARGET", "CAST", "AREA", "EFFECT", "PLANE"];
	static var DIFFS:Array = ["NOVICE", "APPRENTICE", "ADEPT", "EXPERT", "MASTER"];
	static var SCHOOLS:Array = ["DESTRUCTION", "RESTORATION", "ALTERATION", "ILLUSION", "CONJURATION"];
	static var HOURS:Array = [3, 6, 12, 24];

	function UMMagicBase(menu:UMMenu)
	{
		m = menu;
		schools = {};
		spells = [];
		spellByIdx = {};
		tagGroup = {};
		groupTags = {};
		arts = [];
		scrolls = [];
		used = [];
		theses = [];
		mlog = [];
		expTags = [];
		thesisSel = [];
	}

	static function diffMod(d:String):Number
	{
		for (var i:Number = 0; i < DIFFS.length; i++) if (DIFFS[i] == d) return i + 1;
		return 1;
	}

	function apply(lines:Array, delta:Boolean):Void
	{
		arts = [];
		scrolls = [];
		used = [];
		theses = [];
		var newLog:Array = [];
		if (!delta) {
			spells = [];
			spellByIdx = {};
			tagGroup = {};
			groupTags = {};
			for (var s:Number = 0; s < SCHOOLS.length; s++) tagGroup[SCHOOLS[s]] = "SCHOOL";
			groupTags["SCHOOL"] = SCHOOLS.slice(0);
		}
		for (var i:Number = 0; i < lines.length; i++) {
			var p:Array = String(lines[i]).split("|");
			var k:String = String(p[0]).toUpperCase();
			if (k == "M") {
				burn = Number(p[1]);
				limit = Math.max(1, Number(p[2]));
				diseased = p[3] == "1";
				startLvl = Number(p[4]);
				paper = Number(p[5]);
				ink = Number(p[6]);
				day = Number(p[7]);
				hour = Number(p[8]);
			} else if (k == "SC") {
				schools[String(p[1]).toUpperCase()] = {lvl: Number(p[2]), pct: Number(p[3])};
			} else if (k == "S") {
				addSpell(p);
			} else if (k == "SK") {
				var sp:Object = spellByIdx[String(p[1])];
				if (sp != undefined) sp.known = true;
			} else if (k == "A") {
				arts.push({name: p[1], count: Number(p[2]), xp: Number(p[3])});
			} else if (k == "R") {
				scrolls.push({name: p[1], count: Number(p[2]), gold: Number(p[3]), spell: Number(p[4])});
			} else if (k == "U") {
				used.push({name: p[1], count: Number(p[2]), gold: Number(p[3]), spell: Number(p[4])});
			} else if (k == "T") {
				theses.push({tag: String(p[1]).toUpperCase(), diff: String(p[2]).toUpperCase(), count: Number(p[3])});
			} else if (k == "K") {
				m.setKnow(String(p[1]).toUpperCase(), Number(p[2]), Number(p[3]));
			} else if (k == "L") {
				newLog.push(p.slice(1));
			} else if (k == "P") {
				m.playSound(String(p[1]));
			}
		}
		if (newLog.length > 0) mlog = newLog;
		spells.sortOn("name", Array.CASEINSENSITIVE);
		scrolls.sortOn("name", Array.CASEINSENSITIVE);
		used.sortOn("name", Array.CASEINSENSITIVE);
		for (var t0:Number = 0; t0 < theses.length; t0++) theses[t0].g = groupOf(theses[t0].tag);
		theses.sort(function (a:Object, b:Object):Number {
			var ga:Number = UMMagicBase.groupIndex(a.g), gb:Number = UMMagicBase.groupIndex(b.g);
			if (ga != gb) return ga - gb;
			if (a.tag != b.tag) return a.tag < b.tag ? -1 : 1;
			return UMMagicBase.diffMod(a.diff) - UMMagicBase.diffMod(b.diff);
		});
		// seleção de teses que não existem mais sai
		var keep:Array = [];
		for (var q:Number = 0; q < thesisSel.length; q++) if (thesisCount(thesisSel[q].tag, thesisSel[q].diff) > 0) keep.push(thesisSel[q]);
		thesisSel = keep;
	}

	static function groupIndex(g:String):Number
	{
		for (var i:Number = 0; i < GROUPS.length; i++) if (GROUPS[i] == g) return i;
		return 99;
	}

	// S|idx|Name|SCHOOL|DIFF|GROUP:TAG,TAG;...|known
	function addSpell(p:Array):Void
	{
		var school:String = String(p[3]).toUpperCase();
		var sp:Object = {idx: Number(p[1]), name: p[2], school: school, diff: String(p[4]).toUpperCase(), groups: [], tags: [school], known: p[6] == "1"};
		sp.mod = diffMod(sp.diff);
		sp.groups.push({g: "SCHOOL", tags: [school]});
		var gs:Array = String(p[5]).split(";");
		for (var i:Number = 0; i < gs.length; i++) {
			var kv:Array = String(gs[i]).split(":");
			if (kv.length != 2) continue;
			var g:String = String(kv[0]).toUpperCase();
			var ts:Array = String(kv[1]).toUpperCase().split(",");
			sp.groups.push({g: g, tags: ts});
			if (groupTags[g] == undefined) groupTags[g] = [];
			for (var j:Number = 0; j < ts.length; j++) {
				sp.tags.push(ts[j]);
				if (tagGroup[ts[j]] == undefined) {
					tagGroup[ts[j]] = g;
					groupTags[g].push(ts[j]);
				}
			}
		}
		spells.push(sp);
		spellByIdx[String(sp.idx)] = sp;
	}

	function groupOf(tag:String):String
	{
		var g = tagGroup[tag];
		return g != undefined ? String(g) : "EFFECT";
	}

	function tagColor(tag:String):Number
	{
		return UMDraw.groupColor(groupOf(tag), tag);
	}

	function knowLvl(tag:String):Number
	{
		var k:Object = m.knowOf(tag);
		return k != null ? k.value : startLvl;
	}

	function schoolLvl(tag:String):Number
	{
		var s = schools[tag];
		return s != undefined ? s.lvl : 15;
	}

	function schoolName(tag:String):String
	{
		return tag.charAt(0) + tag.substr(1).toLowerCase();
	}

	function thesisCount(tag:String, diff:String):Number
	{
		for (var i:Number = 0; i < theses.length; i++) if (theses[i].tag == tag && theses[i].diff == diff) return theses[i].count;
		return 0;
	}

	static function fmt(v:Number):String
	{
		var n:Number = Math.round(v);
		var s:String = String(n);
		var out:String = "";
		var c:Number = 0;
		for (var i:Number = s.length - 1; i >= 0; i--) {
			out = s.charAt(i) + out;
			c++;
			if (c % 3 == 0 && i > 0 && s.charAt(i - 1) != "-") out = "," + out;
		}
		return out;
	}

	function burnPct():Number { return Math.min(100, burn / limit * 100); }

	function canBurn(v:Number):Boolean { return burn + v <= limit; }

	function studyCost(sp:Object, h:Number):Number { return sp.mod * h * 100 / Math.max(1, schoolLvl(sp.school)); }

	function studyXp(sp:Object, h:Number):Number { return 3 * sp.mod * sp.mod * Math.pow(h, 1.5); }

	function x0():Number { return UMMenu.FX + UMMenu.LIST_W + 30; }

	function w0():Number { return UMMenu.FW - UMMenu.LIST_W - 60; }

	// ---- chip de tag (ícone + nome). Retorna a largura.
	function chip(c:MovieClip, tag:String, x:Number, y:Number, pressed:Boolean, onClick:Function):Number
	{
		var isDiff:Boolean = diffMod(tag) > 0 && (tag == "NOVICE" || tag == "APPRENTICE" || tag == "ADEPT" || tag == "EXPERT" || tag == "MASTER");
		var col:Number = isDiff ? UMDraw.C_MUTED : tagColor(tag);
		var w:Number = tag.length * 8.2 + (isDiff ? 20 : 38);
		var b:MovieClip = c.createEmptyMovieClip("chip" + c.getNextHighestDepth(), c.getNextHighestDepth());
		b._x = x;
		b._y = y;
		UMDraw.rect(b, 0, 0, w, 22, pressed ? col : 0x000000, pressed ? 22 : 1);
		UMDraw.frame(b, 0, 0, w, 22, col, pressed ? 100 : 55, isDiff && !pressed);
		if (!isDiff) UMDraw.tagIcon(b, tag, 7, 4, 14, col);
		UMDraw.text(b, "l", isDiff ? 0 : 26, 3, isDiff ? w : w - 30, 18, tag, 11, pressed ? UMDraw.C_TEXT : col, UMDraw.FONT, isDiff ? "center" : "left", 1.5);
		if (onClick != undefined) {
			b.onRelease = onClick;
			b.onRollOver = function () { this._alpha = 80; };
			b.onRollOut = function () { this._alpha = 100; };
		}
		return w;
	}

	// ---- linhas de lista
	function nameRow(c:MovieClip, i:Number, y:Number, selected:Boolean, name:String, right:String):MovieClip
	{
		var r:MovieClip = m.makeRow(c, i, y, selected, false);
		var col:Number = selected ? UMDraw.C_TEXT : UMDraw.C_MUTED;
		UMDraw.text(r, "n", 18, 3, 260, 22, UMDraw.esc(name), 16, col, UMDraw.FONT, "left", 0.3);
		UMDraw.text(r, "c", 270, 4, 90, 22, right, 15, col, UMDraw.FONT, "right", 0);
		return r;
	}

	function rowY(i:Number, off:Number):Number { return m.listTop() + 14 + (i - off) * UMMenu.ROW_H; }

	function artItems():Array
	{
		var out:Array = [];
		for (var i:Number = 0; i < arts.length; i++) if (arts[i].count > 0) out.push(arts[i]);
		return out;
	}

	function artSelected(items:Array):Object
	{
		for (var i:Number = 0; i < items.length; i++) if (items[i].name == selArt) return items[i];
		if (items.length > 0) { selArt = items[0].name; return items[0]; }
		return null;
	}

	function listArtifacts(c:MovieClip):Void
	{
		var items:Array = artItems();
		var sel:Object = artSelected(items);
		m.drawListHead(c, "ARTIFACT", "CARRIED");
		if (items.length == 0) { m.emptyRow(c, "You carry no artifacts to study."); return; }
		var self:UMMagicBase = this;
		for (var i:Number = 0; i < items.length; i++) {
			var r:MovieClip = nameRow(c, i, rowY(i, 0), items[i] == sel, items[i].name, String(items[i].count));
			r["nm"] = items[i].name;
			r.onRelease = function () { self.selArt = this["nm"]; self.mlog = []; self.renderListAndDetail(); };
		}
	}

	function makeScrollChips(c:MovieClip):Void
	{
		var opts:Array = [["carried", "CARRIED"], ["consumed", "CONSUMED"]];
		var x:Number = UMMenu.FX + 16;
		var y:Number = m.bodyY() + 11;
		var self:UMMagicBase = this;
		for (var i:Number = 0; i < opts.length; i++) {
			var w:Number = String(opts[i][1]).length * 8 + 22;
			var b:MovieClip = c.createEmptyMovieClip("sv" + i, c.getNextHighestDepth());
			b._x = x;
			b._y = y;
			var isOn:Boolean = scrollView == opts[i][0];
			if (isOn) UMDraw.rect(b, 0, 0, w, 20, UMDraw.C_TEXT, 100);
			else { UMDraw.rect(b, 0, 0, w, 20, 0x000000, 1); UMDraw.frame(b, 0, 0, w, 20, UMDraw.C_LINE, 30, false); }
			UMDraw.text(b, "l", 0, 2, w, 18, opts[i][1], 11, isOn ? UMDraw.C_BG : UMDraw.C_MUTED, UMDraw.FONT, "center", 1.5);
			b["v"] = opts[i][0];
			b.onRelease = function () { self.setScrollView(this["v"]); };
			x += w + 6;
		}
	}

	function setScrollView(v:String):Void
	{
		scrollView = v;
		mlog = [];
		m.scroll["SCROLLS"] = 0;
		m.render();
	}

	function scrollItems():Array
	{
		var src:Array = scrollView == "consumed" ? used : scrolls;
		var out:Array = [];
		for (var i:Number = 0; i < src.length; i++) if (src[i].count > 0) out.push(src[i]);
		return out;
	}

	function scrollSelected(items:Array):Object
	{
		var cur:String = scrollView == "consumed" ? selUsed : selScroll;
		for (var i:Number = 0; i < items.length; i++) if (items[i].name == cur) return items[i];
		if (items.length > 0) {
			if (scrollView == "consumed") selUsed = items[0].name; else selScroll = items[0].name;
			return items[0];
		}
		return null;
	}

	function listScrolls(c:MovieClip):Void
	{
		var items:Array = scrollItems();
		var sel:Object = scrollSelected(items);
		var usedView:Boolean = scrollView == "consumed";
		m.drawListHead(c, "SCROLL", usedView ? "TIMES UNRAVELED" : "CARRIED");
		if (items.length == 0) { m.emptyRow(c, usedView ? "You have not unraveled any scroll yet." : "You carry no scrolls."); return; }
		var selIndex:Number = -1;
		for (var s:Number = 0; s < items.length; s++) if (items[s] == sel) selIndex = s;
		var off:Number = m.ensureVisible(selIndex, items.length);
		var rows:Number = m.listRows();
		var self:UMMagicBase = this;
		for (var i:Number = off; i < Math.min(items.length, off + rows); i++) {
			var r:MovieClip = nameRow(c, i, rowY(i, off), items[i] == sel, items[i].name, String(items[i].count));
			if (items[i].spell < 0) r._alpha = 55;
			r["nm"] = items[i].name;
			r.onRelease = function () {
				if (self.scrollView == "consumed") self.selUsed = this["nm"]; else self.selScroll = this["nm"];
				self.mlog = [];
				self.renderListAndDetail();
			};
		}
		m.drawScrollbar(c, off, items.length);
	}

	function makeExpTools(c:MovieClip):Void
	{
		var x:Number = UMMenu.FX + 16;
		var y:Number = m.bodyY() + 10;
		var w:Number = UMMenu.LIST_W - 130;
		var tf:TextField = UMDraw.input(c, "search", x, y, w, 24, 15, UMDraw.C_TEXT);
		tf.text = expQuery;
		UMDraw.hline(c, x, x + w, y + 25, UMDraw.C_LINE, 30);
		var hint:TextField = UMDraw.text(c, "searchHint", x + 2, y + 2, w, 22, "Search learned spells", 15, UMDraw.C_FAINT, UMDraw.FONT, "left", 0);
		hint._visible = tf.text == "";
		var self:UMMagicBase = this;
		tf.onSetFocus = function () { self.m.searchFocused = true; self.m.allowText(true); };
		tf.onKillFocus = function () { self.m.searchFocused = false; self.m.allowText(false); };
		tf.onChanged = function () {
			hint._visible = this.text == "";
			self.expQuery = this.text;
			self.m.scroll["MAGIC EXPERIMENTS"] = 0;
			self.renderListAndDetail();
		};
		m.searchField = tf;
		var label:String = "FILTER" + (expTags.length > 0 ? " (" + expTags.length + ")" : "");
		var bw:Number = label.length * 8 + 22;
		var b:MovieClip = c.createEmptyMovieClip("filterBtn", c.getNextHighestDepth());
		b._x = UMMenu.FX + UMMenu.LIST_W - 16 - bw;
		b._y = y + 2;
		var isOn:Boolean = expTags.length > 0;
		if (isOn) UMDraw.rect(b, 0, 0, bw, 20, UMDraw.C_TEXT, 100);
		else { UMDraw.rect(b, 0, 0, bw, 20, 0x000000, 1); UMDraw.frame(b, 0, 0, bw, 20, UMDraw.C_LINE, 40, false); }
		UMDraw.text(b, "l", 0, 2, bw, 18, label, 11, isOn ? UMDraw.C_BG : UMDraw.C_MUTED, UMDraw.FONT, "center", 1.5);
		b.onRelease = function () { self.openFilter(); };
	}

	function expItems():Array
	{
		var q:String = expQuery.toLowerCase();
		var out:Array = [];
		for (var i:Number = 0; i < spells.length; i++) {
			var sp:Object = spells[i];
			if (!sp.known) continue;
			if (q != "" && String(sp.name).toLowerCase().indexOf(q) < 0) continue;
			var ok:Boolean = true;
			for (var t:Number = 0; t < expTags.length && ok; t++) {
				var tag:String = expTags[t];
				if (sp.diff == tag) continue;
				var has:Boolean = false;
				for (var j:Number = 0; j < sp.tags.length; j++) if (sp.tags[j] == tag) has = true;
				ok = has;
			}
			if (ok) out.push(sp);
		}
		return out;
	}

	function spellSelected(items:Array):Object
	{
		for (var i:Number = 0; i < items.length; i++) if (items[i].idx == selSpell) return items[i];
		if (items.length > 0) { selSpell = items[0].idx; return items[0]; }
		return null;
	}

	function listSpells(c:MovieClip):Void
	{
		var items:Array = expItems();
		var sel:Object = spellSelected(items);
		m.drawListHead(c, "SPELL", "SCHOOL  ·  DIFFICULTY");
		if (items.length == 0) { m.emptyRow(c, expQuery != "" || expTags.length > 0 ? "No learned spell matches." : "You have not learned any registered spell yet."); return; }
		var selIndex:Number = -1;
		for (var s:Number = 0; s < items.length; s++) if (items[s] == sel) selIndex = s;
		var off:Number = m.ensureVisible(selIndex, items.length);
		var rows:Number = m.listRows();
		var self:UMMagicBase = this;
		for (var i:Number = off; i < Math.min(items.length, off + rows); i++) {
			var sp:Object = items[i];
			var r:MovieClip = m.makeRow(c, i, rowY(i, off), sp == sel, false);
			var col:Number = sp == sel ? UMDraw.C_TEXT : UMDraw.C_MUTED;
			UMDraw.text(r, "n", 18, 3, 220, 22, UMDraw.esc(sp.name), 16, col, UMDraw.FONT, "left", 0.3);
			UMDraw.text(r, "s", 222, 6, 50, 18, sp.school.substr(0, 4), 11, col, UMDraw.FONT, "right", 1.5);
			for (var d:Number = 0; d < 5; d++) UMDraw.pip(r, 290 + d * 13, UMMenu.ROW_H / 2, d < sp.mod, UMDraw.C_TEXT);
			r["ix"] = sp.idx;
			r.onRelease = function () { self.selSpell = this["ix"]; self.mlog = []; self.renderListAndDetail(); };
		}
		m.drawScrollbar(c, off, items.length);
	}

	function makeThesisTools(c:MovieClip):Void
	{
		var x:Number = UMMenu.FX + 16;
		var y:Number = m.bodyY() + 8;
		var self:UMMagicBase = this;
		m.button(c, "WRITE THESIS", x, y, true, m.fresh, function () { self.openThesis(); });
		var mats:String = "ROLL OF PAPER " + paper + "  ·  INKWELL " + (ink > 0 ? "READY" : UMDraw.colored("MISSING", UMDraw.C_DANGER));
		UMDraw.text(c, "mats", x + 170, y + 8, UMMenu.LIST_W - 190, 18, mats, 11, UMDraw.C_MUTED, UMDraw.FONT, "left", 1);
	}

	function isSel(tag:String, diff:String):Boolean
	{
		for (var i:Number = 0; i < thesisSel.length; i++) if (thesisSel[i].tag == tag && thesisSel[i].diff == diff) return true;
		return false;
	}

	function toggleThesis(tag:String, diff:String):Void
	{
		for (var i:Number = 0; i < thesisSel.length; i++) {
			if (thesisSel[i].tag == tag) {
				if (thesisSel[i].diff == diff) thesisSel.splice(i, 1);
				else thesisSel[i] = {tag: tag, diff: diff};
				renderListAndDetail();
				return;
			}
		}
		thesisSel.push({tag: tag, diff: diff});
		renderListAndDetail();
	}

	function listTheses(c:MovieClip):Void
	{
		m.drawListHead(c, "THESES", "OWNED");
		if (theses.length == 0) { m.emptyRow(c, "You have not written any thesis yet."); return; }
		thCursor = Math.max(0, Math.min(thCursor, theses.length - 1));
		var off:Number = m.ensureVisible(thCursor, theses.length);
		var rows:Number = m.listRows();
		var self:UMMagicBase = this;
		for (var i:Number = off; i < Math.min(theses.length, off + rows); i++) {
			var t:Object = theses[i];
			var isOn:Boolean = isSel(t.tag, t.diff);
			var r:MovieClip = m.makeRow(c, i, rowY(i, off), i == thCursor, false);
			UMDraw.frame(r, 16, 8, 11, 11, isOn ? UMDraw.C_ACCENT : UMDraw.C_LINE, isOn ? 100 : 45, false);
			if (isOn) UMDraw.rect(r, 18.5, 10.5, 6, 6, UMDraw.C_ACCENT, 100);
			chip(r, t.tag, 36, 2, false, undefined);
			UMDraw.text(r, "d", 200, 6, 110, 18, t.diff, 11, UMDraw.C_MUTED, UMDraw.FONT, "right", 1.5);
			UMDraw.text(r, "c", 316, 4, 46, 22, String(t.count), 15, UMDraw.C_TEXT, UMDraw.FONT, "right", 0);
			r["ix"] = i;
			r.onRelease = function () { self.thCursor = this["ix"]; var tt:Object = self.theses[this["ix"]]; self.toggleThesis(tt.tag, tt.diff); };
		}
		m.drawScrollbar(c, off, theses.length);
	}

	// {p, diff, mod, denom, school, factors:[{label, v, f}]}
	function chance():Object
	{
		if (thesisSel.length == 0) return {p: 0, factors: []};
		var mod:Number = 5;
		var school:String = "";
		for (var i:Number = 0; i < thesisSel.length; i++) {
			mod = Math.min(mod, diffMod(thesisSel[i].diff));
			if (school == "" && groupOf(thesisSel[i].tag) == "SCHOOL") school = thesisSel[i].tag;
		}
		var denom:Number = mod * 20;
		var factors:Array = [];
		if (school != "") factors.push({label: schoolName(school).toUpperCase() + " SKILL", v: schoolLvl(school), f: schoolLvl(school) / denom});
		for (var j:Number = 0; j < thesisSel.length; j++) {
			var kv:Number = knowLvl(thesisSel[j].tag);
			factors.push({label: thesisSel[j].tag + " KNOWLEDGE", v: kv, f: kv / denom});
		}
		var p:Number = 0;
		if (school != "") {
			p = 1;
			for (var k:Number = 0; k < factors.length; k++) p *= factors[k].f;
			p = Math.min(1, p);
		}
		return {p: p, diff: DIFFS[mod - 1], mod: mod, denom: denom, school: school, factors: factors};
	}

	// implementadas no UMMagic (desenho dos detalhes e janelas)
	function renderListAndDetail():Void { }
	function openFilter():Void { }
	function openThesis():Void { }
}
