$repositoryRoot = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSCommandPath))
$skillsRoot = Join-Path $repositoryRoot 'skills'
$readmePath = Join-Path $repositoryRoot 'README.md'
$metaSkillPath = Join-Path $skillsRoot 'pbip-visualization-skill-creator\SKILL.md'
$problems = [System.Collections.Generic.List[string]]::new()

if (-not (Test-Path -LiteralPath $readmePath)) {
    $problems.Add('README.md is missing.')
}

if (-not (Test-Path -LiteralPath $metaSkillPath)) {
    $problems.Add('The visualization skill-creator meta-skill is missing.')
}

if ((Test-Path -LiteralPath $skillsRoot -PathType Container) -and (Test-Path -LiteralPath $readmePath)) {
    $readme = Get-Content -LiteralPath $readmePath -Raw
    Get-ChildItem -LiteralPath $skillsRoot -Directory | ForEach-Object {
        $skillFile = Join-Path $_.FullName 'SKILL.md'
        if (-not (Test-Path -LiteralPath $skillFile)) {
            $problems.Add("skills/$($_.Name) does not contain SKILL.md.")
        }
        elseif (($readme -notmatch [regex]::Escape("skills/$($_.Name)")) -and
                ($readme -notmatch [regex]::Escape("skills\\$($_.Name)"))) {
            $problems.Add("README.md does not index skills/$($_.Name).")
        }
    }
}

if ($problems.Count -gt 0) {
    @{
        continue      = $false
        stopReason    = "Skill maintenance is incomplete: $($problems -join ' ')"
        systemMessage = 'Update the README skill index and keep the visualization skill-creator meta-skill available before ending the turn.'
    } | ConvertTo-Json -Depth 5 -Compress
}
