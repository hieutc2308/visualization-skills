<#
.SYNOPSIS
Validates a TMDL candidate against a baseline and a plan of allowed visibility,
folder, measure-move, and exact DAX-normalization changes.

.DESCRIPTION
The validator is model-agnostic: object identities come from PlanPath rather
than hard-coded table or field names. It normalizes the transient local Desktop
database identifier and exact model annotations explicitly permitted in the
plan. It fails closed on every delta not identified exactly in that plan.

PlanPath JSON properties:
  columnHides: [{ tableName, name }]
  measureHides: [{ tableName, name }]
  calculatedColumnFolderUpdates:
    [{ tableName, name, priorDisplayFolder, displayFolder }]
  permittedModelAnnotations: [{ key, value }]
  measureMoves:
    [{ sourceTable, destinationTable, name, lineageTag,
       priorDisplayFolder, displayFolder }]
  daxNormalizations:
    [{ tableName, objectKind, name, property, before, after }]
#>

param(
    [Parameter(Mandatory = $true)]
    [string]$Baseline,

    [Parameter(Mandatory = $true)]
    [string]$Candidate,

    [Parameter(Mandatory = $true)]
    [string]$PlanPath
)

$ErrorActionPreference = 'Stop'
$plan = [IO.File]::ReadAllText($PlanPath, [Text.Encoding]::UTF8) | ConvertFrom-Json

function Get-PlanItems {
    param($Plan, [string]$Name)
    $property = $Plan.PSObject.Properties[$Name]
    if (-not $property -or $null -eq $property.Value) { return @() }
    return @($property.Value)
}

function Get-TmdlBlocks {
    param([string]$Path)

    $text = ([IO.File]::ReadAllText($Path, [Text.Encoding]::UTF8)) -replace "\r\n", "`n" -replace "\r", "`n"
    $lines = $text -split "`n"
    $starts = New-Object System.Collections.Generic.List[object]
    for ($index = 0; $index -lt $lines.Count; $index++) {
        if ($lines[$index] -match "^\t(measure|column|partition|hierarchy)\s+(.+?)(?:\s+=.*)?$") {
            $rawName = $Matches[2].Trim()
            if ($rawName.StartsWith("'") -and $rawName.EndsWith("'")) {
                $rawName = $rawName.Substring(1, $rawName.Length - 2).Replace("''", "'")
            }
            $startIndex = $index
            while ($startIndex -gt 0 -and $lines[$startIndex - 1] -match "^\t///") {
                $startIndex--
            }
            $starts.Add([PSCustomObject]@{
                Index = $startIndex
                Kind = $Matches[1]
                Name = $rawName
            }) | Out-Null
        }
    }

    $result = [ordered]@{}
    $first = if ($starts.Count) { $starts[0].Index } else { $lines.Count }
    $preambleEnd = $first - 1
    $result['__preamble'] = if ($preambleEnd -ge 0) {
        $lines[0..$preambleEnd] -join "`n"
    } else {
        ''
    }
    for ($itemIndex = 0; $itemIndex -lt $starts.Count; $itemIndex++) {
        $start = $starts[$itemIndex].Index
        $end = if ($itemIndex + 1 -lt $starts.Count) {
            $starts[$itemIndex + 1].Index - 1
        } else {
            $lines.Count - 1
        }
        $key = "$($starts[$itemIndex].Kind)|$($starts[$itemIndex].Name)"
        if ($result.Contains($key)) { throw "Duplicate TMDL object key '$key' in '$Path'." }
        $result[$key] = $lines[$start..$end] -join "`n"
    }
    return $result
}

function Remove-ExactPropertyLine {
    param(
        [string]$Block,
        [string]$Line,
        [string]$ObjectKey,
        [System.Collections.Generic.List[string]]$Errors
    )

    $pattern = "(?m)^" + [regex]::Escape($Line) + "\n?"
    $matches = [regex]::Matches($Block, $pattern)
    if ($matches.Count -ne 1) {
        $Errors.Add("Expected exactly one '$($Line.Trim())' property in $ObjectKey; found $($matches.Count).") | Out-Null
        return $Block
    }
    return [regex]::Replace($Block, $pattern, '', 1)
}

