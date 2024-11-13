#cs ----------------------------------------------------------------------------

 AutoIt Version: 3.3.14.5
 Author:         C. Boitel

 Script Function:
	Template AutoIt script.


Derniere modification : 23/02/2024

#ce ----------------------------------------------------------------------------

#pragma compile(Console, false)

; Script Start - Add your code below here
#include <Misc.au3>
#include <Date.au3>
#include <GuiTab.au3>
#include <WinAPISysWin.au3>
#include <WinAPIGdi.au3>
#include <File.au3>
#include <String.au3>
#include <WinAPIShPath.au3>

#include "log.au3"
#include "envoi_mel.au3"

Const $sASDOExec = "ASDO.exe"
Const $sASDOPath = "D:\ASDO\" & $sASDOExec
Const $sASDOversion = "1.15.0.0"
Const $sNomFenetreParsivel = "[TITLE:ASDO;CLASS:TASDOForm.UnicodeClass]"
Const $sAdressesMel = "boitel@lmd.ipsl.fr;lapouge@lmd.ipsl.fr;osane@ipsl.fr"
;~ Const $sAdressesMel = "boitel@lmd.ipsl.fr"
;~ Const $sPrefixeFichier = "parsivel_Lpn"
Const $sPathFichier = "D:\data\parsivel"
Const $sPathFichierTR = $sPathFichier&"\tr"
Const $sLastDateFile = @ScriptDir & "\last_date.txt"

$sBaseASDO = "0SIRTA_LPN"
;~ $sBaseASDO = "00000SIRTA"

Global $hCtrlDateDebut, $TDateTimePicker, $hCtrlDateFin, $hCtrlHeureDebut, $TDateTimePicker, $hCtrlHeureFin, _
   $hCtrlModeLine, $hCtrlBase, $hCtrlTimeRange

Opt("MouseCoordMode", 2)

;~ commenter la declaration ci-dessous pour activer l'envoi des mels d'alerte
;~ Const $DESACTIVE_MEL=""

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

Func SetDate (Const $hWnd, Const $sCtrlId, Const $sDate)
   ControlFocus ($hWnd, "", $sCtrlId)
   ControlClick ($hWnd, "", $sCtrlId, "left", 1, 10, 10)
   ControlSend ($hWnd, "", $sCtrlId, $sDate)
EndFunc

Func SetTime (Const $hWnd, Const $sCtrlId, Const $sDate)
   ControlFocus ($hWnd, "", $sCtrlId)
   ControlClick ($hWnd, "", $sCtrlId, "left", 1, 10, 10)
   ControlSend ($hWnd, "", $sCtrlId, $sDate)
EndFunc

;~ La fenetre principale de l'application ne repond plus quand l'application charge des
;~ donnees dans l'interface ou fait une sauvegarde dans un fichier. Cette fonction
;~ attend qu'un contrôle de l'interface de l'application soir à nouveau accessible.
;~ Faux est retourne si la fenetre n'a pas repondu au dela de $iTimeout secondes sinon vrai
Func ControlWaitEnable (Const $hWnd, Const $sText, Const $idControl, $iTimeout=0)
   $iSommeSleep = 0
   Const $iDelai = 250 ; millisecondes
   $iTimeout = 1000*$iTimeout ; transformation des secondes en millisecondes
   Do
	  Sleep ($iDelai)
	  $iSommeSleep = $iSommeSleep + $iDelai
	  If $iSommeSleep > $iTimeout Then
		 Return False
	  EndIf
	; choix arbitraire du controle de la fenêtre $hWnd à interroger
   Until ControlGetText ($hWnd, $sText, $idControl)
   Return True
EndFunc

