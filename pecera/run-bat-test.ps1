# Checks run.bat's guard rails and a normal launch. Output: C:\Llama\tbench\runbat-checks.txt
$ProgressPreference = 'SilentlyContinue'
$out = 'C:\Llama\tbench\runbat-checks.txt'; $bat = 'C:\Llama\pecera-engine\pecera\run.bat'
'' | Set-Content $out
function Case($name, $vars) {
  $set = ($vars.GetEnumerator() | ForEach-Object { "set `"$($_.Key)=$($_.Value)`"&" }) -join ''
  $o = cmd /c "$set $bat 9301" 2>&1 | Select-Object -First 4
  "== $name (exit $LASTEXITCODE)" | Add-Content $out; $o | Add-Content $out
}
Case 'typo placement' @{ PECERA_PLACE = 'cpu9' }
Case 'missing quant' @{ PECERA_QUANT = 'mixZ' }
Get-Process llama-server -EA SilentlyContinue | Stop-Process -Force; Start-Sleep 4
$p = Start-Process cmd -ArgumentList '/c', "$bat 9300 > C:\Llama\tbench\runbat-normal.log 2>&1" -WindowStyle Hidden -PassThru
foreach ($i in 1..80) { try { if ((Invoke-WebRequest -UseBasicParsing -TimeoutSec 3 http://127.0.0.1:9300/health).StatusCode -eq 200) { break } } catch {}; Start-Sleep 3 }
'== normal launch' | Add-Content $out
Get-Content C:\Llama\tbench\runbat-normal.log -TotalCount 5 | Add-Content $out
$c = (Get-CimInstance Win32_Process -Filter "Name='llama-server.exe'").CommandLine
"budget arg: $(($c -split '--reasoning-budget ')[1].Split(' ')[0])  ot: $(($c -split '-ot ')[1].Substring(0,30))" | Add-Content $out
python -X utf8 -c "import json,urllib.request;b=json.dumps({'messages':[{'role':'user','content':'What is 17*23? One line.'}],'max_tokens':5000}).encode();r=json.loads(urllib.request.urlopen(urllib.request.Request('http://127.0.0.1:9300/v1/chat/completions',b,{'Content-Type':'application/json'})).read());print('answer:',r['choices'][0]['message']['content'],round(r['timings']['predicted_per_second'],1),'t/s')" | Add-Content $out
Get-Process llama-server -EA SilentlyContinue | Stop-Process -Force
'DONE' | Add-Content $out