function Replace-ExactOnce {
    param(
        [string]$Text,
        [string]$Before,
        [string]$After,
        [string]$ObjectKey,
        [System.Collections.Generic.List[string]]$Errors
    )
    if ([string]::IsNullOrEmpty($Before) -or $null -eq $After) {
        $Errors.Add("Exact before/after text is required for DAX normalization in $ObjectKey.") | Out-Null
        return $Text
    }
    $matches = [regex]::Matches($Text, [regex]::Escape($Before))
    if ($matches.Count -ne 1) {
        $Errors.Add("Expected exact DAX text once in $ObjectKey; found $($matches.Count).") | Out-Null
        return $Text
    }
    return [regex]::Replace(
        $Text,
        [regex]::Escape($Before),
        [Text.RegularExpressions.MatchEvaluator]{ param($match) $After },
        1
    )
}

$columnHides = @(Get-PlanItems $plan 'columnHides')
$measureHides = @(Get-PlanItems $plan 'measureHides')
$folderUpdates = @(Get-PlanItems $plan 'calculatedColumnFolderUpdates')
$permittedAnnotations = @(Get-PlanItems $plan 'permittedModelAnnotations')
$measureMoves = @(Get-PlanItems $plan 'measureMoves')
$daxNormalizations = @(Get-PlanItems $plan 'daxNormalizations')
$errors = New-Object System.Collections.Generic.List[string]
$moveBaselineSkip = @{}
$moveCandidateSkip = @{}
$daxByObject = @{}
foreach ($normalization in $daxNormalizations) {
    $kind = if ([string]::IsNullOrWhiteSpace([string]$normalization.objectKind)) { 'measure' } else { [string]$normalization.objectKind }
    $key = "$($normalization.tableName)|$kind|$($normalization.name)"
    if (-not $daxByObject.ContainsKey($key)) {
        $daxByObject[$key] = New-Object 'System.Collections.Generic.List[object]'
    }
    $daxByObject[$key].Add($normalization) | Out-Null
}

$expectedHide = @{}
foreach ($item in @($columnHides)) {
    $expectedHide["$($item.tableName)|column|$($item.name)"] = $item
}
foreach ($item in @($measureHides)) {
    $expectedHide["$($item.tableName)|measure|$($item.name)"] = $item
}
$expectedFolder = @{}
foreach ($item in @($folderUpdates)) {
    $expectedFolder["$($item.tableName)|column|$($item.name)"] = $item
}

$resolvedBaseline = (Resolve-Path -LiteralPath $Baseline).Path
$resolvedCandidate = (Resolve-Path -LiteralPath $Candidate).Path
$baselineTables = (Resolve-Path -LiteralPath (Join-Path $resolvedBaseline 'tables')).Path
$candidateTables = (Resolve-Path -LiteralPath (Join-Path $resolvedCandidate 'tables')).Path
$baselineTableFiles = @(Get-ChildItem -LiteralPath $baselineTables -Filter '*.tmdl' -File)
$candidateTableFiles = @(Get-ChildItem -LiteralPath $candidateTables -Filter '*.tmdl' -File)
$baselineTableNames = @($baselineTableFiles.Name | Sort-Object)
$candidateTableNames = @($candidateTableFiles.Name | Sort-Object)

$expectedCandidateNames = @($baselineTableNames)
if ($plan.createMeasureTable -and -not [string]::IsNullOrWhiteSpace($plan.measureTableName)) {
    $expectedCandidateNames += "$($plan.measureTableName).tmdl"
}
$expectedCandidateNames = @($expectedCandidateNames | Sort-Object)

if (($expectedCandidateNames -join [char]31) -cne ($candidateTableNames -join [char]31)) {
    $errors.Add('The baseline and candidate table-file sets differ.') | Out-Null
}

$baselineBlocksByTable = @{}
$candidateBlocksByTable = @{}
foreach ($baseFile in $baselineTableFiles) {
    $tableName = [IO.Path]::GetFileNameWithoutExtension($baseFile.Name)
    $baselineBlocksByTable[$tableName] = Get-TmdlBlocks $baseFile.FullName
}
foreach ($candFile in $candidateTableFiles) {
    $tableName = [IO.Path]::GetFileNameWithoutExtension($candFile.Name)
    $candidateBlocksByTable[$tableName] = Get-TmdlBlocks $candFile.FullName
}

