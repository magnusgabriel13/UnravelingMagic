/*
  Unraveling Magic - aba MAGIC do menu (ARTIFACTS, SCROLLS, MAGIC EXPERIMENTS, UNRAVEL MAGIC).
  Os dados vêm do UM_Magic (Papyrus) por _root.umMagic; o formato está no topo do UM_Magic.psc.
  Usa os helpers de layout do UMMenu (listas, botões, barra inferior).
*/
class UMMagic extends UMMagicBase
{
	var studySel:Number = 0;   // quadrado de horas em destaque (mouse ou tecla R)
	var studyBoxes:Array;

	function UMMagic(menu:UMMenu)
	{
		super(menu);
	}

	function onData(argList:Object):Void
	{
		var args:Object = argList;
		if (argList.length == 1 && argList[0] instanceof Array) args = argList[0];
		for (var i:Number = 0; i < args.length; i++) {
			var line:String = String(args[i]);
			var up:String = line.toUpperCase();
			if (up == "BEGIN" || up == "BEGIN|DELTA") {
				pending = [];
				pendingDelta = up == "BEGIN|DELTA";
			} else if (up == "END") {
				if (pending != undefined) apply(pending, pendingDelta);
				pending = undefined;
				var first:Boolean = !loaded;
				loaded = true;
				m.busy = false;
				if (m.tab == "MAGIC") {
					if (!first && modal == null && m.listClip != undefined) {
						m.renderTop();
						m.renderBottom();
						renderListAndDetail();
					} else {
						m.render();
					}
				} else if (m.tab == "KNOWLEDGE") {
					m.render();   // as tags e o knowledge vêm junto com a aba MAGIC
				}
			} else if (pending != undefined) {
				pending.push(line);
			}
		}
	}

	function renderBody(c:MovieClip):Void
	{
		if (!loaded) {
			m.gate(c, "Gathering your research...", "");
			return;
		}
		UMDraw.vline(c, UMMenu.FX + UMMenu.LIST_W, m.bodyY(), m.bodyY() + m.bodyH(), UMDraw.C_LINE, 22);
		if (m.sub == "MAGIC EXPERIMENTS") makeExpTools(c);
		if (m.sub == "SCROLLS") makeScrollChips(c);
		if (m.sub == "UNRAVEL MAGIC") makeThesisTools(c);
		m.listClip = c.createEmptyMovieClip("list", 100);
		m.detailClip = c.createEmptyMovieClip("detail", 101);
		renderListAndDetail();
		renderModal();
	}

	function renderListAndDetail():Void
	{
		var lc:MovieClip = m.listClip._parent.createEmptyMovieClip("list", 100);
		var dc:MovieClip = m.detailClip._parent.createEmptyMovieClip("detail", 101);
		m.listClip = lc;
		m.detailClip = dc;
		renderList(lc);
		renderDetail(dc);
	}

	function renderListOnly():Void
	{
		var lc:MovieClip = m.listClip._parent.createEmptyMovieClip("list", 100);
		m.listClip = lc;
		renderList(lc);
	}

	function renderList(c:MovieClip):Void
	{
		if (m.sub == "ARTIFACTS") listArtifacts(c);
		else if (m.sub == "SCROLLS") listScrolls(c);
		else if (m.sub == "MAGIC EXPERIMENTS") listSpells(c);
		else listTheses(c);
	}

	function renderDetail(c:MovieClip):Void
	{
		if (m.sub == "ARTIFACTS") detailArtifact(c);
		else if (m.sub == "SCROLLS") detailScroll(c);
		else if (m.sub == "MAGIC EXPERIMENTS") detailSpell(c);
		else detailUnravel(c);
	}

	// tags da magia agrupadas (uma linha por grupo). Retorna a altura usada.
	function drawSpellTags(c:MovieClip, sp:Object, x:Number, y:Number):Number
	{
		var y0:Number = y;
		for (var i:Number = 0; i < sp.groups.length; i++) {
			var g:Object = sp.groups[i];
			UMDraw.text(c, "gh" + c.getNextHighestDepth(), x, y + 4, 90, 16, g.g, 10, UMDraw.C_FAINT, UMDraw.FONT, "left", 2);
			var cx:Number = x + 92;
			for (var j:Number = 0; j < g.tags.length; j++) cx += chip(c, g.tags[j], cx, y, false, undefined) + 6;
			y += 27;
		}
		UMDraw.text(c, "ghd", x, y + 4, 90, 16, "DIFFICULTY", 10, UMDraw.C_FAINT, UMDraw.FONT, "left", 2);
		chip(c, sp.diff, x + 92, y, false, undefined);
		return y + 27 - y0;
	}

