#cs ----------------------------------------------------------------------------

 AutoIt Version: 3.3.14.5
 Author:         C. Boitel


 Préambule :
    * Le langage Autoit permet de piloter des interfaces
    logicielles construites avec les contrôles standards de Microsoft. Le
    logiciel ASDO utilise une bibliothèque d'interface qui n'est pas celle
    de Microsoft. L'interface répond tout de même aux commandes d'Autoit avec
    cependant un comportement parfois inattendu. Dans ce cas le script peut
    rester bloqué. Il faut alors l'arrêter (clic droit sur l'icône autoit dans
    la barre des tâches puis menu Exit).

    * Anti-virus. Le langage Autoit a été utilisé pour écrire des logiciels
    malveillants. Les exécutables produits par le pseudo compilateur d'Autoit
    peuvent être détectés par certains anti-virus, dont celui de Microsoft, comme
    des virus et donc éliminés.
    Solutions :
    - désactiver l'anti-virus (non recommandé)
    - créer une exception en excluant le dossier
    C:\Users\login\AppData\Local\AutoIt v3\Aut2exe ET l'executable (ex : parsivel.exe)
    - ne pas compiler le script mais le lancer avec l'interpréteur Autoit.
    Ex : "C:\Program Files (x86)\AutoIt3\AutoIt3.exe" "C:\chemin\vers\mon_script.au3"

    * Si le script n'est pas utilisé sous sa forme compilée, il faut installer
    Autoit sur le pc où il doit être exécuté

 Fonction du script :
    Ce script récupère automatiquement des données du parsivel à l'aide du
    logiciel ASDO. Si le logiciel ASDO ne s'exécute pas, le script lance ASDO.
    Il a été écrit pour piloter une vieille version d'ASDO qui ne proposait pas
    l'export automatique des données. Les versions récentes permettent cet
    export (peut-être dans un format différent).
    Le script crée des fichiers journaliers et temps réel.

  Fichiers :
    parsivel.au3 -> code principal
    log.au3 -> gestion des log (_DebugOut())
    envoi_mel.au3 -> envoi de mél (alerte)

  Usage :
    parsivel.(exe|au3) [date_jour [nom_base]] où
    - date_jour correspond à la date des données à récupérer (YYYY/MM/DD). En
    l'absence de date_jour, c'est la date se trouvant dans le fichier last_date.txt
    qui est utilisée ou à défaut la date du jour courant
    - nom_base est le nom de la base ASDO à interroger. Implique la présence de date_jour.
    En l'absence de nom_base, c'est la base indiquée dans la variable
    $sBaseASDO qui est utilisée.

    Fichier last_date.txt. Utilisé uniquement quand le script est appelé sans argument.
    Contient la dernière date lue et est mis à jour après chaque récupération de
    données (date dernière données) sauf si la date lue est le jour courant.


  Variables globales du script parsivel.au3 :
    $sASDOPath = chemin jusqu'à l'exécutable ASDO.exe
    $sASDOversion = version du programme ASDO (propriétés asdo.exe, onglet "Détails"). Ex : 1.15.0.0
    $sNomFenetreParsivel = identifiant de la fenêtre principale composée du titre de la fenêtre
        et de sa class. Obtenus à partir de l'outil "Autoit Window Info".
    $sAdressesMel = adresses méls séparées par des ";", destinataires des messages d'alerte
    Cette variable peut aussi être initialisée à partir d'une liste d'adresses mél enregistrées
    dans un fichier adresses_mel.txt placé dans le dossier du script. Les adresses doivent être
    sur une seule ligne et séparées par des ";".
    $mPrefixeFichier = tableau associatif contenant les prefixes des fichiers de sortie pour chaque
        base ASDO.
    $sPathFichier = dossier de sauvegarde des fichiers journaliers
    $sPathFichierTR = dossier de sauvegarde des fichiers temps réel
    $sBaseASDO = nom de la base ASDO à interroger par défaut
    $DESACTIVE_MEL="" -> si cette variable existe (non commentée), les alertes par mél sont désactivées

  Variables globales du module envoi_mel.au3 :
    $s_SmtpServer = serveur SMTP
    $s_FromName = @ComputerName
    $s_FromAddress = @ComputerName & "@domaine"


  Recette d'installation et d'utilisation :
    1 - télécharger l'interpréteur Autoit (https://www.autoitscript.com/site/autoit/downloads/)
    2 - installer
    3 - créer un dossier pour y déposer le script autoit parsivel.au3 et ses modules
    4 - ajuster les variables globales du début du script
    5 - créer un script batch (*.bat) de lancement du script autoit avec un contenu du type
        @echo off
        "C:\Program Files (x86)\AutoIt3\AutoIt3.exe" "C:\chemin\vers\parsivel.au3" > "C:\chemin\vers\parsivel.log"
    6 - créer une tâche planifiée pour exécuter le script batch à intervalle régulier

    Les fichiers journaliers contenant les données antérieures à aujourd'hui sont créés dans le
    dossier $sPathFichier. La première exécution du script dans la journée, crée le fichier journalier
    de la veille. Les suivantes crées des fichiers partiels de la journée en cours (temps réel).
    L'idéal est de créer une tâche planifiée juste après minuit qui peut ou non se répétée x fois dans
    la journée.
    Les fichiers contenant des données du jour sont enregistrées dans le dossier $sPathFichierTR.
    A chaque appel, la totalité des données du jour sont récupérées.