$validatedMoveCount = 0
$validatedDaxCount = 0
foreach ($move in $measureMoves) {
    $sourceTable = [string]$move.sourceTable
    $destinationTable = [string]$move.destinationTable
    $measureName = [string]$move.name
    $blockKey = "measure|$measureName"
    $sourceMap = $baselineBlocksByTable[$sourceTable]
    $destinationMap = $candidateBlocksByTable[$destinationTable]
    if (-not $sourceMap -or -not $sourceMap.Contains($blockKey)) {
        $errors.Add("Move source measure missing: $sourceTable|$blockKey") | Out-Null
        continue
    }
    if (-not $destinationMap -or -not $destinationMap.Contains($blockKey)) {
        $errors.Add("Move destination measure missing: $destinationTable|$blockKey") | Out-Null
        continue
    }
    if ($candidateBlocksByTable[$sourceTable] -and $candidateBlocksByTable[$sourceTable].Contains($blockKey)) {
        $errors.Add("Moved measure still exists in source table: $sourceTable|$blockKey") | Out-Null
    }
    if ($baselineBlocksByTable[$destinationTable] -and $baselineBlocksByTable[$destinationTable].Contains($blockKey)) {
        $errors.Add("Move destination already contained measure in baseline: $destinationTable|$blockKey") | Out-Null
    }

    $beforeBlock = [string]$sourceMap[$blockKey]
    $afterBlock = [string]$destinationMap[$blockKey]
    $lineageTag = [string]$move.lineageTag
    $lineagePattern = if ([string]::IsNullOrWhiteSpace($lineageTag)) { $null } else { "(?m)^\t\tlineageTag:\s+$([regex]::Escape($lineageTag))\s*$" }
    if (-not $lineagePattern -or $beforeBlock -notmatch $lineagePattern -or $afterBlock -notmatch $lineagePattern) {
        $errors.Add("Missing or changed lineage tag for moved measure: $measureName") | Out-Null
    }

    $newFolder = [string]$move.displayFolder
    $priorFolder = [string]$move.priorDisplayFolder
    if (-not [string]::IsNullOrWhiteSpace($newFolder)) {
        $afterBlock = Remove-ExactPropertyLine -Block $afterBlock -Line "`t`tdisplayFolder: $newFolder" -ObjectKey "$destinationTable|$blockKey" -Errors $errors
    }
    if (-not [string]::IsNullOrWhiteSpace($priorFolder)) {
        $beforeBlock = Remove-ExactPropertyLine -Block $beforeBlock -Line "`t`tdisplayFolder: $priorFolder" -ObjectKey "$sourceTable|$blockKey" -Errors $errors
    } elseif ([regex]::IsMatch($beforeBlock, '(?m)^\t\tdisplayFolder:')) {
        $errors.Add("Move plan says prior display folder is empty but baseline has one: $sourceTable|$blockKey") | Out-Null
    }

    $destinationObjectKey = "$destinationTable|$blockKey"
    if ($daxByObject.ContainsKey($destinationObjectKey)) {
        foreach ($normalization in $daxByObject[$destinationObjectKey]) {
            $afterBlock = Replace-ExactOnce -Text $afterBlock -Before ([string]$normalization.after) -After ([string]$normalization.before) -ObjectKey $destinationObjectKey -Errors $errors
            $validatedDaxCount++
        }
    }
    if ($beforeBlock -cne $afterBlock) {
        $errors.Add("Unexpected metadata delta in moved measure: $measureName") | Out-Null
    }
    $moveBaselineSkip["$sourceTable|$blockKey"] = $true
    $moveCandidateSkip["$destinationTable|$blockKey"] = $true
    $validatedMoveCount++
}

