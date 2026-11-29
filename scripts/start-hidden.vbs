' Runs the proxy with no window and exits with its exit code,
' so Task Scheduler can restart it if it crashes.
Set fso = CreateObject("Scripting.FileSystemObject")
root = fso.GetParentFolderName(fso.GetParentFolderName(WScript.ScriptFullName))
Set shell = CreateObject("WScript.Shell")
shell.CurrentDirectory = root
WScript.Quit shell.Run("""" & root & "\bin\cli-proxy-api.exe"" -config """ & root & "\config.yaml""", 0, True)
