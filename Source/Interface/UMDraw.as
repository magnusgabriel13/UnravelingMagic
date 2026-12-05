/*
  Unraveling Magic - helpers de desenho para o menu (Scaleform / ActionScript 2).
  Tudo é vetorial e desenhado por código, então não há imagens externas.
*/
class UMDraw
{
	// Fontes do próprio Skyrim (mapeadas pelo fontconfig.txt do jogo; funcionam em qualquer idioma)
	static var FONT:String = "$EverywhereMediumFont";
	static var FONT_LIGHT:String = "$EverywhereFont";
	static var FONT_BOLD:String = "$EverywhereBoldFont";
	static var FONT_DISPLAY:String = "$SkyrimBooks";

	// Paleta (mesma do protótipo)
	static var C_TEXT:Number = 0xE9E4D6;
	static var C_MUTED:Number = 0x9A958A;
	static var C_FAINT:Number = 0x5F5C56;
	static var C_LINE:Number = 0xD6D0C0;
	static var C_ACCENT:Number = 0xD9C38A;
	static var C_OK:Number = 0x9FCF8F;
	static var C_DANGER:Number = 0xD27A6A;
	static var C_BG:Number = 0x0B0D0F;

	static function hex(c:Number):String
	{
		var s:String = c.toString(16);
		while (s.length < 6) s = "0" + s;
		return "#" + s;
	}

	static function colored(text:String, c:Number):String
	{
		return "<font color=\"" + hex(c) + "\">" + text + "</font>";
	}

	static function esc(s:String):String
	{
		var out:String = "";
		for (var i:Number = 0; i < s.length; i++) {
			var ch:String = s.charAt(i);
			if (ch == "<") out += "&lt;";
			else if (ch == ">") out += "&gt;";
			else if (ch == "&") out += "&amp;";
			else out += ch;
		}
		return out;
	}

	static function noLine(mc:MovieClip):Void
	{
		mc.lineStyle(undefined, 0, 0);
	}

	static function rect(mc:MovieClip, x:Number, y:Number, w:Number, h:Number, color:Number, alpha:Number):Void
	{
		noLine(mc);
		mc.beginFill(color, alpha);
		mc.moveTo(x, y);
		mc.lineTo(x + w, y);
		mc.lineTo(x + w, y + h);
		mc.lineTo(x, y + h);
		mc.lineTo(x, y);
		mc.endFill();
	}

	static function frame(mc:MovieClip, x:Number, y:Number, w:Number, h:Number, color:Number, alpha:Number, dashed:Boolean):Void
	{
		mc.lineStyle(1, color, alpha);
		if (!dashed) {
			mc.moveTo(x, y);
			mc.lineTo(x + w, y);
			mc.lineTo(x + w, y + h);
			mc.lineTo(x, y + h);
			mc.lineTo(x, y);
		} else {
			dashLine(mc, x, y, x + w, y);
			dashLine(mc, x + w, y, x + w, y + h);
			dashLine(mc, x + w, y + h, x, y + h);
			dashLine(mc, x, y + h, x, y);
		}
		noLine(mc);
	}

	static function dashLine(mc:MovieClip, x1:Number, y1:Number, x2:Number, y2:Number):Void
	{
		var len:Number = Math.sqrt((x2 - x1) * (x2 - x1) + (y2 - y1) * (y2 - y1));
		var n:Number = Math.floor(len / 6);
		for (var i:Number = 0; i < n; i += 2) {
			mc.moveTo(x1 + (x2 - x1) * i / n, y1 + (y2 - y1) * i / n);
			mc.lineTo(x1 + (x2 - x1) * (i + 1) / n, y1 + (y2 - y1) * (i + 1) / n);
		}
	}

	static function hline(mc:MovieClip, x1:Number, x2:Number, y:Number, color:Number, alpha:Number):Void
	{
		mc.lineStyle(1, color, alpha);
		mc.moveTo(x1, y);
		mc.lineTo(x2, y);
		noLine(mc);
	}

	static function vline(mc:MovieClip, x:Number, y1:Number, y2:Number, color:Number, alpha:Number):Void
	{
		mc.lineStyle(1, color, alpha);
		mc.moveTo(x, y1);
		mc.lineTo(x, y2);
		noLine(mc);
	}

	// Linha que some nas pontas (o "rule" do protótipo)
	static function fadeRule(mc:MovieClip, x:Number, y:Number, w:Number):Void
	{
		noLine(mc);
		mc.beginGradientFill("linear", [C_LINE, C_LINE, C_LINE], [0, 55, 0], [0, 128, 255],
			{matrixType: "box", x: x, y: y, w: w, h: 1, r: 0});
		mc.moveTo(x, y);
		mc.lineTo(x + w, y);
		mc.lineTo(x + w, y + 1);
		mc.lineTo(x, y + 1);
		mc.lineTo(x, y);
		mc.endFill();
	}

