#cs ----------------------------------------------------------------------------

 AutoIt Version: 3.3.14.5
 Author:         myName

 Script Function:
	Template AutoIt script.

Derniere modification : 25/11/2022

#ce ----------------------------------------------------------------------------

; Script Start -

;~ Allows the compiled executable to execute non compiled scripts
#pragma compile(AutoItExecuteAllowed, True)

#include <WinAPIShPath.au3>
#include <Date.au3>


Const $sParsivelScript = @ScriptDir & "\parsivel.exe"

$sDATE_DEBUT = "2024/02/21"
$sDATE_FIN = "2024/02/21"
;~ Const $sBASE = "00000SIRTA"
Const $sBASE = "0SIRTA_LPN"

If Not FileExists ($sParsivelScript) Then
   ConsoleWrite ("Le script '" & $sParsivelScript & "' n'existe pas" & @CRLF)
   Exit(1)
EndIf

$sDate = _DateAdd ("D", 0, $sDATE_DEBUT)
If @error Or $sDate <> $sDATE_DEBUT Then
   ConsoleWrite ("La date '" & $sDATE_DEBUT & "' a un mauvais format ou n'est pas valide" & @CRLF)
   Exit (1)
EndIf
$sDate = _DateAdd ("D", 0, $sDATE_FIN)
If @error Or $sDate <> $sDATE_FIN Then
   ConsoleWrite ("La date '" & $sDATE_FIN & "' a un mauvais format ou n'est pas valide" & @CRLF)
   Exit (1)
EndIf

If $sDATE_DEBUT > $sDATE_FIN Then
   Local $sDateAux = $sDATE_DEBUT
   $sDATE_DEBUT = $sDATE_FIN
   $sDATE_FIN = $sDateAux
EndIf

$sDate = $sDATE_DEBUT
While $sDate <= $sDATE_FIN
   ConsoleWrite ("Recuperation des donnees du " & $sDate & @CRLF)
   If _WinAPI_PathIsExe ($sParsivelScript) Then
	  RunWait($sParsivelScript & " " & $sDate & " " & $sBASE)
   Else
;~ 	  pour debogage
	  RunWait(@AutoItExe & " /AutoIt3ExecuteScript " & $sParsivelScript & " " & $sDate & " " & $sBASE)
   EndIf
   $sDate = _DateAdd ("D", 1, $sDate)
   Sleep(500)
WEnd