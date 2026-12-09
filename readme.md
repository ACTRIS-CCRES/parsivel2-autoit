# Parsivel AutoIt Script Documentation

## Preamble

- **AutoIt Language**: AutoIt allows controlling software interfaces built with Microsoft standard controls.  
  The ASDO software uses a custom interface library that is not Microsoft’s.  
  The interface still responds to AutoIt commands, but sometimes with unexpected behavior. In such cases, the script may hang.  
  To stop it: right‑click on the AutoIt icon in the taskbar, then select **Exit**.

- **Antivirus**: AutoIt has been used to write malware.  
  Executables produced by AutoIt’s pseudo-compiler may be detected by some antivirus software (including Microsoft’s) as viruses and therefore removed.  
  **Solutions**:  
  - Disable the antivirus (not recommended).  
  - Create an exception excluding the folder:  
    `C:\Users\login\AppData\Local\AutoIt v3\Aut2exe`  
    **AND** the executable (e.g., `parsivel.exe`).  
  - Do not compile the script; run it with the AutoIt interpreter instead:  
    ```bat
    "C:\Program Files (x86)\AutoIt3\AutoIt3.exe" "C:\path\to\my_script.au3"
    ```

- **Note**: If the script is not used in compiled form, AutoIt must be installed on the PC where it will run.

---

## Function of the Script

This script automatically retrieves data from the Parsivel device using the ASDO software.  
It was written for an older version of ASDO that did not provide automatic data export. Newer versions support data export (possibly in a different format).  

The script generates **daily** and **real-time** files.

---

## Files

- `parsivel.au3` → main code  
- `log.au3` → log management (`_DebugOut()`)  
- `envoi_mel.au3` → email sending (alerts)  
- `last_date.txt` → Used only when the script is called without arguments.
                     Contains the last read date and is updated after each data 
                     retrieval (date of the latest data), unless the read date is the current day.  
- `adresses_mel.txt` → email addresses of the alert recipients separated by the ';' character.  


---

## Usage

```
parsivel.(exe|au3) [date_day [base_name]]
```

- `date_day`: the date of the data to retrieve (`YYYY/MM/DD`).  
  If not provided, the script uses the date in `last_date.txt`, or the current date if the file is missing.  
- `base_name`: name of the ASDO database to query (**requires `date_day`**).  
  If not provided, the default base defined in `$sBaseASDO` is used.  

---

## Global Variables (`parsivel.au3`)

- `$sASDOPath` = path to the `ASDO.exe` executable  
- `$sASDOversion` = ASDO program version (check `asdo.exe` properties, "Details" tab), e.g. `1.15.0.0`  
- `$sNomFenetreParsivel` = identifier of the main window (title + class), obtained using the *AutoIt Window Info* tool on the ASDO window  
- `$sAdressesMel` = email addresses separated by `;` (alert recipients)  
This variable can also be initialized from a list of email addresses saved in a file named `adresses_mel.txt` located in the script's folder. The addresses must be on a single line and separated by semicolons (;).   
- `$mPrefixeFichier` = associative array of output file prefixes for each ASDO database  
- `$sPathFichier` = folder for daily files  
- `$sPathFichierTR` = folder for real-time files  
- `$sBaseASDO` = default ASDO database name to query  
- `$DESACTIVE_MEL=""` → if present (not commented out), email alerts are disabled  

---

## Global Variables (`envoi_mel.au3`)

- `$s_SmtpServer` = SMTP server  
- `$s_FromName` = `@ComputerName`  
- `$s_FromAddress` = `@ComputerName & "@my_domain"`  

---

## Installation and Usage Recipe

1. Download the AutoIt interpreter: https://www.autoitscript.com/site/autoit/downloads/  
2. Install AutoIt (choose Edit mode rather than Run when prompted)  
3. Create a folder and place `parsivel.au3` and its modules inside.  
4. Adjust the global variables at the beginning of the script.  
5. If the script is not compiled, create a batch file (*.bat) to launch the AutoIt script, for example:  
   ```bat
   @echo off
   "C:\Program Files (x86)\AutoIt3\AutoIt3.exe" "C:\path\to\parsivel.au3" > "C:\path\to\parsivel.log"
   ```
6. Create a scheduled task to execute the batch script at regular intervals.  
   Recommended: schedule a task just after midnight, optionally repeated during the day

---

## Data Storage

- **Daily files** (data before today): created in `$sPathFichier`.  
  - The first run of the day creates the daily file for the **previous day**.  
  - Later runs create partial files for the **current day** (see the next section).  

- **Real-time files** (data of the current day): created in `$sPathFichierTR`.  
  - At each run, **all available data of the current day** is retrieved.

  
---

## Debugging

Currently, the messages recorded in the log file or sent by email are in French.  

---

**Last modification: 12/11/2026**