;~ Func InitASDO (Const $hWnd, Const $sBaseASDO)
Func InitASDO (Const $hWnd)
   ;~ Active la sauvegarde dans la base de l'application ASDO
   ControlCommand ($hWnd, "", "Store Data in Database", "Check", "")

   IdentifierControles ($hWnd)
   ;~ ... choix d'une periode de donnees avec dates de debut et de fin
   ControlCommand($hWnd, "", $hCtrlTimeRange, "SelectString", "Arbitrary")
   _DebugOut ("Passage en mode online")
   ControlCommand($hWnd, "", $hCtrlModeLine, "SelectString", "Online")
   _DebugOut ("Lancement des acqusitions")
   ;~ Relance de l'acquisition
   ControlClick ($hWnd, "", "Start")
   If Not ControlStateWait ($hWnd, "Stop", "IsEnabled", 5) Then
	  $sMsg = "Impossible de lancer l'acquisition"
	  _DebugOut ($sMsg)
	  EnvoyerUnMel ($sAdressesMel, $sMsg, "Alerte parsivel")
	  Exit (1)
   EndIf
EndFunc

;~ Les numeros d'instance releves avec 'Autoit Window Info' qui permettent d'identifier les controles de l'onglet 'Data',
;~ changent apres que le ControlEnable de bascule de off vers online a ete modifie
;~ Pour identifier de maniere certaine les controles on recherche les handle qui eux ne changent pas tant que le programme
;~ n'est pas arrete. Le recherche et l'identification d'un controle se fait par les coordonnees du point ~central
;~ du controle dans la fenetre et sa classe.
Func IdentifierControles (Const $hWnd)
;~  pour chaque controle : posX (~centre), posY (~centre), classe, nom de la variable globale qui va recevoir le handle
   local $aCtrls[][] = [[40, 40, "TTntComboBox.UnicodeClass", "hCtrlModeLine"], _
   [120, 640, "TDateTimePicker", "hCtrlDateDebut"],[120, 665, "TDateTimePicker", "hCtrlDateFin"], _
   [200, 640, "TDateTimePicker", "hCtrlHeureDebut"], [200, 665, "TDateTimePicker", "hCtrlHeureFin"], _
   [200, 50, "TTntComboBox.UnicodeClass", "hCtrlBase"], [200, 620, "TTntComboBox.UnicodeClass", "hCtrlTimeRange"]]
   local $iNbCtrlTrouves = 0
   local $bOffLine = False

;~ La position des controles depend de la taille de la fenetre. On doit donc fixer la taille de la fenetre
;~ a celle qui a ete choisie au moment ou ont ete releve les positions des controles
   WinMove ($hWnd, "", Default, Default, 823, 764)
   ;~ Pour etre certain d'etre dans l'onglet 'Data'
   $hCtrlTab = ControlGetHandle ($hWnd, "", "[CLASS:TTntPageControl.UnicodeClass; INSTANCE:1]")
   $iIndex = _GUICtrlTab_FindTab ($hCtrlTab, "Data")
   ;~ si l'onglet selectionne est deja 'Data' on ne le reselectionne pas par un clic car cela
   ;~ empeche la suite du code de fonctionner correctement (selection des dates) ?!
   If _GUICtrlTab_GetCurSel ($hCtrlTab) <> $iIndex Then
	  _GUICtrlTab_ClickTab ($hCtrlTab, $iIndex)
   EndIf

   $iCtrlNb = UBound ($aCtrls) ; nombre de controle a identifier
   Local $aWins = _WinAPI_EnumChildWindows ($hWnd)
   $iWinNb = $aWins[0][0] ; nombre de fentres enfants (controles) trouvees dans l'application
   For $j=0 To $iCtrlNb-1
	  For $i=1 To $iWinNb
;~ 		 la classe du controle teste est-il de la meme qu'un de ceux repertories dans le tableau $aCtrls[] et si oui
;~ 		 inclut-il dans sa surface le point central releve. Si ces deux criteres sont verifies c'est suffisant
;~ 		 pour identifier un controle
		 $aPos = ControlGetPos ($hWnd, "", $aWins[$i][0])
		 If $aCtrls[$j][2] == $aWins[$i][1] And _WinAPI_PtInRectEx ($aCtrls[$j][0], $aCtrls[$j][1], $aPos[0], $aPos[1], $aPos[0]+$aPos[2], $aPos[1]+$aPos[3]) Then
			$iNbCtrlTrouves += 1
			Assign  ($aCtrls[$j][3], $aWins[$i][0], $ASSIGN_FORCEGLOBAL)
			If Not $bOffLine And $hCtrlModeLine And $hCtrlModeLine = $aWins[$i][0] Then
