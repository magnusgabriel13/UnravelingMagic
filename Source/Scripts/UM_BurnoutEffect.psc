Scriptname UM_BurnoutEffect extends ActiveMagicEffect
{Unraveling Magic - efeito da doença "Arcane Burnout" (UM_BurnoutDisease).

Quando a doença sai (Cure Disease, poção, altar), o burnout acumulado volta a 0.
Enquanto está ativa, confere de tempos em tempos se o jogador subiu de nível:
subir de nível também zera o burnout e tira a doença.}

Actor _target

Event OnEffectStart(Actor akTarget, Actor akCaster)
	_target = akTarget
	RegisterForSingleUpdate(20.0)
EndEvent

Event OnUpdate()
	if !_target
		return
	endif
	int stored = StorageUtil.GetIntValue(None, "UM.BurnLevel", 0)
	int lvl = _target.GetLevel()
	if stored > 0 && lvl > stored
		StorageUtil.SetIntValue(None, "UM.BurnLevel", lvl)
		StorageUtil.SetFloatValue(None, "UM.Burnout", 0.0)
		Debug.Notification("You reached a new level. Your burnout fades.")
		Spell dis = Game.GetFormFromFile(0xE51, "UnravelingMagic.esp") as Spell
		if dis
			_target.RemoveSpell(dis)
		else
			Dispel()
		endif
		return
	endif
	RegisterForSingleUpdate(20.0)
EndEvent

; Cure Disease tira o efeito, mas a doença pode continuar na lista de feitiços do jogador
; e o efeito voltaria em seguida (o burnout parecia não sair). Por isso a doença sai junto.
Event OnEffectFinish(Actor akTarget, Actor akCaster)
	StorageUtil.SetFloatValue(None, "UM.Burnout", 0.0)
	Spell dis = Game.GetFormFromFile(0xE51, "UnravelingMagic.esp") as Spell
	if dis && akTarget && akTarget.HasSpell(dis)
		akTarget.RemoveSpell(dis)
	endif
EndEvent