	function title(c:MovieClip, t:String, subline:String):Void
	{
		var y:Number = m.bodyY() + 18;
		UMDraw.text(c, "t", x0(), y, w0(), 40, UMDraw.esc(t), 30, UMDraw.C_TEXT, UMDraw.FONT_DISPLAY, "left", 0.5);
		UMDraw.text(c, "st", x0(), y + 40, w0(), 18, subline, 13, UMDraw.C_MUTED, UMDraw.FONT, "left", 2);
	}

	function bigStat(c:MovieClip, name:String, x:Number, y:Number, k:String, v:String, foot:String):Void
	{
		UMDraw.text(c, name + "k", x, y, 230, 16, k, 11, UMDraw.C_FAINT, UMDraw.FONT, "left", 2);
		UMDraw.text(c, name + "v", x, y + 15, 230, 30, v, 22, UMDraw.C_TEXT, UMDraw.FONT, "left", 0);
		if (foot != "") UMDraw.text(c, name + "f", x, y + 44, 230, 16, foot, 10, UMDraw.C_FAINT, UMDraw.FONT, "left", 1.5);
	}

	function barRow(c:MovieClip, name:String, x:Number, y:Number, label:String, pct:Number, value:String, red:Boolean):Void
	{
		UMDraw.text(c, name + "l", x, y - 3, 110, 20, label.toUpperCase(), 12, UMDraw.C_MUTED, UMDraw.FONT, "left", 2);
		UMDraw.bar(c, x + 112, y, 170, 13, pct, red);
		UMDraw.text(c, name + "v", x + 290, y - 3, 60, 20, value, 13, UMDraw.C_TEXT, UMDraw.FONT, "left", 0);
	}

	function burnBar(c:MovieClip, x:Number, y:Number):Void
	{
		barRow(c, "bb", x, y, "Burnout", burnPct(), String(Math.round(burnPct())) + "%", true);
	}

	function schoolBar(c:MovieClip, x:Number, y:Number, school:String):Void
	{
		var s = schools[school];
		var lvl:Number = s != undefined ? s.lvl : 0;
		var pct:Number = s != undefined ? s.pct : 0;
		barRow(c, "sb", x, y, schoolName(school), pct, String(lvl), false);
	}

	function drawLog(c:MovieClip, x:Number, y:Number, w:Number):Void
	{
		if (mlog.length == 0) return;
		var maxY:Number = m.bodyY() + m.bodyH() - 8;
		UMDraw.vline(c, x, y, Math.min(maxY, y + mlog.length * 21 + 4), UMDraw.C_LINE, 22);
		for (var i:Number = 0; i < mlog.length; i++) {
			var ly:Number = y + 2 + i * 21;
			if (ly + 20 > maxY) break;
			var html:String = logHtml(mlog[i]);
			if (html == "@chips") {
				drawKnowLine(c, mlog[i], x + 14, ly);
			} else {
				UMDraw.text(c, "log" + i, x + 14, ly, w - 14, 22, html, 14, UMDraw.C_MUTED, UMDraw.FONT, "left", 0.3);
			}
		}
	}

	// KN|amount|TAG,TAG -> "+N KNOWLEDGE IN" e os chips coloridos
	function drawKnowLine(c:MovieClip, p:Array, x:Number, y:Number):Void
	{
		var lbl:String = "+" + UMMagicBase.fmt(Number(p[1])) + " KNOWLEDGE IN";
		UMDraw.text(c, "kl" + c.getNextHighestDepth(), x, y, 260, 22, lbl, 14, UMDraw.C_TEXT, UMDraw.FONT, "left", 1);
		var cx:Number = x + lbl.length * 8 + 14;
		var tags:Array = String(p[2]).toUpperCase().split(",");
		for (var i:Number = 0; i < tags.length; i++) {
			var col:Number = tagColor(tags[i]);
			UMDraw.tagIcon(c, tags[i], cx, y + 3, 14, col);
			UMDraw.text(c, "kt" + c.getNextHighestDepth(), cx + 17, y, 140, 22, tags[i], 12, col, UMDraw.FONT, "left", 1.5);
			cx += tags[i].length * 8 + 30;
		}
	}