;~ 			Une fois que le controle de selection de mode est trouve on bascule en mode offline pour pouvoir avoir acces
;~ 			au controle de selection de la base. Note : le controle de selection de la base doit absolument se trouver apres
;~ 			le controle de mode dans le tableau $aCtrls[]
			   _DebugOut ("Passage en mode offline")
			   ControlCommand($hWnd, "", $hCtrlModeLine, "SelectString", "Offline")
			   $bOffLine = True
			   $aWins = _WinAPI_EnumChildWindows ($hWnd)
			   $iWinNb = $aWins[0][0]
			EndIf
			ExitLoop
		 EndIf
	  Next
   Next
   If $iNbCtrlTrouves <> $iCtrlNb Then
	  $sMsg = $iNbCtrlTrouves & " trouves sur " & $iCtrlNb
	  _DebugOut ($sMsg)
	  EnvoyerUnMel ($sAdressesMel, $sMsg, "Alerte parsivel")
	  Return False
   EndIf
   Return True
EndFunc

Func FinDuScript ($hWnd)
   _DebugOut ("Passage en mode online")
   ControlCommand($hWnd, "", $hCtrlModeLine, "SelectString", "Online")
   _DebugOut ("Fin du script")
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

_DebugOut ("Lancement du script " & @ScriptName)

If _Singleton (@ScriptName, 1) = 0 Then
   _DebugOut ("Le script " & @ScriptName & " fonctionne deja.")
   EnvoyerUnMel ($sAdressesMel, "Le script " & @ScriptName & " fonctionne deja.")
   Exit (1)
EndIf

;-------------------------------------------------------------------------------
;~ Lecture des arguments optionnels de la ligne de commande (1 : date a recuperer, 2 : base a interroger)
;~ on e récupère jamais plus d'une journée à la fois. La date de fin est toujours minuit après la date de début
;~ Fixe les dates de debut et de fin
Local $sDateDebut
Local $sDateFin
Local $sAujourdhui = _NowCalcDate()
If $CmdLine[0] > 0 Then
   If $CmdLine[0] >= 2 Then
	  $sBaseASDO = $CmdLine[2]
   EndIf
   If $CmdLine[0] >= 1 Then
	  $sDateDebut = _DateAdd('D', 0, $CmdLine[1])
	  If @error Then
		 _DebugOut ("La date " & $CmdLine[1] & " a un format incorrect")
		 Exit (1)
	  EndIf
   EndIf
ElseIf FileExists($sLastDateFile) Then
	$sDateDebut = FileReadLine($sLastDateFile)
	If Not _DateIsValid($sDateDebut) Or _DateDiff('D', $sDateDebut, $sAujourdhui) < 0 Then
		_DebugOut("La date mémorisée est erronée ("&$sDateDebut&"). Date ramenée à la date d'aujourd'hui")
		$sDateDebut = $sAujourdhui
	EndIf
EndIf

If Not $sDateDebut Then $sDateDebut = $sAujourdhui
$sDateFin = _DateAdd('D', 1, $sDateDebut)

If Not FileExists ($sASDOPath) Then
   _DebugOut ("L'executable '" & $sASDOPath & "' n'existe pas")
   Exit (1)
EndIf
$sVersion = FileGetVersion ($sASDOPath)
If $sVersion <> $sASDOversion Then
   _DebugOut ("Ce script est prevu pour la version d'ASDO " & $sASDOversion)
   Exit (1)
EndIf

;~ Le programme est-il deja lance ?
$hWnd = WinGetHandle ($sNomFenetreParsivel)
If Not WinExists ($hWnd) Then
	_DebugOut ("Lancement du programme d'acquisition " & $sASDOExec)
	$iPid = Run ($sASDOPath)
	If $iPid = 0 Then
		$sMsg = "Impossible de lancer " & $sASDOPath
		_DebugOut ($sMsg)
		EnvoyerUnMel ($sAdressesMel, $sMsg, "Alerte parsivel")
		Exit (1)
	EndIf
	$hWnd = WinWait ($sNomFenetreParsivel)
	InitASDO ($hWnd)