$validatedHideCount = 0
$validatedFolderCount = 0
foreach ($baseFile in $baselineTableFiles) {
    $candidateFile = Join-Path $candidateTables $baseFile.Name
    if (-not (Test-Path -LiteralPath $candidateFile)) {
        $errors.Add("Missing candidate table file: $($baseFile.Name)") | Out-Null
        continue
    }

    $tableName = [IO.Path]::GetFileNameWithoutExtension($baseFile.Name)
    $baselineBlocks = $baselineBlocksByTable[$tableName]
    $candidateBlocks = $candidateBlocksByTable[$tableName]
    $baselineKeys = @($baselineBlocks.Keys | Where-Object { -not $moveBaselineSkip.ContainsKey("$tableName|$_") })
    $candidateKeys = @($candidateBlocks.Keys | Where-Object { -not $moveCandidateSkip.ContainsKey("$tableName|$_") })
    if (($baselineKeys -join [char]31) -cne ($candidateKeys -join [char]31)) {
        $errors.Add("Object sequence changed: $($baseFile.Name)") | Out-Null
        continue
    }

    foreach ($blockKey in $baselineKeys) {
        $baselineBlock = [string]$baselineBlocks[$blockKey]
        $candidateBlock = [string]$candidateBlocks[$blockKey]
        $objectKey = "$tableName|$blockKey"

        # Moving the first/last object can leave serializer-only trailing blank
        # lines in a table preamble. Normalize only that terminal whitespace for
        # tables explicitly named in the move plan.
        if ($blockKey -eq '__preamble' -and @($measureMoves | Where-Object {
            $_.sourceTable -eq $tableName -or $_.destinationTable -eq $tableName
        }).Count -gt 0) {
            $baselineBlock = $baselineBlock.TrimEnd()
            $candidateBlock = $candidateBlock.TrimEnd()
        }

        if ($expectedHide.ContainsKey($objectKey)) {
            if ([regex]::IsMatch($baselineBlock, "(?m)^\t\tisHidden\s*$")) {
                $errors.Add("Hide plan targets an already-hidden baseline object: $objectKey") | Out-Null
            }
            $candidateBlock = Remove-ExactPropertyLine -Block $candidateBlock -Line "`t`tisHidden" -ObjectKey $objectKey -Errors $errors
            $validatedHideCount++
        }

        if ($expectedFolder.ContainsKey($objectKey)) {
            $folderPlan = $expectedFolder[$objectKey]
            $newFolder = if ([string]::IsNullOrWhiteSpace([string]$folderPlan.displayFolder)) {
                '_Calculated Columns'
            } else {
                [string]$folderPlan.displayFolder
            }
            $candidateBlock = Remove-ExactPropertyLine -Block $candidateBlock -Line "`t`tdisplayFolder: $newFolder" -ObjectKey $objectKey -Errors $errors

            $priorFolder = [string]$folderPlan.priorDisplayFolder
            if ([string]::IsNullOrWhiteSpace($priorFolder)) {
                if ([regex]::IsMatch($baselineBlock, "(?m)^\t\tdisplayFolder:")) {
                    $errors.Add("Plan says the prior folder is empty but baseline has one: $objectKey") | Out-Null
                }
            } else {
                $baselineBlock = Remove-ExactPropertyLine -Block $baselineBlock -Line "`t`tdisplayFolder: $priorFolder" -ObjectKey $objectKey -Errors $errors
            }
            $validatedFolderCount++
        }

        if ($daxByObject.ContainsKey($objectKey)) {
            foreach ($normalization in $daxByObject[$objectKey]) {
                $candidateBlock = Replace-ExactOnce -Text $candidateBlock -Before ([string]$normalization.after) -After ([string]$normalization.before) -ObjectKey $objectKey -Errors $errors
                $validatedDaxCount++
            }
        }

        if ($baselineBlock -cne $candidateBlock) {
            $errors.Add("Unexpected TMDL delta: $objectKey") | Out-Null
        }
    }
}

if ($validatedHideCount -ne $expectedHide.Count) {
    $errors.Add("Validated $validatedHideCount of $($expectedHide.Count) planned hides.") | Out-Null
}
if ($validatedFolderCount -ne $expectedFolder.Count) {
    $errors.Add("Validated $validatedFolderCount of $($expectedFolder.Count) planned folder updates.") | Out-Null
}
if ($validatedMoveCount -ne $measureMoves.Count) {
    $errors.Add("Validated $validatedMoveCount of $($measureMoves.Count) planned measure moves.") | Out-Null
}
if ($validatedDaxCount -ne $daxNormalizations.Count) {
    $errors.Add("Validated $validatedDaxCount of $($daxNormalizations.Count) planned DAX normalizations.") | Out-Null
}

$baselineNonTableFiles = @(Get-ChildItem -LiteralPath $resolvedBaseline -File -Recurse | Where-Object {
    $_.DirectoryName -ne $baselineTables
})
$candidateNonTableFiles = @(Get-ChildItem -LiteralPath $resolvedCandidate -File -Recurse | Where-Object {
    $_.DirectoryName -ne $candidateTables
})
$baselineRelativeFiles = @($baselineNonTableFiles | ForEach-Object {
    $_.FullName.Substring($resolvedBaseline.Length + 1)
} | Sort-Object)
$candidateRelativeFiles = @($candidateNonTableFiles | ForEach-Object {
    $_.FullName.Substring($resolvedCandidate.Length + 1)
} | Sort-Object)
if (($baselineRelativeFiles -join [char]31) -cne ($candidateRelativeFiles -join [char]31)) {
    $errors.Add('The baseline and candidate non-table file sets differ.') | Out-Null
}