	function logHtml(p:Array):String
	{
		var kind:String = String(p[0]).toUpperCase();
		if (kind == "GOOD") return UMDraw.colored(UMDraw.esc(p[1]), UMDraw.C_OK);
		if (kind == "BAD") return UMDraw.colored(UMDraw.esc(p[1]), UMDraw.C_DANGER);
		if (kind == "GOLD") return UMDraw.colored(UMDraw.esc(p[1]), UMDraw.C_ACCENT);
		if (kind == "LEARN") return UMDraw.colored("You've learned a little more about magic.", UMDraw.C_ACCENT);
		if (kind == "XP") return UMDraw.colored("+" + UMMagicBase.fmt(Number(p[2])) + " " + String(p[1]).toUpperCase() + " EXPERIENCE", UMDraw.C_OK);
		if (kind == "KN") return "@chips";
		if (kind == "BURN") return (p[2] == "1" ? UMDraw.colored("+" + UMMagicBase.fmt(Number(p[1])) + " BURNOUT  ·  YOU ARE BURNED OUT", UMDraw.C_DANGER)
			: "+" + UMMagicBase.fmt(Number(p[1])) + " BURNOUT");
		if (kind == "THESIS") return UMDraw.colored("Thesis written: " + String(p[1]).toUpperCase() + "  ·  " + String(p[2]).toUpperCase(), UMDraw.C_OK);
		if (kind == "UNRAVEL") return UMDraw.colored("You unraveled " + UMDraw.esc(String(p[1]).toUpperCase()) + ". The spell is now yours.", UMDraw.C_OK);
		return UMDraw.esc(p[1] != undefined ? p[1] : "");
	}

	function detailArtifact(c:MovieClip):Void
	{
		var a:Object = artSelected(artItems());
		var x:Number = x0(), w:Number = w0();
		if (a == null) {
			UMDraw.text(c, "e", x, m.bodyY() + 40, w, 24, "You carry no artifacts to study.", 16, UMDraw.C_MUTED, UMDraw.FONT, "left", 0.5);
			UMDraw.para(c, "eh", x, m.bodyY() + 72, w, 60, "Burned Books turn up in ruins and old shelves. Cryptic Books are rarer still.", 14, UMDraw.C_FAINT);
			drawLog(c, x, m.bodyY() + 130, w);
			return;
		}
		title(c, a.name, "FORGOTTEN KNOWLEDGE, HALF LEGIBLE");
		var y:Number = m.bodyY() + 96;
		bigStat(c, "s1", x, y, "EXPERIENCE", "+" + UMMagicBase.fmt(a.xp), "IN A RANDOM SCHOOL");
		bigStat(c, "s2", x + 240, y, "KNOWLEDGE", "+" + UMMagicBase.fmt(a.xp * 4), "SCHOOL + 2 TO 6 RANDOM TAGS");
		y += 78;
		var self:UMMagic = this;
		var nm:String = a.name;
		m.button(c, "STUDY ARTIFACT", x, y, true, m.fresh, function () { self.m.act("m|art|" + nm); });
		y += 46;
		UMDraw.fadeRule(c, x, y, w);
		drawLog(c, x, y + 14, w);
	}

