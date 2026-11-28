# ISTA-DASLab GSQ-RCO IQ3_S against mixC on the current build: KLD vs the Q8_0 reference, then speed and VRAM
# at 128k with the expert placement given in -Places (comma list of -ot block patterns). Output: pecera\results\gsq-test.log
param([string]$Places = '20|21|22|23')
$ProgressPreference = 'SilentlyContinue'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot); $res = "$root\pecera\results"; $log = "$res\gsq-test.log"
$bf = 'C:\Llama\inkling-fast\bf16'; $m = 'C:\Llama\inkling-fast\models\gsq\Inkling-2-Mini-GSQ-RCO-IQ3_S.gguf'
$ppl = "$root\build\bin\llama-perplexity.exe"; $srv = "$root\build\bin\llama-server.exe"
function L($x) { "$(Get-Date -Format T) $x" | Add-Content $log -Encoding ascii }
"started $(Get-Date -Format s)" | Set-Content $log -Encoding ascii
Get-Process llama-server -EA SilentlyContinue | Stop-Process -Force; Start-Sleep 5
$pp = @('-m', "`"$m`"", '-f', "`"$bf\wiki.test.raw`"", '-c', '512', '-b', '512', '--chunks', '50', '-ngl', '99', '-fa', 'on', '-t', '16',
  '-ot', '"blk\.(20|21|22|23)\.ffn_.*_exps=CPU"', '--kl-divergence-base', "`"$bf\q8.kld`"", '--kl-divergence')
$p = Start-Process -FilePath $ppl -ArgumentList $pp -WindowStyle Hidden -PassThru -Wait -RedirectStandardError "$res\gsq-kld.err.log" -RedirectStandardOutput "$res\gsq-kld.out.log"
L "kld exit $($p.ExitCode)"
Get-Content "$res\gsq-kld.out.log", "$res\gsq-kld.err.log" -EA SilentlyContinue | Select-String -Pattern 'Mean\s+KLD|Same top p|99\.0%\s+KLD|error|failed' | Select-Object -First 6 | ForEach-Object { L "kld | $($_.Line.Trim())" }
foreach ($pl in ($Places -split ',')) {
  $tag = "gsq-speed-$($pl.Replace('|','-'))"
  Start-Process powershell -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "$root\pecera\bench.ps1", '-Exe', $srv, '-Tag', $tag, '-Model', $m, '-Ctx', '131072', '-Ot', "blk\.($pl)\.ffn_.*_exps=CPU" -WindowStyle Hidden -Wait
  Get-Content "$res\$tag.txt" -EA SilentlyContinue | Where-Object { $_ -match '^(up=|greedy run 3|chat run|gpu_after)' } | ForEach-Object { L "$pl | $_" }
}
'DONE' | Add-Content $log -Encoding ascii