	static function ellipsePath(mc:MovieClip, cx:Number, cy:Number, rx:Number, ry:Number):Void
	{
		var seg:Number = Math.PI / 4;
		var k:Number = Math.cos(seg / 2);
		mc.moveTo(cx + rx, cy);
		for (var i:Number = 1; i <= 8; i++) {
			var a:Number = i * seg;
			var ac:Number = a - seg / 2;
			mc.curveTo(cx + rx / k * Math.cos(ac), cy + ry / k * Math.sin(ac), cx + rx * Math.cos(a), cy + ry * Math.sin(a));
		}
	}

	static function disc(mc:MovieClip, cx:Number, cy:Number, r:Number, color:Number, alpha:Number):Void
	{
		noLine(mc);
		mc.beginFill(color, alpha);
		ellipsePath(mc, cx, cy, r, r);
		mc.endFill();
	}

	// Halo verde arredondado da aba ALCHEMY (gradiente radial que some no fundo)
	// halo verde (ALCHEMY)
	static function halo(mc:MovieClip, x:Number, y:Number, w:Number, h:Number, strong:Boolean):Void
	{
		haloTint(mc, x, y, w, h, strong, [0x60C874, 0x348C4C, 0x164624, 0x164624]);
	}

	// halo azul (MAGIC)
	static function haloBlue(mc:MovieClip, x:Number, y:Number, w:Number, h:Number, strong:Boolean):Void
	{
		haloTint(mc, x, y, w, h, strong, [0x64A6F0, 0x3466B4, 0x162E5E, 0x162E5E]);
	}

	static function haloTint(mc:MovieClip, x:Number, y:Number, w:Number, h:Number, strong:Boolean, cols:Array):Void
	{
		noLine(mc);
		var alphas:Array = strong ? [75, 42, 12, 0] : [50, 28, 8, 0];
		mc.beginGradientFill("radial", cols, alphas, [0, 115, 190, 255],
			{matrixType: "box", x: x, y: y, w: w, h: h, r: 0});
		ellipsePath(mc, x + w / 2, y + h / 2, w / 2, h / 2);
		mc.endFill();
	}

	// Losango pequeno (os "pips" de essência conhecida)
	static function pip(mc:MovieClip, cx:Number, cy:Number, filled:Boolean, color:Number):Void
	{
		var r:Number = 4.5;
		if (filled) {
			noLine(mc);
			mc.beginFill(color, 100);
		} else {
			mc.lineStyle(1, C_FAINT, 100);
		}
		mc.moveTo(cx, cy - r);
		mc.lineTo(cx + r, cy);
		mc.lineTo(cx, cy + r);
		mc.lineTo(cx - r, cy);
		mc.lineTo(cx, cy - r);
		if (filled) mc.endFill();
		noLine(mc);
	}

	// Barra de progresso da skill, no estilo das estações de crafting
	static function skillBar(mc:MovieClip, x:Number, y:Number, w:Number, h:Number, pct:Number):Void
	{
		bar(mc, x, y, w, h, pct, false);
	}

	// Preenchimentos das barras (claro -> escuro)
	static var BLUE:Array = [0xCFE8FF, 0x6FB2FF, 0x2F6FD0, 0x1D4A98];
	static var RED:Array = [0xFFD0C8, 0xFF7A66, 0xC8322A, 0x8A1E1A];
	static var PURPLE:Array = [0xE6D4FF, 0xB07CF2, 0x7440C4, 0x48237E];
	static var JUICE:Array = [0xF3E6FF, 0xC9A8F5, 0x9466D6, 0x5E3A96];
	static var GOLD:Array = [0xFFF1C8, 0xE8C86A, 0xB48A2E, 0x7A5A1A];

	// halo roxo (ENCHANTING) e dourado (KNOWLEDGE)
	static function haloPurple(mc:MovieClip, x:Number, y:Number, w:Number, h:Number, strong:Boolean):Void
	{
		haloTint(mc, x, y, w, h, strong, [0xB07CF2, 0x6A3CB4, 0x2A1650, 0x2A1650]);
	}

	static function haloGold(mc:MovieClip, x:Number, y:Number, w:Number, h:Number, strong:Boolean):Void
	{
		haloTint(mc, x, y, w, h, strong, [0xF0CF6A, 0xB48A2E, 0x4A3812, 0x4A3812]);
	}

	// Mesma barra; red = vermelha (burnout)
	static function bar(mc:MovieClip, x:Number, y:Number, w:Number, h:Number, pct:Number, red:Boolean):Void
	{
		barC(mc, x, y, w, h, pct, red ? RED : BLUE);
	}