	function detailScroll(c:MovieClip):Void
	{
		var sc:Object = scrollSelected(scrollItems());
		var x:Number = x0(), w:Number = w0();
		var usedView:Boolean = scrollView == "consumed";
		if (sc == null) {
			UMDraw.text(c, "e", x, m.bodyY() + 40, w, 24, usedView ? "You have not unraveled any scroll yet." : "You carry no scrolls.", 16, UMDraw.C_MUTED, UMDraw.FONT, "left", 0.5);
			drawLog(c, x, m.bodyY() + 80, w);
			return;
		}
		var sp:Object = spellByIdx[String(sc.spell)];
		if (sp == undefined) {
			title(c, sc.name, "UNREGISTERED SCROLL");
			UMDraw.para(c, "un", x, m.bodyY() + 96, w, 60, "Its pattern matches nothing in your research. It cannot be unraveled.", 15, UMDraw.C_MUTED);
			drawLog(c, x, m.bodyY() + 150, w);
			return;
		}
		var gain:Number = sc.gold * 4;
		title(c, sc.name, schoolName(sp.school).toUpperCase() + "  ·  " + sp.diff + "  ·  " +
			(usedView ? ("UNRAVELED " + sc.count + " TIME" + (sc.count > 1 ? "S" : "")) : ("WORTH " + sc.gold + " GOLD")));
		var y:Number = m.bodyY() + 90;
		y += drawSpellTags(c, sp, x, y) + 8;
		if (usedView) {
			bigStat(c, "s1", x, y, "EACH ONE GAVE", "+" + UMMagicBase.fmt(gain), schoolName(sp.school).toUpperCase() + " EXPERIENCE");
			bigStat(c, "s2", x + 240, y, "AND", "+" + UMMagicBase.fmt(gain * 4), "KNOWLEDGE PER TAG");
			y += 74;
			UMDraw.para(c, "ref", x, y, w, 40, "A record of what you have already taken apart. Use it as a reference for your theses.", 14, UMDraw.C_MUTED);
			return;
		}
		bigStat(c, "s1", x, y, schoolName(sp.school).toUpperCase() + " EXPERIENCE", "+" + UMMagicBase.fmt(gain), "4 × SCROLL VALUE");
		bigStat(c, "s2", x + 240, y, "KNOWLEDGE PER TAG", "+" + UMMagicBase.fmt(gain * 4), "4 × EXPERIENCE");
		y += 72;
		var self:UMMagic = this;
		var nm:String = sc.name;
		var bw:Number = m.button(c, "UNRAVEL SCROLL", x, y, true, m.fresh, function () { self.m.act("m|scroll|" + nm); });
		m.button(c, "UNRAVEL ALL", x + bw + 12, y, false, m.fresh, function () { self.m.act("m|scrollall"); });
		y += 44;
		UMDraw.fadeRule(c, x, y, w);
		drawLog(c, x, y + 10, w);
	}

	function detailSpell(c:MovieClip):Void
	{
		var sp:Object = spellSelected(expItems());
		var x:Number = x0(), w:Number = w0();
		if (sp == null) {
			UMDraw.text(c, "e", x, m.bodyY() + 40, w, 24, "You have not learned any registered spell yet.", 16, UMDraw.C_MUTED, UMDraw.FONT, "left", 0.5);
			return;
		}
		title(c, sp.name, schoolName(sp.school).toUpperCase() + "  ·  " + sp.diff + "  ·  DIFFICULTY ×" + sp.mod);
		var y:Number = m.bodyY() + 88;
		y += drawSpellTags(c, sp, x, y) + 6;
		// quadrados de estudo: clicar em um estuda por aquele tempo
		UMDraw.text(c, "sfor", x, y, w, 16, "CLICK TO STUDY FOR", 11, UMDraw.C_FAINT, UMDraw.FONT, "left", 2);
		y += 18;
		var gap:Number = 8;
		var bw:Number = (w - gap * 3) / 4;
		var self:UMMagic = this;
		if (studySel == undefined || studySel < 0 || studySel >= UMMagicBase.HOURS.length) studySel = 0;
		studyBoxes = [];
		for (var i:Number = 0; i < UMMagicBase.HOURS.length; i++) {
			var h:Number = UMMagicBase.HOURS[i];
			var cost:Number = studyCost(sp, h);
			var ok:Boolean = canBurn(cost);
			var xp:Number = studyXp(sp, h);
			var b:MovieClip = c.createEmptyMovieClip("hb" + i, c.getNextHighestDepth());
			b._x = x + i * (bw + gap);
			b._y = y;
			UMDraw.rect(b, 0, 0, bw, 70, 0x000000, 25);
			UMDraw.frame(b, 0, 0, bw, 70, UMDraw.C_LINE, ok ? 30 : 12, false);
			var hi:MovieClip = b.createEmptyMovieClip("hi", 1);
			UMDraw.rect(hi, 0, 0, bw, 70, 0xFFFFFF, ok ? 7 : 3);
			UMDraw.frame(hi, 0, 0, bw, 70, ok ? UMDraw.C_TEXT : UMDraw.C_FAINT, ok ? 70 : 35, false);
			hi._visible = i == studySel;
			UMDraw.text(b, "rh", 10, 6, bw - 12, 18, h + " HOURS", 12, ok ? UMDraw.C_TEXT : UMDraw.C_FAINT, UMDraw.FONT, "left", 2);
			UMDraw.text(b, "rx", 10, 24, bw - 12, 16, "+" + UMMagicBase.fmt(xp) + " experience", 11, UMDraw.C_MUTED, UMDraw.FONT, "left", 0.5);
			UMDraw.text(b, "rk", 10, 38, bw - 12, 16, "+" + UMMagicBase.fmt(xp * 4) + " knowledge", 11, UMDraw.C_MUTED, UMDraw.FONT, "left", 0.5);
			UMDraw.text(b, "rb", 10, 52, bw - 12, 16, UMMagicBase.fmt(cost) + " burnout", 11, ok ? UMDraw.C_MUTED : UMDraw.C_DANGER, UMDraw.FONT, "left", 0.5);
			b["i"] = i;
			studyBoxes.push(b);
			b.onRollOver = function () { self.setStudySel(this["i"]); };
			if (ok && m.fresh) {
				b.onRelease = function () { self.studyAt(this["i"]); };
			} else {
				b.useHandCursor = false;
			}
		}
		y += 80;
		burnBar(c, x, y + 2);
		schoolBar(c, x, y + 22, sp.school);
		y += 48;
		UMDraw.fadeRule(c, x, y, w);
		drawLog(c, x, y + 8, w);
	}

