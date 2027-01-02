' Nilly PC Manager & Tools v4.8.7 - Portable Silent Launcher (0 MB background RAM)
' created by Nilly graphics - https://nillygraphics.com/
Set fso = CreateObject("Scripting.FileSystemObject")
scriptDir = fso.GetParentFolderName(WScript.ScriptFullName)
Set WshShell = CreateObject("WScript.Shell")
WshShell.CurrentDirectory = WshShell.ExpandEnvironmentStrings("%TEMP%")
extraArg = ""
If WScript.Arguments.Count > 0 Then
    If WScript.Arguments(0) = "ChatterBlocker" Then extraArg = " -StartPage ChatterBlocker"
End If
WshShell.Run "powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & scriptDir & "\PCManagerLite.ps1""" & extraArg, 0, False