	// Gema facetada (soul gem) ou lasca (fragmento), centrada em (cx, cy)
	static function gem(mc:MovieClip, cx:Number, cy:Number, r:Number, color:Number, shard:Boolean):Void
	{
		mc.lineStyle(1.5, color, 100);
		if (shard) {
			mc.moveTo(cx - r * 0.3, cy - r);
			mc.lineTo(cx + r * 0.6, cy - r * 0.2);
			mc.lineTo(cx + r * 0.2, cy + r);
			mc.lineTo(cx - r * 0.6, cy + r * 0.3);
			mc.lineTo(cx - r * 0.3, cy - r);
		} else {
			mc.moveTo(cx - r * 0.55, cy - r * 0.75);
			mc.lineTo(cx + r * 0.55, cy - r * 0.75);
			mc.lineTo(cx + r, cy - r * 0.2);
			mc.lineTo(cx, cy + r);
			mc.lineTo(cx - r, cy - r * 0.2);
			mc.lineTo(cx - r * 0.55, cy - r * 0.75);
			mc.moveTo(cx - r, cy - r * 0.2);
			mc.lineTo(cx + r, cy - r * 0.2);
			mc.moveTo(cx - r * 0.25, cy - r * 0.75);
			mc.lineTo(cx, cy + r);
			mc.lineTo(cx + r * 0.25, cy - r * 0.75);
		}
		noLine(mc);
	}

	// Ícone de arma (kind 0: espada) ou vestuário (escudo), caixa size x size em (x, y)
	static function itemIcon(mc:MovieClip, x:Number, y:Number, size:Number, kind:Number, color:Number):Void
	{
		var s:Number = size;
		mc.lineStyle(1.5, color, 100);
		if (kind == 0) {
			mc.moveTo(x + s * 0.85, y);
			mc.lineTo(x + s * 0.25, y + s * 0.6);
			mc.moveTo(x + s * 0.1, y + s * 0.45);
			mc.lineTo(x + s * 0.4, y + s * 0.75);
			mc.moveTo(x + s * 0.28, y + s * 0.62);
			mc.lineTo(x, y + s * 0.9);
		} else {
			mc.moveTo(x + s * 0.1, y);
			mc.lineTo(x + s * 0.9, y);
			mc.lineTo(x + s * 0.9, y + s * 0.45);
			mc.curveTo(x + s * 0.85, y + s * 0.85, x + s * 0.5, y + s);
			mc.curveTo(x + s * 0.15, y + s * 0.85, x + s * 0.1, y + s * 0.45);
			mc.lineTo(x + s * 0.1, y);
		}
		noLine(mc);
	}

	// Barra com o preenchimento em cols (4 cores, de cima para baixo)
	static function barC(mc:MovieClip, x:Number, y:Number, w:Number, h:Number, pct:Number, cols:Array):Void
	{
		var cap:Number = 7;
		noLine(mc);
		// moldura prateada
		mc.beginGradientFill("linear", [0xB9B6AE, 0x6C6A65, 0x3A3936, 0x8D8A83], [100, 100, 100, 100], [0, 115, 140, 255],
			{matrixType: "box", x: x, y: y, w: w, h: h, r: Math.PI / 2});
		hexPath(mc, x, y, w, h, cap);
		mc.endFill();
		// interior escuro
		mc.beginFill(0x08090B, 100);
		hexPath(mc, x + 1.5, y + 1.5, w - 3, h - 3, cap - 1);
		mc.endFill();
		// preenchimento azul
		var fw:Number = (w - 12) * Math.max(0, Math.min(1, pct / 100));
		if (fw > 0.5) {
			mc.beginGradientFill("linear", cols, [100, 100, 100, 100], [0, 90, 180, 255],
				{matrixType: "box", x: x, y: y + 3.5, w: w, h: h - 7, r: Math.PI / 2});
			mc.moveTo(x + 6, y + 3.5);
			mc.lineTo(x + 6 + fw, y + 3.5);
			mc.lineTo(x + 6 + fw, y + h - 3.5);
			mc.lineTo(x + 6, y + h - 3.5);
			mc.lineTo(x + 6, y + 3.5);
			mc.endFill();
		}
	}

	static function hexPath(mc:MovieClip, x:Number, y:Number, w:Number, h:Number, cap:Number):Void
	{
		mc.moveTo(x + cap, y);
		mc.lineTo(x + w - cap, y);
		mc.lineTo(x + w, y + h / 2);
		mc.lineTo(x + w - cap, y + h);
		mc.lineTo(x + cap, y + h);
		mc.lineTo(x, y + h / 2);
		mc.lineTo(x + cap, y);
	}

	// Os textos vêm de campos "modelo" gerados no SWF (UMText_0..3), já ligados às fontes do jogo
	// importadas de gfxfontlib.swf. Campos criados só por código não acham essas fontes no Skyrim.
	// Só $EverywhereMediumFont (UMText_0) carrega de forma confiável no Skyrim; as outras fontes
	// apareciam como quadrados. Todas as variações usam esse modelo por enquanto.
	static function linkFor(font:String):String
	{
		return "UMText_0";
	}

	static function newField(parent:MovieClip, name:String, x:Number, y:Number, w:Number, h:Number, font:String):TextField
	{
		var holder:MovieClip = parent.attachMovie(linkFor(font), name, parent.getNextHighestDepth());
		holder._x = x;
		holder._y = y;
		var tf:TextField = holder["tf"];
		tf._x = 0;
		tf._y = 0;
		tf._width = w;
		tf._height = h;
		tf.embedFonts = true;
		return tf;
	}

