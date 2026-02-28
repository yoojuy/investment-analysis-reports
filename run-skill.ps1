<#
.SYNOPSIS
    Trading Skills PowerShell Launcher
.EXAMPLE
    .\run-skill.ps1 -Skill technical-analyst -Param NVDA
    .\run-skill.ps1 -Skill us-stock-analysis -Param "TSLA" -Action "analyze"
    .\run-skill.ps1 -Skill theme-detector 우주산업 테마 관련 유망주를 찾아줘
    .\run-skill.ps1 -Skill canslim-screener CAN SLIM 기준으로 스크리닝해줘
    .\run-skill.ps1 -List
    .\run-skill.ps1 -List -Market KR
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [Parameter(Position = 0)]
    [string]$Skill,
    [string]$Param,
    [string]$Action,
    [ValidateSet('US', 'KR', 'ALL')]
    [string]$Market = 'ALL',
    [switch]$List,
    [switch]$CopyOnly,
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$RemainingArgs
)

$SkillBase = Join-Path $PSScriptRoot "claude-trading-skills\skills"
$RegistryPath = Join-Path $PSScriptRoot "skills-registry.json"

# Load skill registry
if (-not (Test-Path $RegistryPath)) {
    Write-Host "  ERROR: skills-registry.json not found at $RegistryPath" -ForegroundColor Red
    exit 1
}
$Skills = Get-Content $RegistryPath -Raw -Encoding UTF8 | ConvertFrom-Json

# If remaining args exist and no -Action, combine them as the action
if ($RemainingArgs -and (-not $Action)) {
    $Action = $RemainingArgs -join ' '
}

# ── Korean stock examples ──
$KR_EXAMPLES = @"

  Korean Stock Format: name(code) e.g. samsung(005930)
  Popular KR Tickers:
    005930  Samsung Electronics
    000660  SK Hynix
    005380  Hyundai Motor
    207940  Samsung Biologics
    035420  NAVER
    035720  Kakao
    006400  Samsung SDI
    373220  LG Energy Solution
"@

# ── List skills ──
if ($List) {
    Write-Host ""
    Write-Host "  Trading Skills (Total: 38)" -ForegroundColor Cyan
    Write-Host ("  " + ("-" * 58)) -ForegroundColor DarkGray
    $Skills.PSObject.Properties | Sort-Object Name | ForEach-Object {
        $id = $_.Name.PadRight(40)
        Write-Host "  $id" -ForegroundColor Yellow -NoNewline
        Write-Host "$($_.Value.name)" -ForegroundColor White
    }
    Write-Host ""
    Write-Host '  Usage:' -ForegroundColor Green
    Write-Host '    .\run-skill.ps1 -Skill "skill-id" -Param "TICKER" -Action "request"' -ForegroundColor Gray
    Write-Host '    .\run-skill.ps1 -Skill "skill-id" free text action here' -ForegroundColor Gray
    Write-Host ""
    Write-Host '  US Stock:  .\run-skill.ps1 -Skill us-stock-analysis -Param NVDA' -ForegroundColor Cyan
    Write-Host '  KR Stock:  .\run-skill.ps1 -Skill us-stock-analysis -Param "SK hynix(000660)"' -ForegroundColor Cyan
    if ($Market -eq 'KR' -or $Market -eq 'ALL') {
        Write-Host $KR_EXAMPLES -ForegroundColor DarkCyan
    }
    Write-Host ""
    exit 0
}

# ── Validate ──
if (-not $Skill) {
    Write-Host '  ERROR: -Skill parameter required.' -ForegroundColor Red
    Write-Host '  Example (US): .\run-skill.ps1 -Skill technical-analyst -Param NVDA' -ForegroundColor Yellow
    Write-Host '  Example (KR): .\run-skill.ps1 -Skill technical-analyst -Param "SK hynix(000660)"' -ForegroundColor Yellow
    Write-Host '  Free text:   .\run-skill.ps1 -Skill theme-detector AI theme analysis' -ForegroundColor Yellow
    Write-Host '  List:        .\run-skill.ps1 -List' -ForegroundColor Yellow
    exit 1
}

$skillData = $Skills.PSObject.Properties[$Skill]
if (-not $skillData) {
    Write-Host "  ERROR: Unknown skill: $Skill" -ForegroundColor Red
    Write-Host '  Run: .\run-skill.ps1 -List' -ForegroundColor Yellow
    exit 1
}

$skillPath = Join-Path $SkillBase $Skill
if (-not (Test-Path $skillPath)) {
    Write-Host "  ERROR: Skill path not found - $skillPath" -ForegroundColor Red
    exit 1
}

# ── Build prompt ──
$info = $skillData.Value
$prompt = "@[$skillPath]"
if ($Param) { $prompt += " `"$Param`"" }
if ($Action) {
    $prompt += " $Action"
}
elseif (-not $Param) {
    $prompt += " $($info.prompt)"
}

# ── Output ──
Write-Host ""
Write-Host "  Trading Skill Launcher" -ForegroundColor Cyan
Write-Host ("  " + ("-" * 50)) -ForegroundColor DarkGray
Write-Host "  Skill:  " -NoNewline -ForegroundColor Gray
Write-Host "$($info.name) ($Skill)" -ForegroundColor Yellow
if ($Param) {
    Write-Host "  Param:  " -NoNewline -ForegroundColor Gray
    Write-Host $Param -ForegroundColor Green
}
if ($Action) {
    Write-Host "  Action: " -NoNewline -ForegroundColor Gray
    Write-Host $Action -ForegroundColor Green
}
Write-Host ("  " + ("-" * 50)) -ForegroundColor DarkGray

# Copy to clipboard
Set-Clipboard -Value $prompt
Write-Host ""
Write-Host "  >> Copied to clipboard!" -ForegroundColor Green
Write-Host "  $prompt" -ForegroundColor Cyan
Write-Host ""

if ($CopyOnly) {
    Write-Host "  Paste into CLI (Gemini/Claude) with Ctrl+V" -ForegroundColor Yellow
    exit 0
}

# Try CLI: gemini first, then claude
$cliCmd = Get-Command gemini -ErrorAction SilentlyContinue
$cliName = 'gemini'
if (-not $cliCmd) {
    $cliCmd = Get-Command claude -ErrorAction SilentlyContinue
    $cliName = 'claude'
}

if ($cliCmd) {
    Write-Host "  Running via $cliName CLI..." -ForegroundColor Cyan
    Write-Host ("  " + ("-" * 50)) -ForegroundColor DarkGray
    & $cliName "$prompt"
}
else {
    Write-Host "  Paste into CLI (Gemini/Claude) with Ctrl+V" -ForegroundColor Yellow
    Write-Host "  Install: npm i -g @anthropic-ai/claude-cli  OR  npm i -g @anthropic-ai/gemini" -ForegroundColor DarkGray
    Write-Host ""
}
