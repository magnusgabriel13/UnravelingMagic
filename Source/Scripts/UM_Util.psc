Scriptname UM_Util Hidden
{Unraveling Magic - funções utilitárias genéricas (texto, números).}

bool Function IsSpace(string c) global
	return c == " " || c == "\t" || c == "\n"
EndFunction

; Remove espaços do início e do fim.
string Function Trim(string s) global
	int len = StringUtil.GetLength(s)
	int a = 0
	while a < len && IsSpace(StringUtil.GetNthChar(s, a))
		a += 1
	endwhile
	int b = len
	while b > a && IsSpace(StringUtil.GetNthChar(s, b - 1))
		b -= 1
	endwhile
	if b <= a
		return ""
	endif
	return StringUtil.Substring(s, a, b - a)
EndFunction

; "0x00106E1B", "106E1B" ou "0X106e1b" -> int
int Function HexToInt(string s) global
	s = Trim(s)
	int len = StringUtil.GetLength(s)
	int i = 0
	if len >= 2 && StringUtil.GetNthChar(s, 0) == "0" && StringUtil.GetNthChar(s, 1) == "x"
		i = 2
	endif
	int result = 0
	while i < len
		string c = StringUtil.GetNthChar(s, i)
		int d = StringUtil.Find("0123456789ABCDEF", c)
		if d < 0
			d = StringUtil.Find("0123456789abcdef", c)
		endif
		if d < 0
			return -1
		endif
		result = result * 16 + d
		i += 1
	endwhile
	return result
EndFunction

float Function ClampF(float v, float lo, float hi) global
	if v < lo
		return lo
	elseif v > hi
		return hi
	endif
	return v
EndFunction

; 12.345 -> "12.3"
string Function FormatF(float v) global
	bool neg = v < 0.0
	if neg
		v = -v
	endif
	int whole = v as int
	int dec = ((v - whole) * 10.0 + 0.5) as int
	if dec >= 10
		whole += 1
		dec = 0
	endif
	string s = whole + "." + dec
	if neg
		s = "-" + s
	endif
	return s
EndFunction

; Operações de bits só com aritmética: as funções Math do SKSE são chamadas ao jogo
; e ficam lentas com o menu aberto. Valem para máscaras positivas (até 2^30).
int Function CountBits(int mask) global
	int n = 0
	while mask > 0
		n += mask % 2
		mask = mask / 2
	endwhile
	return n
EndFunction

int Function Pow2(int e) global
	int r = 1
	while e > 0
		r *= 2
		e -= 1
	endwhile
	return r
EndFunction

bool Function HasBit(int mask, int bit) global
	if bit <= 0
		return false
	endif
	return (mask / bit) % 2 == 1
EndFunction