	// Cor, tamanho e alinhamento vão dentro do próprio HTML: o Scaleform ignora o
	// formato padrão quando o texto é atribuído via htmlText.
	static function wrap(html:String, size:Number, color:Number, align:String, spacing:Number):String
	{
		return "<p align=\"" + align + "\"><font size=\"" + size + "\" color=\"" + hex(color) + "\" letterSpacing=\"" + spacing + "\">"
			+ html + "</font></p>";
	}

	static function text(parent:MovieClip, name:String, x:Number, y:Number, w:Number, h:Number,
		html:String, size:Number, color:Number, font:String, align:String, spacing:Number):TextField
	{
		var tf:TextField = newField(parent, name, x, y, w, h, font);
		tf.selectable = false;
		tf.multiline = false;
		tf.wordWrap = false;
		tf.html = true;
		var fmt:TextFormat = new TextFormat();
		fmt.size = size;
		fmt.color = color;
		fmt.align = align;
		fmt["letterSpacing"] = spacing;
		tf.setNewTextFormat(fmt);
		tf.htmlText = wrap(html, size, color, align, spacing);
		return tf;
	}

	static function para(parent:MovieClip, name:String, x:Number, y:Number, w:Number, h:Number,
		html:String, size:Number, color:Number):TextField
	{
		var tf:TextField = newField(parent, name, x, y, w, h, FONT_LIGHT);
		tf.selectable = false;
		tf.multiline = true;
		tf.wordWrap = true;
		tf.html = true;
		tf.htmlText = wrap(html, size, color, "left", 0.3);
		return tf;
	}

	// Campo de digitação (busca)
	static function input(parent:MovieClip, name:String, x:Number, y:Number, w:Number, h:Number, size:Number, color:Number):TextField
	{
		var tf:TextField = newField(parent, name, x, y, w, h, FONT_LIGHT);
		tf.html = false;
		tf.type = "input";
		tf.selectable = true;
		tf.multiline = false;
		tf.wordWrap = false;
		tf.maxChars = 40;
		var fmt:TextFormat = new TextFormat();
		fmt.size = size;
		fmt.color = color;
		fmt.align = "left";
		tf.setNewTextFormat(fmt);
		tf.textColor = color;
		return tf;
	}

