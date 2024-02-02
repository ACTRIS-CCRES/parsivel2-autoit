#cs ----------------------------------------------------------------------------

 AutoIt Version: 3.3.10.2
 Author:         Christophe Boitel
 Date:           22/04/2016
 Code version:   2.0

 Script Function:
	Gérer la rotation de fichiers de log selon deux critères possibles et un
	nombre de fichiers de log max (profondeur). Les deux critères sont soit
	une durée de couverture en jour de chaque fichier log, soit la taille des
	fichiers de log en octets. Si la durée de couverture ou la taille maximale
	sont dépassées, la rotation des fichiers de log s'effectue. Lors d'une
	rotation les numéros des fichiers de log insérés avant l'extension, sont
	incrémentés de 1. Les fichiers de log ayant un numéro dépassant la profondeur
	de l'historique sont effacés et un fichier de log vierge non numéroté est
	créé.
#ce ----------------------------------------------------------------------------

#include-once

#pragma compile(Console, true)

#include <Debug.au3>
#include <File.au3>
#include <Date.au3>


Enum $eDuree, $eTaille

If @ScriptName = "log.au3" Or @ScriptName = "log.exe" Then ; en mode autonome (test)
   main_log ()
   Exit (0)
EndIf

Func main_log ()
   Local $sFichLog, $sDirLog = "log"
;~    _DebugSetup ("", False, 2, "", True)
   If Not InitLog ($sFichLog, $sDirLog) Then
	  If @error = 1 Then _DebugOut ("Session de log deja en place")
   EndIf
   _DebugOut ("Message d'erreur")
;~    CreationLog ($sDirLog) ; pour test
   RotationLog ($sFichLog, $sDirLog, 2, 50, $eTaille)
EndFunc