EndIf

$hWnd = WinGetHandle ($sNomFenetreParsivel)
If ControlCommand ($hWnd, "", "Start", "IsEnabled", "") Then
	$sMsg = "L'application ASDO est lancee mais pas l'acquisition."
	_DebugOut ($sMsg)
	EnvoyerUnMel ($sAdressesMel, $sMsg, "Alerte parsivel")
	Exit (1)
EndIf

; la fenêtre du programme doit être visible pour que tout fonctionne correctement
; L'application peut ne plus être rendu visible par autoit,
; dans ce cas la redémarrer
WinSetState($hWnd, "", @SW_MINIMIZE)
WinSetState($hWnd, "", @SW_RESTORE)
If Not BitAND(WinGetState($hWnd), $WIN_STATE_VISIBLE ) Then
	_DebugOut ("Echec de l'activation de la fenêtre ASDO. Arret du programme ASDO et relance du script " & @ScriptFullPath)
	ProcessClose ($sASDOExec)
	If Not ProcessWaitClose ($sASDOExec, 5) Then
		_DebugOut ("Impossible d'arrêter le processus " & $sASDOExec)
		Exit(1)
	EndIf
	If _WinAPI_PathIsExe (@ScriptFullPath) Then
		Run(@ScriptFullPath)
	Else ; pour debogage
		Run(@AutoItExe & " /AutoIt3ExecuteScript " & @ScriptFullPath)
	EndIf
	Exit(0)
EndIf

If Not FileExists ($sPathFichier) Then
   $sMsg = "Impossible de trouver le dossier de sauvegarde : " & $sPathFichier
   _DebugOut ($sMsg)
   If Not DirCreate ($sPathFichier) Then
	  $sMsg = "Impossible de creer le dossier : " & $sPathFichier
	  _DebugOut ($sMsg)
	  EnvoyerUnMel ($sAdressesMel, $sMsg, "Alerte parsivel")
	  Exit (1)
   EndIf
EndIf
If Not FileExists ($sPathFichierTR) Then
   $sMsg = "Impossible de trouver le dossier de sauvegarde : " & $sPathFichierTR
   _DebugOut ($sMsg)
   If Not DirCreate ($sPathFichierTR) Then
	  $sMsg = "Impossible de creer le dossier : " & $sPathFichierTR
	  _DebugOut ($sMsg)
	  EnvoyerUnMel ($sAdressesMel, $sMsg, "Alerte parsivel")
	  Exit (1)
   EndIf
EndIf

_DebugOut ("Lancement de la recuperation des donnees")

If Not IdentifierControles ($hWnd) Then
   Exit (1)
EndIf