	function detailUnravel(c:MovieClip):Void
	{
		var x:Number = x0(), w:Number = w0();
		title(c, "Apply thesis", "COMBINE THESES TO UNRAVEL A SPELL");
		var y:Number = m.bodyY() + 88;
		var self:UMMagic = this;
		if (thesisSel.length == 0) {
			UMDraw.text(c, "hint", x, y + 3, w, 20, "Select theses on the left. One per tag.", 14, UMDraw.C_FAINT, UMDraw.FONT, "left", 0.3);
			y += 32;
		} else {
			var cx:Number = x;
			for (var i:Number = 0; i < thesisSel.length; i++) {
				var lbl:String = thesisSel[i].tag;
				var cw:Number = lbl.length * 8.2 + 38;
				if (cx + cw + 90 > x + w) { cx = x; y += 28; }
				var tg:String = thesisSel[i].tag, df:String = thesisSel[i].diff;
				cx += chipWithDiff(c, tg, df, cx, y) + 8;
			}
			y += 34;
		}
		var ch:Object = chance();
		bigStat(c, "c1", x, y, "SPELL DIFFICULTY", ch.diff != undefined ? ch.diff : "—", "LOWEST THESIS");
		bigStat(c, "c2", x + 200, y, "SCHOOL", ch.school != "" && ch.school != undefined ? schoolName(ch.school) : "—", ch.school != "" && ch.school != undefined ? "" : "NEEDS A SCHOOL THESIS");
		var pct:Number = ch.p * 100;
		var ptxt:String = (pct > 0 && pct < 10) ? String(Math.round(pct * 10) / 10) : String(Math.round(pct));
		UMDraw.text(c, "c3k", x + 400, y, 160, 16, "CHANCE", 11, UMDraw.C_FAINT, UMDraw.FONT, "left", 2);
		UMDraw.text(c, "c3v", x + 400, y + 12, 200, 44, ptxt + "%", 36, UMDraw.C_TEXT, UMDraw.FONT, "left", 0);
		y += 66;
		for (var f:Number = 0; f < ch.factors.length; f++) {
			var fc:Object = ch.factors[f];
			UMDraw.text(c, "fl" + f, x, y, 260, 18, fc.label, 11, UMDraw.C_MUTED, UMDraw.FONT, "left", 1.5);
			UMDraw.text(c, "fv" + f, x + 260, y, 200, 18, fc.v + " / " + ch.denom + " = " + UMDraw.colored(String(Math.round(fc.f * 100) / 100), UMDraw.C_TEXT), 11, UMDraw.C_MUTED, UMDraw.FONT, "left", 0.5);
			y += 17;
		}
		y += 8;
		var canApply:Boolean = m.fresh && ch.school != "" && ch.school != undefined && thesisSel.length >= 2;
		m.button(c, "APPLY THESIS", x, y, true, canApply, function () { self.applyThesis(); });
		burnBar(c, x + 190, y + 9);
		y += 44;
		UMDraw.fadeRule(c, x, y, w);
		drawLog(c, x, y + 8, w);
	}

	function chipWithDiff(c:MovieClip, tag:String, diff:String, x:Number, y:Number):Number
	{
		var self:UMMagic = this;
		var w:Number = chip(c, tag, x, y, true, function () { self.toggleThesis(tag, diff); });
		UMDraw.text(c, "cd" + c.getNextHighestDepth(), x + w + 4, y + 4, 90, 16, diff, 10, UMDraw.C_MUTED, UMDraw.FONT, "left", 1.5);
		return w + diff.length * 7 + 10;
	}