Derniere modification : 07/12/2026

#ce ----------------------------------------------------------------------------

#pragma compile(Console, false)

#include <Misc.au3>
#include <Date.au3>
#include <GuiTab.au3>
#include <WinAPISysWin.au3>
#include <File.au3>
#include <String.au3>
#include <GuiComboBoxEx.au3>
#include <WinAPIProc.au3>
#include <WindowsConstants.au3>
#include <GuiMenu.au3>
#include <SendMessage.au3>
#include <Memory.au3>
#include <WinAPIProc.au3>
#include <WinAPIError.au3>

#include "log.au3"
#include "envoi_mel.au3"

Opt("MouseCoordMode", 2)

Const $sASDOExec = "ASDO.exe"

; ===============================================================================================================================
; Variables globales à ajuster
; ===============================================================================================================================

Const $sASDOPath = "D:\ASDO\" & $sASDOExec
Const $sASDOversion = "1.15.0.0"
Const $sNomFenetreParsivel = "[TITLE:ASDO;CLASS:TASDOForm.UnicodeClass]"
Const $sFichierAdresseMel = @ScriptDir & "\adresses_mel.txt"
$sAdressesMel = "" ; "prenom.nom@domaine; ..."
Global $mPrefixeFichier[]
$mPrefixeFichier["0SIRTA_LPN"]="parsivel_Lpn"
$mPrefixeFichier["00000SIRTA"]="parsivel"
Const $sPathFichier = "D:\data\parsivel"
Const $sPathFichierTR = $sPathFichier&"\tr"
Global $sBaseASDO = "0SIRTA_LPN"

;~ commenter la declaration ci-dessous pour activer l'envoi des mels d'alerte
;~ Const $DESACTIVE_MEL=""

; ===============================================================================================================================
; Fonctions diverses et variables de travail
; ===============================================================================================================================

Const $sLastDateFile = @ScriptDir & "\last_date.txt"

Global $hCtrlDateDebut, $TDateTimePicker, $hCtrlDateFin, $hCtrlHeureDebut, $TDateTimePicker, $hCtrlHeureFin, _
    $hCtrlModeLine, $hCtrlBase, $hCtrlTimeRange

Global Const $CDM_GETFILEPATH = 0x0465

