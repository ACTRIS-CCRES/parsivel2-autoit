#include <Inet.au3>
#include <StringConstants.au3>

;~ EnvoyerUnMel ("boitel@lmd.polytechnique.fr;christophe.boitel@lmd.polytechnique.fr", "Message test")
;~ Exit (0)

Func EnvoyerUnMel (Const $sAdresses, Const $msg, Const $s_Subject="Alerte")
   If IsDeclared ("DESACTIVE_MEL") Then
	  Return
   EndIf
   Const $s_SmtpServer = "lmdx.lmd.polytechnique.fr" ; a definir en dur
   Const $s_FromName = @ComputerName ; a definir en dur
   Const $s_FromAddress = @ComputerName & "@lmd.polytechnique.fr" ; a definir en dur
   $aAdresses = StringSplit ($sAdresses, ",;", $STR_NOCOUNT)
   For $sAdresse In $aAdresses
	  $s_ToAddress = $sAdresse
;~ 	  $s_Subject = "Alerte éolienne" ; a definir en dur
	  Dim $as_Body[2]
	  $as_Body[0] = @YEAR & "/" & @MON & "/" & @MDAY & " " & @HOUR & ":" & @MIN & ":" & @SEC & "TU: " & $msg
	  If Not _INetSmtpMail ($s_SmtpServer, $s_FromName, $s_FromAddress, $s_ToAddress, $s_Subject, $as_Body, @ComputerName, -1, False) Then
		 ConsoleWrite ("Code d'erreur : " & @error & @CRLF)
	  EndIf
   Next
 EndFunc

