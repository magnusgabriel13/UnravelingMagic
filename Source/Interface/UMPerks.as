// KNOWLEDGE > PERKS: perks passivos, liberados ao atingir o knowledge da tag (sem compra).
// Os efeitos rodam na DLL (UnravelingMagic.dll, perks.cpp); "live" = já implementado.
class UMPerks
{
	static var LIST:Array = [
		{tag: "FIRE", group: "ELEMENT", tiers: [
			{lvl: 50, name: "Melting Point", desc: "Your fire ignores 25% fire resistance.", live: true},
			{lvl: 100, name: "Combustion", desc: "Fire stacks Combustion. Foes below (Magicka / 10) x stacks of Health are consumed.", live: true}]},
		{tag: "FROST", group: "ELEMENT", tiers: [
			{lvl: 50, name: "Numbing Cold", desc: "Frost damage makes foes deal 30% less physical damage for 5s.", live: true},
			{lvl: 100, name: "Freeze Necrosis", desc: "For 10s, frozen foes act slower the lower their Stamina (down to 20%).", live: true}]},
		{tag: "LIGHTNING", group: "ELEMENT", tiers: [
			{lvl: 50, name: "Human Battery", desc: "Foes dying within 10s of a shock explode, hitting enemies for 200% of their max Magicka.", live: true},
			{lvl: 100, name: "Overcharge", desc: "25% of shock damage returns as Magicka. Overflow hits nearby enemies for 200%.", live: true}]},
		{tag: "RITUAL", pair: true, group: "CAST", tiers: [
			{lvl: 50, name: "Efficient Ritualist I", desc: "Spells charge 50% faster.", live: true},
			{lvl: 100, name: "Efficient Ritualist II", desc: "Spells charge 100% faster.", live: true}]},
		{tag: "FIRING", pair: true, group: "CAST", tiers: [
			{lvl: 50, name: "Loose Mage Cannon I", desc: "25% chance to also fire another known Firing spell of the same difficulty.", live: true},
			{lvl: 100, name: "Loose Mage Cannon II", desc: "50% chance to also fire another known Firing spell of the same difficulty.", live: true}]},
		{tag: "CHANNELED", pair: true, group: "CAST", tiers: [
			{lvl: 50, name: "Intensifying Channeling I", desc: "Channeled damage grows up to +50% over 10s. Resets when you stop.", live: true},
			{lvl: 100, name: "Intensifying Channeling II", desc: "Channeled damage grows up to +100% over 10s. Resets when you stop.", live: true}]},
		{tag: "AIMED", group: "TARGET", tiers: [
			{lvl: 50, name: "Compressed Arcana Launcher", desc: "Your spell projectiles fly 1000% faster.", live: true},
			{lvl: 100, name: "Magical Ricochet", desc: "Spell projectiles bounce from the foe hit to the 2 nearest enemies within 12m.", live: true}]},
		{tag: "SELF", group: "TARGET", tiers: [
			{lvl: 50, name: "Augmented Boots", desc: "+50% movement speed while under a Self spell.", live: true},
			{lvl: 100, name: "Metamagical Selfishness", desc: "Casting a Self spell also casts another known Self spell not active on you.", live: true}]},
		{tag: "STATIONARY", pair: true, group: "TARGET", tiers: [
			{lvl: 50, name: "Proactive Preparations I", desc: "In combat, your last Rune is placed beneath you every 30s.", live: true},
			{lvl: 100, name: "Proactive Preparations II", desc: "In combat, your last Rune is placed beneath you every 15s.", live: true}]},
		{tag: "AOE", pair: true, group: "AREA", tiers: [
			{lvl: 50, name: "AA OE", desc: "Your spell areas of effect are 25% larger.", live: true},
			{lvl: 100, name: "AAA OE", desc: "Your spell areas of effect are 50% larger.", live: true}]},
		{tag: "CONCENTRATED", pair: true, group: "AREA", tiers: [
			{lvl: 50, name: "Effects Roulette I", desc: "Every 10s, a Concentrated spell hit causes frenzy, paralysis, calm or fear for 1s.", live: true},
			{lvl: 100, name: "Effects Roulette II", desc: "Every 5s, a Concentrated spell hit causes frenzy, paralysis, calm or fear for 1s.", live: true}]},
		{tag: "CLOAK", group: "AREA", tiers: [
			{lvl: 50, name: "Always Cloaked", desc: "Your last cloak turns on when combat starts and lasts until it ends.", live: true},
			{lvl: 100, name: "Vacuum Cloak", desc: "In combat, every 15s, pulls enemies within 6m toward you.", live: true}]}
	];

	// uma página por grupo de tags (3 cartas cada)
	static var PAGES:Array = ["ELEMENT", "CAST", "TARGET", "AREA"];
	static var page:Number = 0;

	static function setPage(m:UMMenuBase, p:Number):Void
	{
		page = (p + PAGES.length) % PAGES.length;
		m.render();
	}