;~ #############################################################################
;~ Met en place une session de log soit vers
;~ * la console si le script n'est pas compile
;~ * un fichier de log si le script est compile
;~ Le nom du fichier de log et le repertoire ou il doit se trouver sont passes
;~ en argument. Le nom du fichier de log par defaut est le nom du script avec
;~ l'extension .log. Le repertoire par defaut est celui du script.
;~ Si une session de log est deja en place, aucune nouvelle session n'est
;~ ouverte
;~ Valeur retournee
;~ 	  False : echec, la variable @error est renseignee
;~ 	  True : succes
;~ @error
;~ 	  1 : Session deja ouverte
;~ 	  2 : impossible de creer le dossier de sortie
Func InitLog (ByRef $sFichLog, ByRef $sDirLog)
   Local $sFich, $sDir
   ;~ Fichier de log cree uniquement si execution de la version compilee du script
   If @Compiled Then
	  $sDir = $sDirLog
	  $sFich = $sFichLog
	  If Not $sDir Then
		 $sDir = @ScriptDir
	  EndIf
	  $sDir = _PathFull ($sDir, @ScriptDir)
	  If Not $sFich Then
		 $sFich = StringRegExpReplace (@ScriptName, "([^.]*).*", "\1.log", 1)
	  EndIf
	  _DebugSetup ("", False, 4, $sDir & "\" & $sFich , True)
   Else
	  _DebugSetup ("", False, 2, "" , True)
   EndIf
   If @error = 1 Then ; Session deja ouverte ? Si oui on sort
	  Return SetError (1, 0, False)
   EndIf
   If Not FileExists ($sDirLog) Then
	  If Not DirCreate ($sDirLog) Then
		 Return SetError (2, 0, False)
	  EndIf
   EndIf
   $sDirLog = $sDir
   $sFichLog = $sFich
   Return True
EndFunc

Func FermeSessionLog ()
   ; Un peu risque car __Debug_ReportClose() est reservee a un usage interne au module Debug.au3.
   ; Je n'ai pas trouve d'autre solution pour fermer une session de log en cours de script
   __Debug_ReportClose()
EndFunc

;~ #############################################################################
;~ Rotation des fichiers de log situes dans le dossier $sDossierLog et dont les
;~ noms correspondent au modele $sNomFichLog. Les criteres de rotation sont
;~ definis par les constantes $ePeriode et $eTaille pour une rotation basee
;~ respectivement sur une periode de couverture et une taille max. des fichiers.
;~ Parametres entree
;~ 	  $sDossierLog : dossier ou sont enregistres les fichiers de log
;~ 	  $sNomFichLog : nom de fichier log modele (non numerote)
;~ 	  $iHistorique : profondeur de l'historique (nombre de fichiers de log
;~ 			conserves)
;~ 	  $iValMax : duree de couverture (en jour) ou taille max. (en octet) d'un
;~ 			fichier de log. Depend de la valeur du mode.
;~ 	  $eMode : mode de rotation (voir les constantes du enum)
;~ Valeur retournee
;~ 	  False : echec, la variable @error est renseignee
;~ 	  True : succes
;~ @error
;~ 	  1 : le dossier d'enregistrement des log n'existe pas
;~ 	  2 : valeur negative ou superieure a 99 de l'historique
;~ 	  3 : valeur negative du critere de rotation (nombre de jours ou nombre d'octets)
Func RotationLog (Const $sNomFichLog = "log.log", $sDossierLog = ".", Const $iHistorique = 30, Const $iValMax = 1, Const $eMode = $eDuree)
   $sDossierLog = StringRegExpReplace($sDossierLog, "[\\/]+\z", "") & "\" ; on assure un / et un seul en fin de chemin
   If Not FileExists ($sDossierLog) Then Return SetError (1, 0, False)
   If $iHistorique <= 0 Or $iHistorique > 99 Then Return SetError (2, 0, False)
   If $iValMax < 0 Then Return SetError (3, 0, False)
   If Not FileExists ($sDossierLog & "\" & $sNomFichLog) Then
	  return True ; pas encore de fichier de log -> pas de rotation
   EndIf
   If $eMode = $eDuree Then ; le critere de rotation est la date
	  $aDateCreation = FileGetTime ($sDossierLog & $sNomFichLog,  $FT_CREATED)
	  $sDateFinLog = _DateAdd ("D", $iValMax, $aDateCreation[0] & "/" & $aDateCreation[1] & "/" & $aDateCreation[2])
	  If $sDateFinLog > @YEAR & "/" & @MON & "/" & @MDAY Then
		 Return True ; date de fin du log pas encore atteinte -> pas de rotation
	  EndIf
   Else ; $eTaille : le critere de rotation est la taille du log
	  If FileGetSize ($sDossierLog & $sNomFichLog) <= $iValMax Then Return 1 ; taille max pas atteinte -> pas de rotation
   EndIf

   ; rotation des log
   $sMaskLog = StringRegExpReplace ($sNomFichLog, "([^.]*)(\..*)", "\1*\2", 1) ; insertion d'un * avant l'extension
   $aFilesLog = _FileListToArray ($sDossierLog, $sMaskLog, 1)
   _ArraySort ($aFilesLog, 0, 1)
   If ($aFilesLog[0] >= $iHistorique) Then
	  For $i=$iHistorique To $aFilesLog[0]
		 FileDelete ($sDossierLog & $aFilesLog[$i])
		 $aFilesLog[0] -= 1
	  Next
   EndIf
   For $i=$aFilesLog[0] To 1 Step -1 ; rotation des logs : ..., 2->3, 1->2
	  FileMove ($sDossierLog & $aFilesLog[$i], $sDossierLog & StringReplace ($sMaskLog, "*", StringFormat ("_%02d", $i))) ; remplacement du * par un numero de log
   Next
   FileWrite ($sDossierLog & $sNomFichLog, "") ; necessaire pour fixer la date courante au nouveau fichier
   FileSetTime ($sDossierLog & $sNomFichLog, @YEAR & @MON & @MDAY & @HOUR & @MIN & @SEC, $FT_CREATED)
   return True
EndFunc

Func CreationLog ($sDossierLog = ".", Const $sNomFichLog = "carnet.log", const $iHistorique = 30)
   $sDossierLog = StringRegExpReplace($sDossierLog, "[\\/]+\z", "") & "\"
   $sMaskLog = StringRegExpReplace ($sNomFichLog, "([^.]*)(.*)", "\1*\2", 1)
   $aFilesLog = _FileListToArray ($sDossierLog, $sMaskLog, 1)
   If Not @error Then
	  For $i=1 To $aFilesLog[0]
		 FileDelete ($sDossierLog & $aFilesLog[$i])
	  Next
   EndIf
   FileWrite ($sDossierLog & $sNomFichLog, $sNomFichLog)
   FileSetTime ($sDossierLog & $sNomFichLog, @YEAR-1 & @MON & @MDAY & @HOUR & @MIN & @SEC, $FT_CREATED)
   For $i=1 To $iHistorique-1
	  FileWrite ($sDossierLog & StringReplace ($sMaskLog, "*", StringFormat ("_%02d", $i)), $i)
   Next
EndFunc
