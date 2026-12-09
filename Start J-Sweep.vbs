Set sh = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
dir = fso.GetParentFolderName(WScript.ScriptFullName)
psFile = dir & "\J-Sweep.ps1"

If WScript.Arguments.Count > 0 Then
    If WScript.Arguments(0) = "/launch" Then
        sh.Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & psFile & """", 0, False
        WScript.Quit
    End If
End If

exitCode = sh.Run("schtasks.exe /run /tn ""J-Sweep""", 0, True)
If exitCode <> 0 Then
    Set app = CreateObject("Shell.Application")
    app.ShellExecute "wscript.exe", """" & WScript.ScriptFullName & """ /launch", "", "runas", 0
End If