$validatedAnnotationCount = 0
foreach ($baseFile in $baselineNonTableFiles) {
    $relative = $baseFile.FullName.Substring($resolvedBaseline.Length + 1)
    $candidateFile = Join-Path $resolvedCandidate $relative
    if (-not (Test-Path -LiteralPath $candidateFile)) {
        $errors.Add("Missing candidate file: $relative") | Out-Null
        continue
    }

    $before = ([IO.File]::ReadAllText($baseFile.FullName, [Text.Encoding]::UTF8)) -replace "\r\n", "`n" -replace "\r", "`n"
    $after = ([IO.File]::ReadAllText($candidateFile, [Text.Encoding]::UTF8)) -replace "\r\n", "`n" -replace "\r", "`n"

    if ($relative -eq 'model.tmdl') {
        $linesToRemove = New-Object System.Collections.Generic.List[string]
        if ($plan.createMeasureTable -and -not [string]::IsNullOrWhiteSpace($plan.measureTableName)) {
            $refLine = "ref table $($plan.measureTableName)"
            $candidateCount = @($after.Split("`n") | Where-Object { $_ -ceq $refLine }).Count
            if ($candidateCount -eq 1) {
                $linesToRemove.Add($refLine) | Out-Null
            } else {
                $errors.Add("Expected 'ref table $($plan.measureTableName)' in candidate model.tmdl") | Out-Null
            }
        }
        foreach ($annotation in $permittedAnnotations) {
            if ([string]::IsNullOrWhiteSpace([string]$annotation.key) -or $null -eq $annotation.value) {
                $errors.Add('Each permittedModelAnnotations entry requires exact key and value properties.') | Out-Null
                continue
            }
            $line = "annotation $($annotation.key) = $($annotation.value)"
            $baselineCount = @($before.Split("`n") | Where-Object { $_ -ceq $line }).Count
            $candidateCount = @($after.Split("`n") | Where-Object { $_ -ceq $line }).Count
            if ($baselineCount -eq 0 -and $candidateCount -eq 1) {
                $linesToRemove.Add($line) | Out-Null
                $validatedAnnotationCount++
            } elseif ($baselineCount -eq 1 -and $candidateCount -eq 1) {
                $validatedAnnotationCount++
            } else {
                $errors.Add("Permitted annotation missing, duplicated, or changed: $line") | Out-Null
            }
        }
        $filteredAfterLines = @($after.Split("`n") | Where-Object { -not $linesToRemove.Contains($_) })
        $after = ($filteredAfterLines -join "`n") -replace "(?m)^\s*`n(?:\s*`n)+", "`n"
        $before = $before -replace "(?m)^\s*`n(?:\s*`n)+", "`n"
    }

    if ($relative -eq 'database.tmdl') {
        $before = [regex]::Replace($before, '(?m)^database [0-9a-f-]+$', 'database <local-instance-id>', 1)
        $after = [regex]::Replace($after, '(?m)^database [0-9a-f-]+$', 'database <local-instance-id>', 1)
    }

    if ($before.Trim() -cne $after.Trim()) {
        $errors.Add("Unexpected non-table TMDL delta: $relative") | Out-Null
    }
}

$result = [PSCustomObject]@{
    success = ($errors.Count -eq 0)
    expectedHideCount = $expectedHide.Count
    validatedHideCount = $validatedHideCount
    expectedFolderCount = $expectedFolder.Count
    validatedFolderCount = $validatedFolderCount
    expectedPermittedAnnotationCount = $permittedAnnotations.Count
    validatedPermittedAnnotationCount = $validatedAnnotationCount
    expectedMeasureMoveCount = $measureMoves.Count
    validatedMeasureMoveCount = $validatedMoveCount
    expectedDaxNormalizationCount = $daxNormalizations.Count
    validatedDaxNormalizationCount = $validatedDaxCount
    errorCount = $errors.Count
    errors = @($errors)
}
$result | ConvertTo-Json -Depth 5
if ($errors.Count -gt 0) { exit 1 }