	function applyThesis():Void
	{
		var ch:Object = chance();
		if (ch.school == "" || ch.school == undefined || thesisSel.length < 2) return;
		var parts:Array = [];
		for (var i:Number = 0; i < thesisSel.length; i++) parts.push(thesisSel[i].tag + ":" + thesisSel[i].diff);
		thesisSel = [];
		m.act("m|apply|" + parts.join(","));
	}

	// destaque de um quadrado de horas (sem redesenhar a tela)
	function setStudySel(i:Number):Void
	{
		if (studySel == i) return;
		studySel = i;
		for (var k:Number = 0; k < studyBoxes.length; k++) studyBoxes[k]["hi"]._visible = studyBoxes[k]["i"] == i;
		m.renderBottom();   // a dica "E Study Nh" acompanha
	}

	// estuda a magia selecionada pelo tempo do quadrado i
	function studyAt(i:Number):Void
	{
		var sp:Object = spellSelected(expItems());
		if (sp == null || !m.fresh) return;
		var h:Number = UMMagicBase.HOURS[i];
		if (h == undefined || !canBurn(studyCost(sp, h))) return;
		studySel = i;
		m.act("m|study|" + sp.idx + "|" + h);
	}

	function openFilter():Void
	{
		modal = {type: "filter", tmp: expTags.slice(0)};
		renderModal();
	}

	function openThesis():Void
	{
		if (!m.fresh) return;
		modal = {type: "thesis", tag: "", diff: "NOVICE"};
		renderModal();
	}

	function closeModal():Void
	{
		modal = null;
		if (modalClip != undefined) modalClip.removeMovieClip();
		modalClip = undefined;
	}

	function renderModal():Void
	{
		if (modalClip != undefined) modalClip.removeMovieClip();
		modalClip = undefined;
		if (modal == null || m.tab != "MAGIC") return;
		var c:MovieClip = m.layer.createEmptyMovieClip("modal", 50);
		modalClip = c;
		// fundo escuro que segura os cliques (irmão do painel: um clip com onRelease
		// desligaria os botões que estivessem DENTRO dele)
		var blocker:MovieClip = c.createEmptyMovieClip("blk", 1);
		UMDraw.rect(blocker, UMMenu.FX, UMMenu.FY, UMMenu.FW, UMMenu.FH, 0x000000, 70);
		blocker.onRelease = function () { };
		blocker.useHandCursor = false;
		var pw:Number = 780;
		var px:Number = UMMenu.FX + (UMMenu.FW - pw) / 2;
		var panel:MovieClip = c.createEmptyMovieClip("panel", 10);
		var bg:MovieClip = panel.createEmptyMovieClip("bg", 1);   // fundo (desenhado no fim, com a altura usada)
		var self:UMMagic = this;
		var y:Number = 0;
		if (modal.type == "filter") {
			UMDraw.text(panel, "h", 28, 22, pw - 56, 28, "Filter by tags", 22, UMDraw.C_TEXT, UMDraw.FONT_DISPLAY, "left", 0.5);
			UMDraw.text(panel, "n", 28, 52, pw - 56, 18, "Shows only spells that have every selected tag.", 13, UMDraw.C_MUTED, UMDraw.FONT, "left", 0.5);
			y = 80;
			var all:Array = UMMagicBase.GROUPS.concat(["DIFFICULTY"]);
			for (var g:Number = 0; g < all.length; g++) {
				var list:Array = all[g] == "DIFFICULTY" ? UMMagicBase.DIFFS : groupTags[all[g]];
				if (list == undefined || list.length == 0) continue;
				y = chipGroup(panel, all[g], list, 28, y, pw - 56, modal.tmp, "filter");
			}
			y += 6;
			var fx:Number = 28;
			fx += m.button(panel, "APPLY", fx, y, true, true, function () { self.expTags = self.modal.tmp.slice(0); self.closeModal(); self.m.scroll["MAGIC EXPERIMENTS"] = 0; self.m.render(); }) + 10;
			fx += m.button(panel, "CLEAR", fx, y, false, true, function () { self.modal.tmp = []; self.renderModal(); }) + 10;
			m.button(panel, "CANCEL", fx, y, false, true, function () { self.closeModal(); });
			y += 56;
		} else if (modal.type == "thesis") {
			var md:Number = UMMagicBase.diffMod(modal.diff);
			var cost:Number = md * 10;
			var okT:Boolean = modal.tag != "" && paper >= md && ink > 0 && canBurn(cost);
			UMDraw.text(panel, "h", 28, 22, pw - 56, 28, "Write thesis", 22, UMDraw.C_TEXT, UMDraw.FONT_DISPLAY, "left", 0.5);
			UMDraw.text(panel, "n", 28, 52, pw - 56, 18, "Choose the subject and the depth of your thesis.", 13, UMDraw.C_MUTED, UMDraw.FONT, "left", 0.5);
			y = 80;
			for (var t:Number = 0; t < UMMagicBase.GROUPS.length; t++) {
				var tl:Array = groupTags[UMMagicBase.GROUPS[t]];
				if (tl == undefined || tl.length == 0) continue;
				y = chipGroup(panel, UMMagicBase.GROUPS[t], tl, 28, y, pw - 56, [modal.tag], "tag");
			}
			y = chipGroup(panel, "DIFFICULTY", UMMagicBase.DIFFS, 28, y, pw - 56, [modal.diff], "diff");
			var note:String = "Costs " + md + " Roll" + (md > 1 ? "s" : "") + " of Paper and " + cost + " burnout  ·  needs an Inkwell (never used up)";
			if (paper < md) note += "  ·  " + UMDraw.colored("not enough paper (" + paper + ")", UMDraw.C_DANGER);
			if (ink < 1) note += "  ·  " + UMDraw.colored("no Inkwell", UMDraw.C_DANGER);
			if (!canBurn(cost)) note += "  ·  " + UMDraw.colored("too much burnout", UMDraw.C_DANGER);
			UMDraw.para(panel, "cost", 28, y + 2, pw - 56, 40, note, 13, UMDraw.C_MUTED);
			y += 44;
			var tx:Number = 28;
			var tag:String = modal.tag, diff:String = modal.diff;
			tx += m.button(panel, "WRITE", tx, y, true, okT && m.fresh, function () { self.closeModal(); self.m.act("m|write|" + tag + "|" + diff); }) + 10;
			m.button(panel, "CANCEL", tx, y, false, true, function () { self.closeModal(); });
			y += 56;
		}
		// moldura do painel com a altura usada
		panel._x = px;
		panel._y = UMMenu.FY + Math.max(20, (UMMenu.FH - y) / 2);
		UMDraw.rect(bg, 0, 0, pw, y, 0x111417, 98);
		UMDraw.frame(bg, 0, 0, pw, y, UMDraw.C_LINE, 35, false);
	}

