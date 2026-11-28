# cpu4 vs cpu5 expert placement at 128k context through run.bat. Output: C:\Llama\tbench\place-test.txt
$ProgressPreference = 'SilentlyContinue'
$out = 'C:\Llama\tbench\place-test.txt'
"free_start $(nvidia-smi --query-gpu=memory.free --format=csv,noheader)" | Set-Content $out
$req = "import json,urllib.request,sys;t=open(r'C:\Llama\tbench\expert-corpus.txt',encoding='utf-8').read()[:int(sys.argv[1])];b=json.dumps({'messages':[{'role':'user','content':t+'\n\nWrite 300 words about river crossings.'}],'max_tokens':1500,'reasoning_effort':'low','temperature':0}).encode();r=json.loads(urllib.request.urlopen(urllib.request.Request('http://127.0.0.1:9300/v1/chat/completions',b,{'Content-Type':'application/json'}),timeout=900).read());t=r['timings'];print(t['prompt_n'],round(t['prompt_per_second']),t['predicted_n'],round(t['predicted_per_second'],1))"
foreach ($pl in 'cpu4', 'cpu5') {
  $env:PECERA_PLACE = $pl
  $p = Start-Process cmd -ArgumentList '/c', 'C:\Llama\pecera-engine\pecera\run.bat 9300 > C:\Llama\tbench\place.log 2>&1' -WindowStyle Hidden -PassThru
  foreach ($i in 1..80) { try { if ((Invoke-WebRequest -UseBasicParsing -TimeoutSec 3 http://127.0.0.1:9300/health).StatusCode -eq 200) { break } } catch {}; Start-Sleep 3 }
  "$pl idle_free $(nvidia-smi --query-gpu=memory.free --format=csv,noheader)" | Add-Content $out
  foreach ($n in 0, 120000) { "$pl prompt_chars=$n $(python -X utf8 -c $req $n)" | Add-Content $out }
  "$pl after_free $(nvidia-smi --query-gpu=memory.free --format=csv,noheader)" | Add-Content $out
  Get-Process llama-server -EA SilentlyContinue | Stop-Process -Force; Start-Sleep 5
}
Remove-Item Env:PECERA_PLACE
'DONE' | Add-Content $out