; #FUNCTION# ====================================================================================================================
; Name ..........: _CDM_GetFilePath
; Description ...: Envoie le message CDM_GETFILEPATH aux anciens modèles de boites de dialogue (Common Dialog Box Library)
;                  "Enregistrer sous" ou "ouvrir" pour récupérer le chemin vers le fichier choisi.
; Syntax ........: _CDM_GetFilePath($hWnd)
; Parameters ....: $hWnd                - handle de la boite de dialogue
; Return values .: Chemin vers le fichier ou ""
; Remarks .......: Ces anciens modèles de boites de dialogue ont été remplacés par de nouvelles à partir de Windows Vista mais
;                  sont toujours utilisées par d'anciens logiciels. Les nouveaux modèles de boites ne répondent pas au message
;                  CDM_GETFILEPATH.
; Example .......: No
; ===============================================================================================================================
Func _CDM_GetFilePath($hWnd)
    If Not IsHWnd($hWnd) Then Return SetError(1, 0, "")

    Local $iPID = WinGetProcess($hWnd)
    Local $iBufferChars = 260 ; MAX_PATH
    Local $iBufferBytes = $iBufferChars * 2 ; Taille en octets (wchar = 2 octets)
    Local $tBuffer = DllStructCreate("wchar[" & $iBufferChars & "]")

    ; création d'une mémoire partagée pour échanger entre deux processus (script autoit et programme parent de la boite de dialogue)
    Local $hProcess = _WinAPI_OpenProcess(BitOR($PROCESS_VM_OPERATION, $PROCESS_VM_READ, $PROCESS_VM_WRITE), False, $iPID)
    If Not $hProcess Then Return SetError(2, 0, "")

    Local $pRemoteMem = _MemVirtualAllocEx($hProcess, 0, $iBufferBytes, $MEM_COMMIT, $PAGE_READWRITE)
    If Not $pRemoteMem Then
        _WinAPI_CloseHandle($hProcess)
        Return SetError(2, 0, "")
    EndIf

    Local $iRet = _SendMessage($hWnd, $CDM_GETFILEPATH, $iBufferChars, $pRemoteMem)
    Local $sFilePath = ""

    If $iRet > 0 Then
        Local $iRead = 0
        If _WinAPI_ReadProcessMemory($hProcess, $pRemoteMem, DllStructGetPtr($tBuffer), $iBufferBytes, $iRead) Then
            $sFilePath = DllStructGetData($tBuffer, 1)
        EndIf
    EndIf

    _MemVirtualFreeEx($hProcess, $pRemoteMem, 0, $MEM_RELEASE)
    _WinAPI_CloseHandle($hProcess)

    If $sFilePath = "" Then Return SetError(3, 0, "")
    Return $sFilePath
EndFunc

;~ Global Const $CDM_FIRST = 0x0464
;~ Global Const $CDM_SETCONTROLTEXT = ($CDM_FIRST + 0x0004) ; 0x0468

;~ Global Const $cmb13 = 0x047C ; ComboBox Nom du fichier
;~ Global Const $edt1  = 0x0480 ; Edit Nom du fichier

;~ Local $hDlg = WinWait("[CLASS:#32770]", "", 5)
;~ If Not $hDlg Then Exit MsgBox(16, "Erreur", "Boîte de dialogue introuvable.")

;~ _SetDialogControlText_Doc($hDlg, $cmb13, "test_doc_officielle.txt")

;~ ; ==============================================================================
;~ ; Fonction 100% basée sur les fonctions documentées de l'aide AutoIt
;~ ; ==============================================================================
;~ Func _SetDialogControlText_Doc($hWnd, $iControlID, $sText)
;~     ; 1. Récupérer le PID du processus propriétaire de la fenêtre
;~     Local $iPID = WinGetProcess($hWnd)
;~     If $iPID = -1 Then Return SetError(1, 0, False)

;~     ; 2. Ouvrir le processus cible avec droits d'écriture mémoire
;~     Local $iAccess = BitOR($PROCESS_VM_OPERATION, $PROCESS_VM_WRITE)
;~     Local $hProcess = _WinAPI_OpenProcess($iAccess, False, $iPID)
;~     If Not $hProcess Then
;~         ConsoleWrite("Erreur _WinAPI_OpenProcess : " & _WinAPI_GetLastErrorMessage() & @CRLF)
;~         Return SetError(2, 0, False)
;~     EndIf

;~     ; 3. Préparer le buffer local en Unicode (UTF-16LE)
;~     Local $iBytes = (StringLen($sText) + 1) * 2
;~     Local $tLocalBuffer = DllStructCreate("wchar[" & (StringLen($sText) + 1) & "]")
;~     DllStructSetData($tLocalBuffer, 1, $sText)

;~     ; 4. Allouer la mémoire dans le processus distant
;~     Local $pRemoteBuffer = _MemVirtualAllocEx($hProcess, 0, $iBytes, $MEM_COMMIT, $PAGE_READWRITE)
;~     If Not $pRemoteBuffer Then
;~         ConsoleWrite("Erreur _MemVirtualAllocEx : " & _WinAPI_GetLastErrorMessage() & @CRLF)
;~         _WinAPI_CloseHandle($hProcess)
;~         Return SetError(3, 0, False)
;~     EndIf