	// =========================================================================
	// Ícones das essências — todos só em contorno, caixa de 40x40 (iguais ao protótipo)
	// =========================================================================
	static function glyph(mc:MovieClip, id:String, x:Number, y:Number, size:Number, color:Number, alpha:Number):Void
	{
		var s:Number = size / 40;
		var t:Number = Math.max(1, 2 * s);
		mc.lineStyle(t, color, alpha);
		var X = function (v:Number):Number { return x + v * s; };
		var Y = function (v:Number):Number { return y + v * s; };
		// o Papyrus pode mudar maiúsculas dos nomes (ex.: "Time" chegava como "time")
		var g:String = String(id).toLowerCase();

		if (g == "frost") {
			seg(mc, X(20), Y(4), X(20), Y(36));
			seg(mc, X(6), Y(12), X(34), Y(28));
			seg(mc, X(6), Y(28), X(34), Y(12));
			poly(mc, [X(15), Y(6), X(20), Y(10), X(25), Y(6)], false);
			poly(mc, [X(15), Y(34), X(20), Y(30), X(25), Y(34)], false);
		} else if (g == "fire") {
			mc.moveTo(X(20), Y(4));
			mc.curveTo(X(30), Y(12), X(30), Y(23));
			mc.curveTo(X(30), Y(33), X(20), Y(33));
			mc.curveTo(X(10), Y(33), X(10), Y(23));
			mc.curveTo(X(10), Y(17), X(15), Y(13));
			mc.curveTo(X(15), Y(19), X(19), Y(19));
			mc.curveTo(X(16), Y(11), X(20), Y(4));
		} else if (g == "lightning") {
			poly(mc, [X(23), Y(3), X(9), Y(23), X(19), Y(23), X(16), Y(37), X(32), Y(15), X(22), Y(15)], true);
		} else if (g == "life") {
			mc.moveTo(X(20), Y(34));
			mc.curveTo(X(3), Y(22), X(6), Y(12));
			mc.curveTo(X(9), Y(6), X(14), Y(6.5));
			mc.curveTo(X(18), Y(7), X(20), Y(11));
			mc.curveTo(X(22), Y(7), X(26), Y(6.5));
			mc.curveTo(X(31), Y(6), X(34), Y(12));
			mc.curveTo(X(37), Y(22), X(20), Y(34));
		} else if (g == "death") {
			mc.moveTo(X(20), Y(4));
			mc.curveTo(X(6), Y(4), X(6), Y(17.5));
			mc.curveTo(X(6), Y(24), X(11.5), Y(27.4));
			mc.lineTo(X(11.5), Y(33));
			mc.lineTo(X(13), Y(34.5));
			mc.lineTo(X(27), Y(34.5));
			mc.lineTo(X(28.5), Y(33));
			mc.lineTo(X(28.5), Y(27.4));
			mc.curveTo(X(34), Y(24), X(34), Y(17.5));
			mc.curveTo(X(34), Y(4), X(20), Y(4));
			ellipsePath(mc, X(14), Y(18.5), 3.5 * s, 3.5 * s);
			ellipsePath(mc, X(26), Y(18.5), 3.5 * s, 3.5 * s);
			poly(mc, [X(20), Y(23.5), X(17.8), Y(27.1), X(22.2), Y(27.1)], true);
			seg(mc, X(16.5), Y(30.5), X(16.5), Y(34.5));
			seg(mc, X(20), Y(30.5), X(20), Y(34.5));
			seg(mc, X(23.5), Y(30.5), X(23.5), Y(34.5));
		} else if (g == "mind") {
			mc.moveTo(X(3), Y(20));
			mc.curveTo(X(11.5), Y(8), X(20), Y(8));
			mc.curveTo(X(28.5), Y(8), X(37), Y(20));
			mc.curveTo(X(28.5), Y(32), X(20), Y(32));
			mc.curveTo(X(11.5), Y(32), X(3), Y(20));
			noLine(mc);
			mc.beginFill(color, alpha);
			ellipsePath(mc, X(20), Y(20), 5 * s, 5 * s);
			mc.endFill();
		} else if (g == "balance") {
			seg(mc, X(20), Y(6), X(20), Y(34));
			seg(mc, X(8), Y(12), X(32), Y(12));
			seg(mc, X(12), Y(34), X(28), Y(34));
			poly(mc, [X(8), Y(12), X(3), Y(22), X(13), Y(22)], true);
			poly(mc, [X(32), Y(12), X(27), Y(22), X(37), Y(22)], true);
		} else if (g == "energy") {
			poly(mc, [X(20), Y(3), X(23), Y(15), X(35), Y(10), X(26.5), Y(20), X(35), Y(30), X(23), Y(25),
				X(20), Y(37), X(17), Y(25), X(5), Y(30), X(13.5), Y(20), X(5), Y(10), X(17), Y(15)], true);
		} else if (g == "time") {
			seg(mc, X(10), Y(4), X(30), Y(4));
			seg(mc, X(10), Y(36), X(30), Y(36));
			// mesmas curvas em "S" do protótipo (cada curva cúbica do SVG vira duas quadráticas)
			mc.moveTo(X(12), Y(4));
			mc.curveTo(X(12), Y(10.5), X(20), Y(13.5));
			mc.curveTo(X(28), Y(16.5), X(28), Y(20));
			mc.curveTo(X(28), Y(23.5), X(20), Y(26.5));
			mc.curveTo(X(12), Y(29.5), X(12), Y(36));
			mc.moveTo(X(28), Y(4));
			mc.curveTo(X(28), Y(10.5), X(20), Y(13.5));
			mc.curveTo(X(12), Y(16.5), X(12), Y(20));
			mc.curveTo(X(12), Y(23.5), X(20), Y(26.5));
			mc.curveTo(X(28), Y(29.5), X(28), Y(36));
		} else if (g == "dimension") {
			ellipsePath(mc, X(20), Y(20), 16 * s, 16 * s);
			ellipsePath(mc, X(20), Y(20), 16 * s, 6 * s);
			noLine(mc);
			mc.beginFill(color, alpha);
			ellipsePath(mc, X(20), Y(20), 3 * s, 3 * s);
			mc.endFill();
		} else {
			// Mystery / desconhecido: losango com "?"
			poly(mc, [X(20), Y(3), X(36), Y(20), X(20), Y(37), X(4), Y(20)], true);
			mc.moveTo(X(15), Y(16));
			mc.curveTo(X(15), Y(11), X(20), Y(11));
			mc.curveTo(X(25), Y(11), X(25), Y(16));
			mc.curveTo(X(25), Y(19), X(22), Y(20.5));
			mc.curveTo(X(20), Y(21.5), X(20), Y(24));
			noLine(mc);
			mc.beginFill(color, alpha);
			ellipsePath(mc, X(20), Y(29), 1.6 * s, 1.6 * s);
			mc.endFill();
		}
		noLine(mc);
	}

	// =========================================================================
	// Ícones das TAGS da aba MAGIC (mesmo estilo vazado, caixa 40x40)
	// =========================================================================
	static function groupColor(group:String, tag:String):Number
	{
		var t:String = String(tag).toUpperCase();
		if (t == "FIRE") return 0xFF9A5C;
		if (t == "APOCALYPTIC") return 0xF2562A;
		if (t == "MYSTIC") return 0xB98CFF;
		if (t == "FROST") return 0xA9D6FF;
		if (t == "LIGHTNING") return 0xC3B3FF;
		switch (String(group).toUpperCase()) {
			case "SCHOOL": return 0xD9C38A;
			case "TARGET": return 0x9CC4E4;
			case "CAST": return 0xC7B8E8;
			case "AREA": return 0x8FD3C0;
			case "EFFECT": return 0xE3A3A3;
			case "PLANE": return 0x3FE6F2;
		}
		return C_MUTED;
	}