	// linha de chips de um grupo, com quebra. mode: filter | tag | diff. Retorna o novo y.
	function chipGroup(c:MovieClip, g:String, list:Array, x:Number, y:Number, w:Number, pressedList:Array, mode:String):Number
	{
		UMDraw.groupHeader(c, "g" + c.getNextHighestDepth(), x, y, 200, g);
		y += 16;
		var cx:Number = x;
		var self:UMMagic = this;
		for (var i:Number = 0; i < list.length; i++) {
			var t:String = list[i];
			var isOn:Boolean = false;
			for (var p:Number = 0; p < pressedList.length; p++) if (pressedList[p] == t) isOn = true;
			var cw:Number = t.length * 8.2 + 38;
			if (cx + cw > x + w) { cx = x; y += 27; }
			cx += chip(c, t, cx, y, isOn, makeChipFn(t, mode)) + 6;
		}
		return y + 32;
	}

	function makeChipFn(t:String, mode:String):Function
	{
		var self:UMMagic = this;
		if (mode == "filter") return function () {
			var tmp:Array = self.modal.tmp;
			var found:Number = -1;
			for (var i:Number = 0; i < tmp.length; i++) if (tmp[i] == t) found = i;
			if (found >= 0) tmp.splice(found, 1); else tmp.push(t);
			self.renderModal();
		};
		if (mode == "tag") return function () { self.modal.tag = t; self.renderModal(); };
		return function () { self.modal.diff = t; self.renderModal(); };
	}

	function renderBottomRight(c:MovieClip, y:Number):Void
	{
		var rx:Number = UMMenu.FX + UMMenu.FW - 22;
		var bx:Number = rx - 206;   // barra + porcentagem encostadas na direita
		if (diseased) UMDraw.text(c, "dis", bx - 230, y + 10, 120, 22, "BURNED OUT", 12, UMDraw.C_DANGER, UMDraw.FONT, "right", 2);
		UMDraw.text(c, "bl", bx - 100, y + 10, 96, 22, "BURNOUT", 13, UMDraw.C_MUTED, UMDraw.FONT, "right", 2);
		UMDraw.bar(c, bx, y + 14, 150, 13, burnPct(), true);
		UMDraw.text(c, "bp", bx + 156, y + 10, 50, 22, String(Math.round(burnPct())) + "%", 13, UMDraw.C_TEXT, UMDraw.FONT, "left", 0);
	}

