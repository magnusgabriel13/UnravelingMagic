Scriptname UM_OpenMenuEffect extends ActiveMagicEffect
{Unraveling Magic - efeito da lesser power "Unravel Magic": abre o menu principal.}

Quest Property UM_MainQuest Auto

Event OnEffectStart(Actor akTarget, Actor akCaster)
	UM_Main m = UM_MainQuest as UM_Main
	if m
		m.RequestOpen()
	endif
EndEvent