_DebugOut ("Choix de la base " & $sBaseASDO)
;~ ... selection de la base SIRTA (identifiant de la station indique dans la configuration de l'instrument et ...
ControlCommand($hWnd, "", $hCtrlBase, "SelectString", $sBaseASDO)
$sBaseSelec = ControlCommand($hWnd, "", $hCtrlBase, "GetCurrentSelection", $sBaseASDO)

If $sBaseSelec <> $sBaseASDO Then
   _DebugOut ("La base " & $sBaseASDO & " n'a pas pu etre selectionnee")
   FinDuScript ($hWnd)
   Exit (1)
EndIf

;~ ... choix d'une periode de donnees avec dates de debut et de fin
ControlCommand($hWnd, "", $hCtrlTimeRange, "SelectString", "Arbitrary")

;~ Date et heure de debut et de fin
;~ ATTENTION : l'horodatage semble etre en fin de mesure c'est pourquoi l'heure de la premiere mesure recuperee
;~ est a 00:01 et pas 00:00. Ne pas modifier le code pour compenser et avoir la mesure horodatee 00:00 mais
;~ laisser les heures de recuperation a 00:00
;~ Le programme est cense etre lance a minuit

$aSplitDate = StringSplit ($sDateDebut, "/", $STR_NOCOUNT)
$sDateStart = $aSplitDate[2] & "/" & $aSplitDate[1] & "/" & $aSplitDate[0]
$sTimeStart = "00:00:00"

$aSplitDate = StringSplit ($sDateFin, "/", $STR_NOCOUNT)
$sDateEnd = $aSplitDate[2] & "/" & $aSplitDate[1] & "/" & $aSplitDate[0]
$sTimeEnd = "00:00:00"

_DebugOut ("Debut " & $sDateStart & " " & $sTimeStart)
_DebugOut ("Fin " & $sDateEnd & " " & $sTimeEnd)

;~ Il y deux manieres de saisir la date dans l'interface.
;~ 1 - a l'aide du control calendrier
;~ 2 - par une saisie au clavier des valeurs de la date dans les 3 champs du control
;~ ControlSetText () ne fonctionne pas
;~
;~ methode 1 : echec de la simulation meme avec la fonction _GUICtrlDTP_SetSystemTime().
;~ La date apparait bien correctement mais n'est pas prise en compte
;~ methode 2 : semble fonctioner, en envoyant la sequence de caracteres correspondant a la date apres
;~ avoir pris la precaution d'attribuer le focus au control et avoir clique dedans pour
;~ selectionner le premier champs (celui du jour)

;~ Il semble qu'il y ait un bug dans le controle calendrier de l'interface Parsivel pour
;~ le passage du 30 au 31 des mois ayant 31 jours. Quand on fixe la date au 31/m/2019
;~ que ce soit pour la date de debut ou la date de fin, il inscrit la date du debut du mois
;~ a la place c.a.d le 01/m/2019. Ce bug est apparu en 2019 !
;~ La solution trouvee est d'envoyer deux fois la date

SetDate ($hWnd, $hCtrlDateDebut, $sDateStart)
SetDate ($hWnd, $hCtrlDateDebut, $sDateStart)
;~ SetDate ($hWnd, "", "[CLASS:TDateTimePicker; INSTANCE:9]", $sDateStart)
SetTime ($hWnd, $hCtrlHeureDebut, $sTimeStart)

SetDate ($hWnd, $hCtrlDateFin, $sDateEnd)
SetDate ($hWnd, $hCtrlDateFin, $sDateEnd)
;~ SetDate ($hWnd, "", "[CLASS:TDateTimePicker; INSTANCE:7]", $sDateEnd)
SetTime ($hWnd, $hCtrlHeureFin, $sTimeEnd)

ControlClick ($hWnd, "", "OK")
;~ If Not WinWaitEnable ($hWnd, 10) Then
If Not ControlWaitEnable ($hWnd, "", "[CLASS:TTntComboBox.UnicodeClass; INSTANCE:3]", 10) Then
   $sMsg = "L'acces à la base du logiciel ASDO ne semble pas pouvoir se faire normalement"
   _DebugOut ($sMsg)
   EnvoyerUnMel ($sAdressesMel, $sMsg, "Alerte parsivel")
   Exit(1)
EndIf
$hWndError = WinWait ("[TITLE:Error;CLASS:TTntMessageForm.UnicodeClass]", "", 2)
If $hWndError And BitAND(WinGetState ($hWndError), $WIN_STATE_VISIBLE) Then
   ControlClick ($hWndError, "", "OK")
   WinWaitClose ($hWndError)
   $sDateStart = ControlGetText($hWnd, "", $hCtrlDateDebut)
   $sTimeStart = ControlGetText($hWnd, "", $hCtrlHeureDebut)
   $sDateEnd = ControlGetText($hWnd, "", $hCtrlDateFin)
   $sTimeEnd = ControlGetText($hWnd, "", $hCtrlHeureFin)
   $sMsg = "Les dates de debut (" & $sDateStart & " " & $sTimeStart & ") et de fin (" & $sDateEnd & " " & $sTimeEnd & ") ne semblent pas correctes"
   _DebugOut ($sMsg)
   EnvoyerUnMel ($sAdressesMel, $sMsg, "Alerte parsivel")
   Exit(1)
EndIf

;~ menu Database/Export Visible Range
ControlSend ($hWnd, "", "", "!dx")
$hSaveWin = WinWait ("Enregistrer sous", "", 10)
if Not $hSaveWin Then
	_DebugOut("La fenêtre d'enregistrement n'est pas apparue")
	FinDuScript ($hWnd)
	Exit(1)
EndIf

;~ $sFichierParsivel = $sPathFichier & "\" & $sPrefixeFichier & "_" & StringRegExpReplace ($sDateFin & "_000000", "/", "") & ".txt"
If $sBaseASDO = "0SIRTA_LPN" Then
   $sPrefixeFichier = "parsivel_Lpn"
EndIf
If $sBaseASDO = "00000SIRTA" Then
   $sPrefixeFichier = "parsivel"
EndIf

;~ Sauvegarde des donnees
If $sDateDebut = $sAujourdhui Then
	_DebugOut("Temps réel")
	Local $sChemin=$sPathFichierTR
Else
	_DebugOut("Fichier journalier")
	Local $sChemin=$sPathFichier
EndIf
$sFichierParsivel = $sChemin & "\" & $sPrefixeFichier & "_" & StringRegExpReplace (StringReplace  ($sDateDebut, "/", "") & "_000000", "/", "") & ".txt"
If FileExists($sFichierParsivel) Then FileDelete($sFichierParsivel)
_DebugOut ("Enregistrement des donnees dans le fichier " & $sFichierParsivel)

If Not ControlSetText($hSaveWin, "", "[CLASS:Edit; INSTANCE:1]", $sFichierParsivel) Then
   _DebugOut ("Le champ de saisie du nom de fichier n'a pas ete trouve")
   FinDuScript ($hWnd)
   Exit(0)
EndIf
Local $sChemin = ControlGetText($hSaveWin, "", "[CLASS:Edit; INSTANCE:1]")
If Not ($sChemin == $sFichierParsivel) Then
	_DebugOut("Le chemin de sauvegarde '" & $sChemin & "' n'est pas valide")
	WinClose ($hSaveWin)
Else
	_DebugOut("Chemin de sauvegarde : " & $sChemin)
	ControlClick ($hSaveWin, "", "&Enregistrer")
	; attente de la fin de l'enregistrement
;~ 	If Not WinWaitEnable ($hWnd, 3) Then
	If Not ControlWaitEnable ($hWnd, "", "[CLASS:TTntComboBox.UnicodeClass; INSTANCE:3]", 3) Then
		_DebugOut("Echec de l'enregistrement")
		WinClose ($hSaveWin)
	EndIf
EndIf

WinWaitClose ($hSaveWin)

_DebugOut ("Fin de l'enregistrement")

; précaution
Sleep (1000) ; attendre que le fichier soit completement enregistre avant de compter ses lignes
If _FileCountLines ($sFichierParsivel) = 3 Then
	$aLigne2 = _StringExplode(FileReadLine ($sFichierParsivel, 2), ";")
	If $aLigne2[0] <> $sDateDebut Then
		_DebugOut ("La base '" & $sBaseASDO & "' ne contient pas de donnees pour la date demandee")
		FileDelete ($sFichierParsivel)
	EndIf
EndIf

;~ Si le script est appelé avec un argument (date), cela signifie une récupération manuelle, ponctuelle.
;~ On ne met pas à jour le fichier $sLastDateFile
If $CmdLine[0] = 0 Then
	; la date de debut est antérieure à aujourd'hui. On avance d'un jour
	If _DateDiff ('D', $sDateDebut, $sAujourdhui) > 0 Then
		$sDateDebut = _DateAdd('D', 1, $sDateDebut)
	EndIf
	_DebugOut("Mémorisation de la prochaine date à lire : " & $sDateDebut)
	If FileExists($sLastDateFile) Then FileDelete($sLastDateFile)
	FileWriteLine($sLastDateFile, $sDateDebut)
EndIf

FinDuScript ($hWnd)
Exit (0)