	// título de grupo de tags; PLANE ganha o ícone de portal e o nome PLANES
	static function groupHeader(mc:MovieClip, name:String, x:Number, y:Number, w:Number, g:String):Void
	{
		var label:String = g;
		var tx:Number = x;
		if (g == "PLANE") {
			var ic:MovieClip = mc.createEmptyMovieClip(name + "_ic", mc.getNextHighestDepth());
			tagIcon(ic, "PORTAL", x + 2, y + 1, 13, groupColor("PLANE", "")); // mesmo tamanho; espaço vazio dos dois lados (o oval é estreito)
			label = "PLANES";
			tx = x + 22;
		}
		text(mc, name, tx, y, w - (tx - x), 16, label, 10, C_FAINT, FONT, "left", 2);
	}
	static function tagIcon(mc:MovieClip, tag:String, x:Number, y:Number, size:Number, color:Number):Void
	{
		var t:String = String(tag).toUpperCase();
		if (t == "FIRE" || t == "FROST" || t == "LIGHTNING" || t == "MIND") { glyph(mc, t, x, y, size, color, 100); return; }
		var s:Number = size / 40;
		mc.lineStyle(Math.max(1, 2 * s), color, 100);
		var X = function (v:Number):Number { return x + v * s; };
		var Y = function (v:Number):Number { return y + v * s; };
		var i:Number;
		if (t == "DESTRUCTION") {
			poly(mc, [X(36), Y(20), X(26.5), Y(22.7), X(31.3), Y(31.3), X(22.7), Y(26.5), X(20), Y(36), X(17.3), Y(26.5), X(8.7), Y(31.3),
				X(13.5), Y(22.7), X(4), Y(20), X(13.5), Y(17.3), X(8.7), Y(8.7), X(17.3), Y(13.5), X(20), Y(4), X(22.7), Y(13.5),
				X(31.3), Y(8.7), X(26.5), Y(17.3)], true);
		} else if (t == "RESTORATION") {
			ellipsePath(mc, X(20), Y(20), 7 * s, 7 * s);
			seg(mc, X(20), Y(4), X(20), Y(9)); seg(mc, X(20), Y(31), X(20), Y(36));
			seg(mc, X(4), Y(20), X(9), Y(20)); seg(mc, X(31), Y(20), X(36), Y(20));
			seg(mc, X(8.7), Y(8.7), X(12.2), Y(12.2)); seg(mc, X(27.8), Y(27.8), X(31.3), Y(31.3));
			seg(mc, X(8.7), Y(31.3), X(12.2), Y(27.8)); seg(mc, X(27.8), Y(12.2), X(31.3), Y(8.7));
		} else if (t == "ALTERATION") {
			mc.moveTo(X(8), Y(18)); mc.curveTo(X(13), Y(6), X(29), Y(11));
			poly(mc, [X(29), Y(5), X(29), Y(11), X(23), Y(11)], false);
			mc.moveTo(X(32), Y(22)); mc.curveTo(X(27), Y(34), X(11), Y(29));
			poly(mc, [X(11), Y(35), X(11), Y(29), X(17), Y(29)], false);
		} else if (t == "ILLUSION") {
			mc.moveTo(X(8), Y(10)); mc.curveTo(X(20), Y(4), X(32), Y(10));
			mc.curveTo(X(32), Y(29), X(20), Y(34)); mc.curveTo(X(8), Y(29), X(8), Y(10));
			mc.moveTo(X(12), Y(17)); mc.curveTo(X(15), Y(14.5), X(18), Y(17));
			mc.moveTo(X(22), Y(17)); mc.curveTo(X(25), Y(14.5), X(28), Y(17));
			mc.moveTo(X(15), Y(26)); mc.curveTo(X(20), Y(28.5), X(25), Y(26));
		} else if (t == "CONJURATION") {
			mc.moveTo(X(20), Y(20));
			for (i = 1; i <= 44; i++) {
				var a:Number = i * 0.33;
				var r:Number = 0.8 + i * 0.33;
				mc.lineTo(X(20 + r * Math.cos(a)), Y(20 + r * Math.sin(a)));
			}
		} else if (t == "AIMED") {
			ellipsePath(mc, X(20), Y(20), 11 * s, 11 * s);
			seg(mc, X(20), Y(3), X(20), Y(12)); seg(mc, X(20), Y(28), X(20), Y(37));
			seg(mc, X(3), Y(20), X(12), Y(20)); seg(mc, X(28), Y(20), X(37), Y(20));
			dot(mc, X(20), Y(20), 1.6 * s, color);
		} else if (t == "STATIONARY") {
			ellipsePath(mc, X(20), Y(31), 15 * s, 5 * s);
			poly(mc, [X(20), Y(5), X(27), Y(15), X(20), Y(25), X(13), Y(15)], true);
			seg(mc, X(20), Y(9), X(20), Y(21));
		} else if (t == "SELF") {
			ellipsePath(mc, X(20), Y(12), 6 * s, 6 * s);
			mc.moveTo(X(8), Y(36)); mc.curveTo(X(8), Y(23), X(20), Y(23)); mc.curveTo(X(32), Y(23), X(32), Y(36));
		} else if (t == "CHANNELED") {
			for (i = 0; i < 3; i++) {
				var wy:Number = 13 + i * 7;
				mc.moveTo(X(4), Y(wy));
				mc.curveTo(X(10), Y(wy - 5), X(16), Y(wy)); mc.curveTo(X(22), Y(wy + 5), X(28), Y(wy));
				mc.curveTo(X(32), Y(wy - 3), X(36), Y(wy));
			}
		} else if (t == "FIRING") {
			seg(mc, X(8), Y(32), X(31), Y(9));
			poly(mc, [X(22), Y(8), X(32), Y(8), X(32), Y(18)], false);
			seg(mc, X(5), Y(23), X(12), Y(17)); seg(mc, X(14), Y(35), X(20), Y(28));
		} else if (t == "RITUAL") {
			ellipsePath(mc, X(20), Y(20), 15 * s, 15 * s);
			poly(mc, [X(20), Y(5), X(33), Y(27.5), X(7), Y(27.5)], true);
			dot(mc, X(20), Y(20), 1.6 * s, color);
		} else if (t == "CONCENTRATED") {
			ellipsePath(mc, X(20), Y(20), 5 * s, 5 * s);
			seg(mc, X(4), Y(20), X(12), Y(20)); seg(mc, X(28), Y(20), X(36), Y(20));
			seg(mc, X(20), Y(4), X(20), Y(12)); seg(mc, X(20), Y(28), X(20), Y(36));
			poly(mc, [X(9), Y(17), X(12), Y(20), X(9), Y(23)], false); poly(mc, [X(31), Y(17), X(28), Y(20), X(31), Y(23)], false);
			poly(mc, [X(17), Y(9), X(20), Y(12), X(23), Y(9)], false); poly(mc, [X(17), Y(31), X(20), Y(28), X(23), Y(31)], false);
		} else if (t == "AOE") {
			ellipsePath(mc, X(20), Y(20), 9.5 * s, 9.5 * s);
			for (i = 0; i < 16; i++) {
				var a0:Number = i * Math.PI / 8;
				var a1:Number = a0 + Math.PI / 14;
				mc.moveTo(X(20 + 16 * Math.cos(a0)), Y(20 + 16 * Math.sin(a0)));
				mc.lineTo(X(20 + 16 * Math.cos(a1)), Y(20 + 16 * Math.sin(a1)));
			}
			dot(mc, X(20), Y(20), 3.5 * s, color);
		} else if (t == "CLOAK") {
			mc.moveTo(X(20), Y(3)); mc.curveTo(X(35), Y(3), X(35), Y(19)); mc.lineTo(X(35), Y(35)); mc.lineTo(X(5), Y(35));
			mc.lineTo(X(5), Y(19)); mc.curveTo(X(5), Y(3), X(20), Y(3));
			ellipsePath(mc, X(20), Y(15), 4 * s, 4 * s);
			mc.moveTo(X(13), Y(31)); mc.curveTo(X(13), Y(23), X(20), Y(23)); mc.curveTo(X(27), Y(23), X(27), Y(31));
		} else if (t == "DAMAGE") {
			poly(mc, [X(20), Y(3), X(23), Y(8), X(23), Y(26), X(17), Y(26), X(17), Y(8)], true);
			seg(mc, X(12), Y(26), X(28), Y(26)); seg(mc, X(20), Y(26), X(20), Y(33));
			ellipsePath(mc, X(20), Y(35.5), 1.5 * s, 1.5 * s);
		} else if (t == "HEALING") {
			ellipsePath(mc, X(20), Y(20), 15 * s, 15 * s);
			seg(mc, X(20), Y(11), X(20), Y(29)); seg(mc, X(11), Y(20), X(29), Y(20));
		} else if (t == "ARMOR") {
			mc.moveTo(X(20), Y(4)); mc.lineTo(X(33), Y(9)); mc.lineTo(X(33), Y(19)); mc.curveTo(X(33), Y(31), X(20), Y(36));
			mc.curveTo(X(7), Y(31), X(7), Y(19)); mc.lineTo(X(7), Y(9)); mc.lineTo(X(20), Y(4));
			seg(mc, X(20), Y(9), X(20), Y(31));
		} else if (t == "TURN") {
			mc.moveTo(X(20), Y(4)); mc.curveTo(X(14), Y(4), X(14), Y(10)); mc.curveTo(X(14), Y(15), X(20), Y(19));
			mc.curveTo(X(26), Y(15), X(26), Y(10)); mc.curveTo(X(26), Y(4), X(20), Y(4));
			seg(mc, X(10), Y(20), X(30), Y(20)); seg(mc, X(20), Y(19), X(20), Y(36));
		} else if (t == "LIGHT") {
			poly(mc, [X(20), Y(3), X(23), Y(17), X(37), Y(20), X(23), Y(23), X(20), Y(37), X(17), Y(23), X(3), Y(20), X(17), Y(17)], true);
		} else if (t == "STEALTH") {
			mc.moveTo(X(4), Y(17)); mc.curveTo(X(20), Y(33), X(36), Y(17));
			seg(mc, X(9), Y(23), X(6), Y(27)); seg(mc, X(16), Y(26), X(15), Y(31));
			seg(mc, X(24), Y(26), X(25), Y(31)); seg(mc, X(31), Y(23), X(34), Y(27));
		} else if (t == "PORTAL") {
			// portal oval (estilo town portal): fios de energia saem da borda e espiralam para dentro
			ellipsePath(mc, X(20), Y(20), 13 * s, 17 * s);
			for (i = 0; i < 5; i++) {
				var a0:Number = i * Math.PI * 2 / 5 - Math.PI / 2;
				var a1:Number = a0 + 1.1;
				var a2:Number = a0 + 2.0;
				mc.moveTo(X(20 + 13 * Math.cos(a0)), Y(20 + 17 * Math.sin(a0)));
				mc.curveTo(X(20 + 10 * Math.cos(a1)), Y(20 + 13 * Math.sin(a1)), X(20 + 2.5 * Math.cos(a2)), Y(20 + 3.5 * Math.sin(a2)));
			}
		} else if (t == "APOCALYPTIC") {
			poly(mc, [X(3), Y(36), X(14), Y(17), X(17), Y(19), X(23), Y(19), X(26), Y(17), X(37), Y(36)], true);
			// rachadura em degraus (curva de aquecimento da água): sobe, platô, sobe, platô, sobe
			poly(mc, [X(6), Y(36), X(9), Y(31), X(15), Y(31), X(19), Y(24), X(24), Y(24), X(26), Y(17)], false);
			// fagulhas: só esferas sobre a cratera
			dot(mc, X(16.5), Y(11), 2.1 * s, color); dot(mc, X(23.5), Y(14), 1.9 * s, color); dot(mc, X(20), Y(6), 1.4 * s, color);
		} else if (t == "MYSTIC") {
			// livro aberto visto de frente: capa grossa embaixo, maço de páginas; cristal flutuando acima
			// capa (faixa grossa)
			mc.moveTo(X(2), Y(29)); mc.curveTo(X(11), Y(27), X(20), Y(33)); mc.curveTo(X(29), Y(27), X(38), Y(29));
			mc.lineTo(X(38), Y(35)); mc.curveTo(X(29), Y(33), X(20), Y(38.5)); mc.curveTo(X(11), Y(33), X(2), Y(35)); mc.lineTo(X(2), Y(29));
			// páginas: topo arqueado + camadas
			mc.moveTo(X(5), Y(28)); mc.curveTo(X(12), Y(21), X(20), Y(31)); mc.curveTo(X(28), Y(21), X(35), Y(28));
			mc.moveTo(X(6), Y(28.2)); mc.curveTo(X(13), Y(24), X(19), Y(31.5));
			mc.moveTo(X(34), Y(28.2)); mc.curveTo(X(27), Y(24), X(21), Y(31.5));
			// cristal
			poly(mc, [X(20), Y(3), X(25), Y(11), X(20), Y(21), X(15), Y(11)], true);
			poly(mc, [X(15), Y(11), X(20), Y(13), X(25), Y(11)], false);
			seg(mc, X(20), Y(13), X(20), Y(21));
			// reflexo: traço roxo claro paralelo à aresta superior direita do cristal
			mc.lineStyle(Math.max(1, 1.6 * s), 0xE8DAFF, 100);
			seg(mc, X(19.9), Y(5.9), X(22.1), Y(9.5));
		} else if (t == "TAP") {
			poly(mc, [X(14), Y(6), X(26), Y(6), X(33), Y(15), X(20), Y(36), X(7), Y(15)], true);
			seg(mc, X(7), Y(15), X(33), Y(15)); poly(mc, [X(14), Y(6), X(20), Y(15), X(26), Y(6)], false);
			seg(mc, X(20), Y(15), X(20), Y(36));
		} else {
			poly(mc, [X(20), Y(6), X(34), Y(20), X(20), Y(34), X(6), Y(20)], true);
		}
		noLine(mc);
	}

	static function dot(mc:MovieClip, cx:Number, cy:Number, r:Number, color:Number):Void
	{
		noLine(mc);
		mc.beginFill(color, 100);
		ellipsePath(mc, cx, cy, r, r);
		mc.endFill();
	}

	static function seg(mc:MovieClip, x1:Number, y1:Number, x2:Number, y2:Number):Void
	{
		mc.moveTo(x1, y1);
		mc.lineTo(x2, y2);
	}

	static function poly(mc:MovieClip, pts:Array, closed:Boolean):Void
	{
		mc.moveTo(pts[0], pts[1]);
		for (var i:Number = 2; i < pts.length; i += 2) mc.lineTo(pts[i], pts[i + 1]);
		if (closed) mc.lineTo(pts[0], pts[1]);
	}
}
