Scriptname UM_Native Hidden
{Funcoes nativas do UnravelingMagic.dll (SKSE/Plugins). Sem a DLL, GetVersion() falha e devolve 0.}

int Function GetVersion() global native

; "FORMID|capacidade|alma|black|quantidade|nome" - uma linha por (gem, alma). Inclui gems cheias por Soul Trap.
; capacidade/alma: 0 nenhuma, 1 petty, 2 lesser, 3 common, 4 greater, 5 grand. Azura's Star e Black Star ficam de fora.
string[] Function GetSoulGems(Actor akActor) global native

; Remove gems com exatamente essa alma. Retorna quantas serao removidas (no proximo frame).
int Function RemoveSoulGems(Actor akActor, Form akGem, int aiSoul, int aiCount) global native

; "ITEM|ENCH|BASEENCH|conhecido|feitoPeloJogador|quantidade|nomeItem|nomeEncantamento"
string[] Function GetEnchantedItems(Actor akActor, bool abIncludeWorn = false) global native

int Function RemoveEnchantedItem(Actor akActor, Form akItem, Form akEnchantment, int aiCount) global native

; "ENCH|conhecido|nome|tipo" (tipo 0 arma, 1 armadura) - encantamentos-base desencantaveis.
string[] Function GetLearnableEnchantments(bool abUnknownOnly) global native

bool Function IsEnchantmentKnown(Form akEnchantment) global native

; Ensina o encantamento (como se tivesse desencantado um item com ele).
bool Function TeachEnchantment(Form akEnchantment) global native

; Perks de knowledge (passivos): o nível de cada tag fica na DLL, que aplica os efeitos em combate.
Function SetKnowledge(string asTag, int aiLevel) global native
int Function GetKnowledge(string asTag) global native

