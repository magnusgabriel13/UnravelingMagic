Scriptname UM_MCMBridge Hidden
{Ponte para o UM_MCM. Só este script cita o tipo UM_MCM: sem a SkyUI o UM_MCM não carrega, e a falha
fica presa aqui (a chamada volta sem fazer nada) em vez de quebrar quem chamou.}

Function GameLoaded(Quest q) Global
	UM_MCM mcm = q as UM_MCM
	if mcm
		mcm.OnGameReload()
	endif
EndFunction
