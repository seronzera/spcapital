# Sincroniza os recursos do repositório → servidor local → servidor de teste (cópia real) e liga o servidor de teste.
# Atalho de pasta (junção) não serve: o Node do FiveM recusa ler fora da pasta e a ponte do bot não carrega.
$repo='C:\SPCapital\repo\sp-capital-rp\game\resources'; $base='C:\SPCapital\server\data\resources'; $teste='C:\SPCapital\server\data-teste\resources'
foreach($d in Get-ChildItem -LiteralPath $base -Directory | Where-Object Name -like '`[spc-*'){
  foreach($r in Get-ChildItem -LiteralPath $d.FullName -Directory){
    $o=Join-Path $repo "$($d.Name)\$($r.Name)"
    if(Test-Path -LiteralPath $o){ robocopy $o $r.FullName /E /XD node_modules shots fila __pycache__ /NFL /NDL /NJH /NJS /NP | Out-Null }
  }
}
$item=Get-Item -LiteralPath $teste -ErrorAction SilentlyContinue
if($item -and $item.LinkType -eq 'Junction'){ $item.Delete() }          # remove só o atalho, nunca o conteúdo
robocopy $base $teste /MIR /XJ /XD fila shots /NFL /NDL /NJH /NJS /NP | Out-Null
New-Item -ItemType Directory -Force -Path "$teste\[spc-dev]\spc_autotest\fila" | Out-Null
Set-Location C:\SPCapital\server\data-teste
& C:\SPCapital\server\artifacts-enhanced\cfx-server.exe +exec server.cfg *> C:\SPCapital\server\teste.log