	// AS2: closure em loop pega o último valor; a função auxiliar fixa o índice
	static function pageAction(m:UMMenuBase, p:Number):Function
	{
		return function () { UMPerks.setPage(m, p); };
	}

	// botão ON/OFF do perk (mesmo cuidado com closure em loop)
	static function toggleAction(m:UMMenuBase, tag:String, lvl:Number, turnOn:Boolean, pair:Boolean):Function
	{
		return function () { m.togglePerk(tag, lvl, turnOn, pair); };
	}

	static function isOff(m:UMMenuBase, tag:String, lvl:Number):Boolean
	{
		return m.perkOff != undefined && m.perkOff[tag + "|" + lvl] == true;
	}

	static function level(m:UMMenuBase, tag:String):Number
	{
		var k:Object = m.knowOf(tag);
		return k != null ? Math.floor(k.value) : m.magic.startLvl;
	}

	static function render(m:UMMenuBase, c:MovieClip):Void
	{
		var x:Number = UMMenu.FX + 40;
		var w:Number = UMMenu.FW - 80;
		var y:Number = m.bodyY() + 16;
		UMDraw.text(c, "t", x, y, 500, 40, "Perks", 30, UMDraw.C_TEXT, UMDraw.FONT_DISPLAY, "left", 0.5);
		UMDraw.text(c, "st", x, y + 40, 700, 18, "PASSIVE  ·  UNLOCKED BY REACHING THE KNOWLEDGE SHOWN  ·  ON/OFF TO TOGGLE", 13, UMDraw.C_MUTED, UMDraw.FONT, "left", 2);
		var bx:Number = x;
		for (var g:Number = 0; g < PAGES.length; g++) {
			bx += m.button(c, PAGES[g], bx, y + 70, g == page, true, pageAction(m, g)) + 10;
		}
		var items:Array = [];
		for (var i:Number = 0; i < LIST.length; i++) {
			if (LIST[i].group == PAGES[page]) items.push(LIST[i]);
		}
		var gap:Number = 24;
		var cw:Number = (w - gap * 2) / 3;
		var top:Number = y + 118;
		for (var j:Number = 0; j < items.length; j++) {
			card(m, c, "p" + j, x + j * (cw + gap), top, cw, items[j]);
		}
	}

	static function card(m:UMMenuBase, c:MovieClip, name:String, x:Number, y:Number, w:Number, p:Object):Void
	{
		var lvl:Number = level(m, p.tag);
		var col:Number = UMDraw.groupColor(p.group, p.tag);
		var h:Number = 270;
		UMDraw.rect(c, x, y, w, h, 0xFFFFFF, 3);
		UMDraw.frame(c, x, y, w, h, col, 25, false);
		UMDraw.tagIcon(c, p.tag, x + 16, y + 16, 20, col);
		UMDraw.text(c, name + "h", x + 44, y + 15, w - 120, 22, p.tag, 15, UMDraw.C_TEXT, UMDraw.FONT, "left", 2);
		UMDraw.text(c, name + "l", x + w - 76, y + 15, 60, 22, String(lvl), 15, lvl >= 100 ? UMDraw.C_ACCENT : UMDraw.C_TEXT, UMDraw.FONT, "right", 0);
		UMDraw.barC(c, x + 16, y + 46, w - 32, 6, lvl, UMDraw.GOLD);
		var ty:Number = y + 70;
		for (var t:Number = 0; t < p.tiers.length; t++) {
			var tier:Object = p.tiers[t];
			var unlocked:Boolean = lvl >= tier.lvl;
			var canToggle:Boolean = unlocked && tier.live;
			var isOn:Boolean = canToggle && !isOff(m, p.tag, tier.lvl);
			var nc:Number = isOn ? col : UMDraw.C_FAINT;
			var tc:Number = isOn ? UMDraw.C_TEXT : UMDraw.C_MUTED;
			UMDraw.text(c, name + "n" + t, x + 16, ty, 40, 20, String(tier.lvl), 13, nc, UMDraw.FONT, "left", 1);
			UMDraw.text(c, name + "m" + t, x + 52, ty, w - 130, 20, tier.name, tier.name.length > 20 ? 14 : 16, isOn ? UMDraw.C_TEXT : UMDraw.C_MUTED, UMDraw.FONT, "left", 0.5);
			if (canToggle) {
				// liberado: botão ON/OFF (desligado = o efeito não roda, até ligar de novo)
				var label:String = isOn ? "ON" : "OFF";
				var bw:Number = label.length * 9.5 + 34;
				m.button(c, label, x + w - 16 - bw, ty - 8, isOn, true, toggleAction(m, p.tag, tier.lvl, !isOn, p.pair == true));
			} else {
				var status:String = !tier.live ? "SOON" : "LOCKED";
				UMDraw.text(c, name + "s" + t, x + w - 86, ty + 1, 70, 18, status, 11, UMDraw.C_FAINT, UMDraw.FONT, "right", 2);
			}
			UMDraw.para(c, name + "d" + t, x + 52, ty + 24, w - 68, 60, tier.desc, 13, tc);
			ty += 98;
		}
	}
}
