#cs ----------------------------------------------------------------------------

 AutoIt Version: 3.3.14.5
 Author:         myName

 Script Function:
	Template AutoIt script.

#ce ----------------------------------------------------------------------------

#pragma compile(Console, false)

#RequireAdmin

#include <Misc.au3>
#include <Debug.au3>

#include "log.au3"
#include "envoi_mel.au3"

; Script Start - Add your code below here
;~ Const $parsivelExec = "C:\Program Files (x86)\OTT\ASDO\ASDO.exe"
Const $parsivelExec = @ScriptDir & "\ASDO.lnk"
Const $sNomFenetreParsivel="[TITLE:ASDO;CLASS:TASDOForm.UnicodeClass]"
Const $sAdressesMel="boitel@lmd.ipsl.fr"
Const $sBaseASDO = "0SIRTA_LPN"

;~ Attend au maximum $iTimeOut secondes, qu'un objet control passe dans l'etat $sEtat.
;~ Les etats possibles sont ceux de la fonction ControlCommand()
;~ $iTimeOut = 0 -> pas de timeout
Func ControlStateWait ($hWnd, $controlID, $sEtat, $iTimeout=0)
   $hTimer = TimerInit()
   while Not ControlCommand ($hWnd, "", $controlID, $sEtat, "")
	  If $iTimeout > 0 And TimerDiff($hTimer)/1000 > $iTimeout Then ; on se donne $iTimeout secondes pour lancer l'acquisition
		 Return False
	  EndIf
	  Sleep(250)
   WEnd
   Return True
EndFunc

;~ ################################################################################
;~ Debut du script
;~ ################################################################################

;~ Fichier de log cree uniquement si execution de la version compilee du script
If @Compiled Then
   $sDirLog = @ScriptDir & "\log\"
   If Not FileExists ($sDirLog) Then DirCreate ($sDirLog)
   $sFichLog = StringRegExpReplace (@ScriptName, "([^.]*).*", "\1.log", 1)
   RotationLog ($sDirLog, $sFichLog)
   $sFichLog = $sDirLog & $sFichLog
   _DebugSetup ("", False, 4, $sFichLog , True)
Else
   _DebugSetup ("", False, 2, "" , True)
EndIf

;~ Le Script est-il deja lance ? Si oui on sort
If _Singleton (@ScriptName, 1) = 0 Then
   _DebugOut ("Le script " & @ScriptName & " fonctionne deja.")
   EnvoyerUnMel ($sAdressesMel, "Le script " & @ScriptName & " fonctionne deja.")
   Exit (1)
EndIf

;~ Le programme est-il deja lance ?
$hWnd = WinGetHandle ($sNomFenetreParsivel)
If Not WinExists ($hWnd) Then
   $iPid = ShellExecute  ($parsivelExec)
   If $iPid = 0 Then
	  $sMsg = "Impossible de lancer le programme " & $parsivelExec
	  _DebugOut ($sMsg)
	  EnvoyerUnMel ($sAdressesMel, $sMsg, "Alerte parsivel")
	  Exit (1)
   EndIf
   $hWnd = WinWait ($sNomFenetreParsivel)
EndIf

;~ Active la sauvegarde dans la base de l'application ASDO
ControlCommand ($hWnd, "", "Store Data in Database", "Check", "")

_DebugOut ("Passage en mode offline")
;~ Passage en mode offline pour acceder aux bases ...
ControlCommand($hWnd, "", "[CLASS:TTntComboBox.UnicodeClass; INSTANCE:3]", "SelectString", "Offline")
If @error = 1 Then ; la CLASS change apres le premier basculement offline/Online et passe de 3 a 2 ????!
   ControlCommand($hWnd, "", "[CLASS:TTntComboBox.UnicodeClass; INSTANCE:2]", "SelectString", "Offline")
   Sleep (1000)
EndIf

_DebugOut ("Choix de la base " & $sBaseASDO)
;~ ... selection de la base SIRTA (identifiant de la station indique dans la configuration de l'instrument et ...
ControlCommand($hWnd, "", "[CLASS:TTntComboBox.UnicodeClass; INSTANCE:1]", "SelectString", $sBaseASDO)
;~ ... choix d'une periode de donnees avec dates de debut et de fin
ControlCommand($hWnd, "", "[CLASS:TTntComboBox.UnicodeClass; INSTANCE:5]", "SelectString", "Arbitrary")

ControlCommand($hWnd, "", "[CLASS:TTntComboBox.UnicodeClass; INSTANCE:2]", "SelectString", "Online")

;~ Relance de l'acquisition
ControlClick ($hWnd, "", "Start")
If Not ControlStateWait ($hWnd, "Stop", "IsEnabled", 5) Then
   $sMsg = "Impossible de lancer l'acquisition"
   _DebugOut ($sMsg)
   EnvoyerUnMel ($sAdressesMel, $sMsg, "Alerte parsivel")
   Exit (1)
EndIf