;~     ; 5. Copier le texte dans la mémoire distante et envoyer le message
;~     Local $iWritten = 0
;~     If _WinAPI_WriteProcessMemory($hProcess, $pRemoteBuffer, DllStructGetPtr($tLocalBuffer), $iBytes, $iWritten) Then
;~         _SendMessage($hWnd, $CDM_SETCONTROLTEXT, $iControlID, $pRemoteBuffer)
;~     Else
;~         ConsoleWrite("Erreur _WinAPI_WriteProcessMemory : " & _WinAPI_GetLastErrorMessage() & @CRLF)
;~     EndIf

;~     ; 6. Libérer la mémoire distante et fermer le handle du processus
;~     _MemVirtualFreeEx($hProcess, $pRemoteBuffer, 0, $MEM_RELEASE)
;~     _WinAPI_CloseHandle($hProcess)
;~     Return True
;~ EndFunc


; #FUNCTION# ====================================================================================================================
; Name ..........: WinStdDialogBoxWait
; Description ...: Interrompt le script jusqu'à ce qu'une boite de dialogue apparaisse ([CLASS:#32770]) . Mêmes paramètres que pour WinWait().
; Syntax ........: WinStdDialogBoxWait (Const $sTitle, Const $sText, Const $iDelai)
; Parameters ....: $sTitle              - [const] a string value.
;                  $sText               - [const] a string value.
;                  $iDelai              - [const] an integer value.
; Return values .: le handle de la fenêtre ou 0 si le délai est expiré
; Modified ......:
; Example .......: No
; ===============================================================================================================================
Func WinStdDialogBoxWait (Const $sTitle, Const $sText, Const $iDelai)
    Local $iPid = WinGetProcess($sTitle, $sText)
    Local $Hwnd = 0
    Local $hTimer = TimerInit ()
    Do
      Local $aHwndStdDlg = WinList("[CLASS:#32770]")
      For $i=1 To $aHwndStdDlg[0][0]
         If WinGetProcess($aHwndStdDlg[$i][1]) = $iPid Then
            $Hwnd = $aHwndStdDlg[$i][1]
            ExitLoop 2
         EndIf
      Next
      Sleep (250)
    Until TimerDiff($hTimer) > $iDelai*1000
    Return $Hwnd
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: ControlStateWait
; Description ...: Attend au maximum $iTimeOut secondes, que le control $controlID passe dans l'etat $sEtat.
; Syntax ........: ControlStateWait ($hWnd, $controlID, $sEtat[, $iTimeout = 0])
; Parameters ....: $hWnd                - a handle value.
;                  $controlID           - an ID control.
;                  $sEtat               - a string value ("IsEnabled", "IsVisible", ...)
;                  $iTimeout            - [optional] an integer value. Default is 0.
; Return values .: False -> état du contrôle différent de $sEtat
;                  True -> l'état du contrôle est $sEtat
; Modified ......:
; Remarks .......: $iTimeOut = 0 -> pas de timeout
;                  Les etats possibles sont ceux de la fonction ControlCommand()
; Example .......: No
; ===============================================================================================================================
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

; #FUNCTION# ====================================================================================================================
; Name ..........: ControlWaitEnable
; Description ...:
; Syntax ........: ControlWaitEnable (Const $hWnd, Const $sText, Const $idControl[, $iTimeout = 0])
; Parameters ....: $hWnd                - [const] a handle value.
;                  $sText               - [const] a string value.
;                  $idControl           - [const] an integer value.
;                  $iTimeout            - [optional] an integer value. Default is 0.
; Return values .: Faux est retourné si la fenêtre n'a pas repondu au delà de $iTimeout secondes sinon vrai
; Modified ......:
; Remarks .......: Est utilisée pour détecter quand la fenêtre principale n'est plus verrouillée par la sauvegarde des données.
;                  On cherche à lire le contenu texte d'un des contrôles enfants de la fenêtre principale.
;                  La fonction ControlStateWait() ne semble pas faire l'affaire.
;                  Contrairement aux apparences, ce n'est pas une fonction générique. Le contrôle choisi doit contenir du texte
;                  récupérable. Dans ce script c'est le comboBox qui contient la liste des bases qui est utilisé (visible
;                  uniquement en mode offline).
; Example .......: No
; ===============================================================================================================================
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

; #FUNCTION# ====================================================================================================================
; Name ..........: InitASDO
; Description ...: Configuration du logiciel ASDO et activation des acquisitions
; Syntax ........: InitASDO (Const $hWnd)
; Parameters ....: $hWnd                - [const] a handle value. Fenêtre principale d'ASDO.
; Return values .: None
; Modified ......:
; Remarks .......: Si le lancement des acquisitions échoue, le script s'arrête sur une erreur.
; Example .......: No
; ===============================================================================================================================
Func InitASDO (Const $hWnd)
    ;~ Récupère les adresses méls des destinataires des alertes
    If FileExists ($sFichierAdresseMel) Then
        $sAdressesMel = FileRead ($sFichierAdresseMel)
    EndIf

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

; #FUNCTION# ====================================================================================================================
; Name ..........: IdentifierControles
; Description ...: Recherche les handles d'une liste de contrôles de la fenêtre $hWnd
; Syntax ........: IdentifierControles (Const $hWnd)
; Parameters ....: $hWnd                - [const] a handle value. Handle de la fenetre principale de ASDO
; Return values .: None
; Modified ......:
; Remarks .......: Les numeros d'instance releves avec 'Autoit Window Info' qui permettent d'identifier les contrôles de l'onglet
;                  'Data', ne sont pas constants au cours de l'exécution du programme.
;                  Pour identifier les contrôles de manière certaine on recherche leur handle qui eux ne changent pas
;                  tant que le programme n'est pas arrêté. La recherche et l'identification des contrôles de l'onglet 'Data'
;                  se fait par les coordonnées du point central du contrôle dans la fenêtre et sa classe
;                  (obtenus par 'Autoit Window Info').
;                  A la sortie de la fonction, les handles des contrôles recherchés sont dans des variables globales
;                  Ex : $hCtrlDateDebut pour le contrôle DatePicker de choix de la date de début de la période de temps à
;                  sélectionner.
; ===============================================================================================================================
Func IdentifierControles (Const $hWnd)
    ; Chaque ligne contient les informations permettant d'identifier un contrôle
    ; posX (~centre), posY (~centre), classe, nom de la variable globale qui va recevoir le handle
    local $aCtrls[][] = [[40, 40, "TTntComboBox.UnicodeClass", "hCtrlModeLine"], _
    [120, 640, "TDateTimePicker", "hCtrlDateDebut"],[120, 665, "TDateTimePicker", "hCtrlDateFin"], _
    [200, 640, "TDateTimePicker", "hCtrlHeureDebut"], [200, 665, "TDateTimePicker", "hCtrlHeureFin"], _
    [200, 50, "TTntComboBox.UnicodeClass", "hCtrlBase"], [200, 620, "TTntComboBox.UnicodeClass", "hCtrlTimeRange"]]
    local $iNbCtrlTrouves = 0
    local $bOffLine = False

    ; La position des contrôles depend de la taille de la fenetre. On doit donc fixer la taille de la fenetre
    ; à celle qui a ete choisie au moment ou ont ete releve les positions des controles avec 'Autoit Window Info'
    WinMove ($hWnd, "", Default, Default, 823, 764)
    ; Pour être certain d'être dans l'onglet 'Data'
    $hCtrlTab = ControlGetHandle ($hWnd, "", "[CLASS:TTntPageControl.UnicodeClass; INSTANCE:1]")
    $iIndex = _GUICtrlTab_FindTab ($hCtrlTab, "Data")
    ; si l'onglet selectionné est déjà 'Data' on ne le resélectionne pas par un clic car cela
    ; empêche la suite du code de fonctionner correctement (selection des dates) ?!
    If _GUICtrlTab_GetCurSel ($hCtrlTab) <> $iIndex Then
        _GUICtrlTab_ClickTab ($hCtrlTab, $iIndex)
    EndIf

    $iCtrlNb = UBound ($aCtrls) ; nombre de contrôles à identifier
    Local $aWins = _WinAPI_EnumChildWindows ($hWnd)
    $iWinNb = $aWins[0][0] ; nombre de fenêtres enfants (controles) trouvées dans l'application
    For $j=0 To $iCtrlNb-1
        ; recherche du handle du $j ième contrôle parmi tous ceux de la fenêtre
        For $i=1 To $iWinNb
        $aPos = ControlGetPos ($hWnd, "", $aWins[$i][0])
        ; Même position et même classe -> la fenêtre du contrôle est trouvée
        If $aCtrls[$j][2] == $aWins[$i][1] And _WinAPI_PtInRectEx ($aCtrls[$j][0], $aCtrls[$j][1], $aPos[0], $aPos[1], $aPos[0]+$aPos[2], $aPos[1]+$aPos[3]) Then
            $iNbCtrlTrouves += 1
            ; affectation des handles des contrôles à des variables globales
            Assign($aCtrls[$j][3], $aWins[$i][0], $ASSIGN_FORCEGLOBAL)
            If Not $bOffLine And $hCtrlModeLine And $hCtrlModeLine = $aWins[$i][0] Then
                ; Une fois que le contrôle de sélection de mode est trouvé on bascule en mode offline pour pouvoir avoir acces
                ; au contrôle de sélection de la base qui sinon n'est pas trouvé par _WinAPI_EnumChildWindows().
                ; Note : c'est pourquoi le contrôle de sélection de la base doit absolument se trouver apres
                ; le contrôle de mode dans le tableau $aCtrls[]
                _DebugOut ("Passage en mode offline")
                ControlCommand($hWnd, "", $hCtrlModeLine, "SelectString", "Offline")
                $bOffLine = True
                $aWins = _WinAPI_EnumChildWindows($hWnd)
                $iWinNb = $aWins[0][0]
                ; $j=0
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

; ===============================================================================================================================
; Debut du script
; ===============================================================================================================================

; Fichier de log créé uniquement si exécution de la version compilée du script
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

; ===============================================================================================================================
; Lecture des arguments optionnels de la ligne de commande (1 : date a recuperer, 2 : base a interroger)
; On ne récupère jamais plus d'une journée à la fois. La date de fin est toujours minuit après la date de début

; Fixe les dates de debut et de fin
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
Else
    $iPid = WinGetProcess($hWnd)
EndIf

$hWnd = WinGetHandle ($sNomFenetreParsivel)
If ControlCommand ($hWnd, "", "Start", "IsEnabled", "") Then
    $sMsg = "L'application ASDO est lancee mais pas l'acquisition."
    _DebugOut ($sMsg)
    EnvoyerUnMel ($sAdressesMel, $sMsg, "Alerte parsivel")
    Exit (1)
EndIf

; la fenêtre du programme doit être visible pour que tout fonctionne correctement
; Si l'application ne peut être rendu visible par autoit, on redémarre
WinSetState($hWnd, "", @SW_MINIMIZE)
WinSetState($hWnd, "", @SW_RESTORE)
If Not BitAND(WinGetState($hWnd), $WIN_STATE_VISIBLE) Then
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
If Not MapExists($mPrefixeFichier, $sBaseASDO) Then
    $sMsg = "Pas de préfixe de fichier défini pour la base " & $sBaseASDO
    _DebugOut ($sMsg)
    EnvoyerUnMel ($sAdressesMel, $sMsg, "Alerte parsivel")
    Exit(1)
EndIf

; Sélection de la base SIRTA (identifiant de la station indiqué dans la configuration de l'instrument ...
ControlCommand($hWnd, "", $hCtrlBase, "SelectString", $sBaseASDO)
$sBaseSelec = ControlCommand($hWnd, "", $hCtrlBase, "GetCurrentSelection", $sBaseASDO)

If $sBaseSelec <> $sBaseASDO Then
    _DebugOut ("La base " & $sBaseASDO & " n'a pas pu etre selectionnee")
    FinDuScript ($hWnd)
    Exit (1)
EndIf

; ... et choix d'une periode de donnees avec dates de debut et de fin
ControlCommand($hWnd, "", $hCtrlTimeRange, "SelectString", "Arbitrary")

; Date et heure de debut et de fin
; ATTENTION : l'horodatage semble etre en fin de mesure c'est pourquoi l'heure de la premiere mesure recuperee
; est a 00:01 et pas 00:00. Ne pas modifier le code pour compenser et avoir la mesure horodatee 00:00 mais
; laisser les heures de recuperation a 00:00
; Le programme est cense etre lance a minuit

$aSplitDate = StringSplit ($sDateDebut, "/", $STR_NOCOUNT)
$sDateStart = $aSplitDate[2] & "/" & $aSplitDate[1] & "/" & $aSplitDate[0]
$sTimeStart = "00:00:00"

$aSplitDate = StringSplit ($sDateFin, "/", $STR_NOCOUNT)
$sDateEnd = $aSplitDate[2] & "/" & $aSplitDate[1] & "/" & $aSplitDate[0]
$sTimeEnd = "00:00:00"

_DebugOut ("Debut " & $sDateStart & " " & $sTimeStart)
_DebugOut ("Fin " & $sDateEnd & " " & $sTimeEnd)

; Il y deux manieres de saisir la date dans l'interface.
; 1 - a l'aide du control calendrier
; 2 - par une saisie au clavier des valeurs de la date dans les 3 champs du control
; ControlSetText () ne fonctionne pas
;
; methode 1 : echec de la simulation meme avec la fonction _GUICtrlDTP_SetSystemTime().
; La date apparait bien correctement mais n'est pas prise en compte
; methode 2 : semble fonctionner, en envoyant la sequence de caracteres correspondant a la date apres
; avoir pris la precaution d'attribuer le focus au control et avoir clique dedans pour
; selectionner le premier champs (celui du jour)

; Il semble qu'il y ait un bug dans le controle calendrier de l'interface Parsivel pour
; le passage du 30 au 31 des mois ayant 31 jours. Quand on fixe la date au 31/m/2019
; que ce soit pour la date de debut ou la date de fin, il inscrit la date du debut du mois
; a la place c.a.d le 01/m/2019. Ce bug est apparu en 2019 !
; La solution trouvee est d'envoyer deux fois la date (?!)

SetDate ($hWnd, $hCtrlDateDebut, $sDateStart)
SetDate ($hWnd, $hCtrlDateDebut, $sDateStart)
SetTime ($hWnd, $hCtrlHeureDebut, $sTimeStart)

SetDate ($hWnd, $hCtrlDateFin, $sDateEnd)
SetDate ($hWnd, $hCtrlDateFin, $sDateEnd)
SetTime ($hWnd, $hCtrlHeureFin, $sTimeEnd)

ControlClick ($hWnd, "", "OK")
; ComboBox qui apparaît en mode offline et qui contient la liste des bases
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

;~ ControlSend ($hWnd, "", "", "!dx")
; menus : Database -> Export Visible Range
$hMenu = _GUICtrlMenu_GetMenu ($hWnd)
$hSubMenu = _GUICtrlMenu_GetItemSubMenu ($hMenu, _GUICtrlMenu_FindItem ($hMenu, "Database", True))
$iIndex = _GUICtrlMenu_FindItem ($hSubMenu, "export", True)
$iMenuID = _GUICtrlMenu_GetItemID ($hSubMenu, $iIndex)
_WinAPI_PostMessage ($hWnd, $WM_COMMAND, $iMenuID, 0)

$hSaveWin = WinStdDialogBoxWait ($sNomFenetreParsivel, "", 10)
if Not $hSaveWin Then
    Local $sMsg = "La fenêtre d'enregistrement n'est pas apparue"
    EnvoyerUnMel ($sAdressesMel, $sMsg, "Alerte parsivel")
    _DebugOut($sMsg)
    FinDuScript ($hWnd)
    Exit(1)
EndIf

$sPrefixeFichier = $mPrefixeFichier[$sBaseASDO]

;~ Sauvegarde des donnees
If $sDateDebut = $sAujourdhui Then
    _DebugOut("Temps réel")
    Local $sChemin=$sPathFichierTR
Else
    _DebugOut("Fichier journalier")
    Local $sChemin=$sPathFichier
EndIf

Const $iComboExID = 1148 ; ID standard Win32 (cmb13 = 0x047C)
$sFichierParsivel = $sChemin & "\" & $sPrefixeFichier & "_" & StringRegExpReplace (StringReplace  ($sDateDebut, "/", "") & "_000000", "/", "") & ".txt"
If FileExists($sFichierParsivel) Then FileDelete($sFichierParsivel)
_DebugOut ("Enregistrement des donnees dans le fichier " & $sFichierParsivel)
;~ If Not ControlStateWait ($hSaveWin, "[CLASS:ComboBoxEx32; ID:"&$iComboExID&"]", "IsEnabled", 10) Then
;~ If Not ControlStateWait ($hSaveWin, "[CLASS:ComboBoxEx32; ID:"&$iComboExID&"]", "IsVisible", 10) Then
;~ 	_DebugOut("Le champ de saisie du nom de fichier n'a pas ete trouve dans le délai de 10 secondes" )
;~ 	FinDuScript($hWnd)
;~ 	Exit(0)
;~ EndIf

$hComboEx = ControlGetHandle($hSaveWin, "", "[CLASS:ComboBoxEx32; ID:"&$iComboExID&"]")
If Not $hComboEx Then
    _DebugOut("Le champ de saisie du nom de fichier n'a pas ete trouve" )
    WinClose($hSaveWin)
    FinDuScript($hWnd)
    Exit(0)
EndIf

; Il faut attendre que le champ de saisie du nom de fichier ait été initialisé par l'historique (MRU : Most Recently Used)
; des noms précédement saisis. Si on injecte un nouveau nom trop tôt, il sera écrasé par cette initialisation.
; Trouver un autre moyen, plus solide que la pause
Sleep (5000)

;~ _GUICtrlComboBoxEx_SetEditText

ControlSetText ($hSaveWin, "", "[CLASS:ComboBoxEx32; ID:"&$iComboExID&"]", $sFichierParsivel, 1)

; Laisse du temps à la prise en compte du nouveau nom de fichier
; Trouver un autre mécanisme que la pause voire supprimer la pause si elle s'avère inutile
Sleep (5000)
; 2. Notification directe du dialogue principal (#32770)
;~ _SendMessage($hSaveWin, $WM_COMMAND, _WinAPI_MakeLong($iComboExID, $CBN_EDITCHANGE), $hComboEx)
;~ _SendMessage($hSaveWin, $WM_COMMAND, _WinAPI_MakeLong($iComboExID, $CBN_KILLFOCUS), $hComboEx)

Local $sChemin = _CDM_GetFilePath($hSaveWin)

If Not ($sChemin == $sFichierParsivel) Then
    _DebugOut("Le chemin de sauvegarde '" & $sChemin & "' n'est pas valide")
    If FileExists ($sChemin) Then
        _DebugOut("Effacement du fichier : " & $sChemin)
        FileDelete ($sChemin)
    EndIf
    WinClose($hSaveWin)
    FinDuScript ($hWnd)
    Exit (0)
Else
    _DebugOut("Chemin de sauvegarde : " & $sChemin)
    ; bouton "Enregistrer"
    _DebugOut ("Texte du bouton cliqué : "&ControlGetText($hSaveWin, "", "Button2"))
    If ControlClick($hSaveWin, "", "Button2") = 0 Then
      _DebugOut ("Echec du clic sur le bouton 'Enregistrer'")
    EndIf

    ; attente de la fin de l'enregistrement
    If Not ControlWaitEnable($hWnd, "", "[CLASS:TTntComboBox.UnicodeClass; INSTANCE:3]", 3) Then
        _DebugOut("Echec de l'enregistrement")
        WinClose ($hSaveWin)
    EndIf
EndIf

WinWaitClose ($hSaveWin)

; Par précaution. Attendre que le fichier soit complètement enregistré avant de compter ses lignes
Sleep (1000)

; test ajouté pour comprendre pourquoi le fichier journalier est parfois enregistré dans le dossier TR malgré
; tous les contrôles mis en place
_DebugOut("Verification de l'enregistrement du fichier " & $sFichierParsivel)
If Not FileExists($sFichierParsivel) Then
    _DebugOut("Le fichier " & $sFichierParsivel & " n'existe pas")
Else
    _DebugOut ("Fin de l'enregistrement")
    _DebugOut("Le fichier " & $sFichierParsivel & " existe")
    If _FileCountLines ($sFichierParsivel) = 3 Then
        $aLigne2 = _StringExplode(FileReadLine ($sFichierParsivel, 2), ";")
        If $aLigne2[0] <> $sDateDebut Then
            $sMsg = "La base '" & $sBaseASDO & "' ne contient pas de donnees pour la date demandee"
            _DebugOut ($sMsg)
            EnvoyerUnMel ($sAdressesMel, $sMsg, "Alerte parsivel")
            FileDelete ($sFichierParsivel)
        EndIf
    EndIf
EndIf

; Si le script est appelé sans argument de date, cela signifie une récupération automatique.
; Le fichier $sLastDateFile est mis à jour.
; Dans le cas contraire la récupération est manuelle, ponctuelle.
; On ne met pas à jour le fichier $sLastDateFile
If $CmdLine[0] = 0 Then
    ; La date de début est antérieure à aujourd'hui. On avance d'un jour
    If _DateDiff ('D', $sDateDebut, $sAujourdhui) > 0 Then
        $sDateDebut = _DateAdd('D', 1, $sDateDebut)
    EndIf
    _DebugOut("Mémorisation de la prochaine date à lire : " & $sDateDebut)
    If FileExists($sLastDateFile) Then FileDelete($sLastDateFile)
    FileWriteLine($sLastDateFile, $sDateDebut)
EndIf

FinDuScript ($hWnd)
Exit (0)