	function keys():Array
	{
		if (modal != null) return [["Tab", "Cancel"]];
		if (m.sub == "ARTIFACTS") return [["E", "Study"], ["Up/Dn", "Select"], ["Lt/Rt", "Section"], ["Tab", "Close"]];
		if (m.sub == "SCROLLS") return [["E", "Unravel"], ["R", "Carried / Consumed"], ["Up/Dn", "Select"], ["Lt/Rt", "Section"], ["Tab", "Close"]];
		if (m.sub == "MAGIC EXPERIMENTS") return [["E", "Study " + UMMagicBase.HOURS[studySel] + "h"], ["R", "Hours"], ["F", "Filter"], ["Up/Dn", "Select"], ["Lt/Rt", "Section"], ["Tab", "Close"]];
		return [["E", "Select thesis"], ["R", "Write thesis"], ["F", "Apply"], ["Up/Dn", "Move"], ["Lt/Rt", "Section"], ["Tab", "Close"]];
	}

	function moveSelection(dir:Number):Void
	{
		if (modal != null) return;
		if (m.sub == "ARTIFACTS") {
			var a:Array = artItems();
			var i:Number = indexOfName(a, selArt);
			if (a.length > 0) selArt = a[Math.max(0, Math.min(a.length - 1, i + dir))].name;
		} else if (m.sub == "SCROLLS") {
			var s:Array = scrollItems();
			var j:Number = indexOfName(s, scrollView == "consumed" ? selUsed : selScroll);
			if (s.length > 0) {
				var nm:String = s[Math.max(0, Math.min(s.length - 1, j + dir))].name;
				if (scrollView == "consumed") selUsed = nm; else selScroll = nm;
			}
		} else if (m.sub == "MAGIC EXPERIMENTS") {
			var e:Array = expItems();
			var k:Number = 0;
			for (var q:Number = 0; q < e.length; q++) if (e[q].idx == selSpell) k = q;
			if (e.length > 0) selSpell = e[Math.max(0, Math.min(e.length - 1, k + dir))].idx;
		} else {
			thCursor = Math.max(0, Math.min(theses.length - 1, thCursor + dir));
		}
		mlog = [];
		renderListAndDetail();
	}

	function indexOfName(arr:Array, name:String):Number
	{
		for (var i:Number = 0; i < arr.length; i++) if (arr[i].name == name) return i;
		return 0;
	}

	function activate():Void
	{
		if (modal != null || !loaded) return;
		if (m.sub == "ARTIFACTS") {
			var a:Object = artSelected(artItems());
			if (a != null) m.act("m|art|" + a.name);
		} else if (m.sub == "SCROLLS") {
			if (scrollView != "carried") return;
			var sc:Object = scrollSelected(scrollItems());
			if (sc != null && sc.spell >= 0) m.act("m|scroll|" + sc.name);
		} else if (m.sub == "MAGIC EXPERIMENTS") {
			studyAt(studySel);
		} else if (theses.length > 0) {
			var t:Object = theses[Math.max(0, Math.min(theses.length - 1, thCursor))];
			toggleThesis(t.tag, t.diff);
		}
	}

	// true = a tecla foi usada aqui
	function onKey(code:Number):Boolean
	{
		if (modal != null) {
			if (code == 9 || code == 27) { closeModal(); m.renderBottom(); return true; }
			return true;
		}
		if (code == 82) {                                         // R
			if (m.sub == "SCROLLS") { setScrollView(scrollView == "carried" ? "consumed" : "carried"); return true; }
			if (m.sub == "UNRAVEL MAGIC") { openThesis(); return true; }
			if (m.sub == "MAGIC EXPERIMENTS") {
				setStudySel((studySel + 1) % UMMagicBase.HOURS.length);
				return true;
			}
		}
		if (code == 70) {                                         // F
			if (m.sub == "MAGIC EXPERIMENTS") { openFilter(); return true; }
			if (m.sub == "UNRAVEL MAGIC") { applyThesis(); return true; }
		}
		return false;
	}
}
