<#
.SYNOPSIS
Parses an embedded Power BI report definition and combines it with MCP-exported
semantic-model metadata to classify field usage conservatively. When a TMDL
snapshot is present, it also resolves field-parameter NAMEOF() targets and
builds a table-level usage summary for every visible table.

.DESCRIPTION
The process directory (AuditDir/work/baseline by default) must already contain
tables.csv, columns.csv, measures.csv, relationships.csv, and lineage-edges.csv. The script
never changes the PBIX or semantic model. It keeps user-facing outputs in AuditDir
and process-only artifacts in the process directory. Any unresolved report
reference or parse error causes otherwise unused objects to be classified as
Uncertain and safeToMutate to be false.
#>

param(
    [Parameter(Mandatory = $true)]
    [string]$PbixPath,

    [Parameter(Mandatory = $true)]
    [string]$AuditDir,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$MeasureTableName,

    [string]$WorkDir,

    [ValidateSet('KeepVisible', 'Hide')]
    [string]$UnusedMeasurePolicy = 'KeepVisible'
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Get-ColumnValue {
    param($Row, [string]$Name)
    $direct = $Row.PSObject.Properties["[$Name]"]
    if ($direct) { return $direct.Value }
    $target = ($Name -replace '[^A-Za-z0-9]', '').ToLowerInvariant()
    foreach ($property in $Row.PSObject.Properties) {
        $candidate = ($property.Name.Trim('[', ']') -replace '[^A-Za-z0-9]', '').ToLowerInvariant()
        if ($candidate -eq $target) { return $property.Value }
    }
    return $null
}

function Get-ModelColumnName {
    param($Row)
    $name = [string](Get-ColumnValue $Row 'Name')
    if (-not $name) { $name = [string](Get-ColumnValue $Row 'ExplicitName') }
    if (-not $name) { $name = [string](Get-ColumnValue $Row 'InferredName') }
    return $name
}

function ConvertTo-MarkdownCell {
    param([string]$Value)
    if ([string]::IsNullOrWhiteSpace($Value)) { return '' }
    return ($Value -replace '\|', '\|' -replace "`r?`n", '<br>')
}

function Walk-AliasMap {
    param($Node, [hashtable]$AliasMap)

    if ($null -eq $Node) { return }
    if ($Node -is [System.Management.Automation.PSCustomObject]) {
        if ($Node.PSObject.Properties['Entity'] -and $Node.PSObject.Properties['Name']) {
            $AliasMap[[string]$Node.Name] = [string]$Node.Entity
        }
        foreach ($property in $Node.PSObject.Properties) {
            Walk-AliasMap -Node $property.Value -AliasMap $AliasMap
        }
        return
    }
    if ($Node -is [System.Collections.IEnumerable] -and $Node -isnot [string]) {
        foreach ($item in $Node) {
            Walk-AliasMap -Node $item -AliasMap $AliasMap
        }
    }
}

function Walk-FieldReferences {
    param(
        $Node,
        [hashtable]$AliasMap,
        [System.Collections.Generic.List[object]]$References,
        [System.Collections.Generic.List[object]]$Unresolved,
        [string]$Page,
        [string]$Visual,
        [string]$Location,
        [string]$Path,
        [string]$KindHint
    )

    if ($null -eq $Node) { return }
    if ($Node -is [System.Management.Automation.PSCustomObject]) {
        if ($Node.PSObject.Properties['Property'] -and $Node.PSObject.Properties['Expression']) {
            $source = $Node.Expression.SourceRef.Source
            $directEntity = $Node.Expression.SourceRef.Entity
            if ($source -or $directEntity) {
                $table = if ($directEntity) { [string]$directEntity } else { $AliasMap[[string]$source] }
                $usageType = if ($Location -match 'Filters$') {
                    'Filter'
                } elseif ($Location -eq 'DataTransforms' -or $Path -match '(^|\.)objects(\.|$)' -or $Path -match 'conditional|format') {
                    'Formatting expression'
                } elseif ($Path -match 'prototypeQuery|query|projections|Select') {
                    'Visual binding'
                } else {
                    'Visual configuration'
                }
                $record = [PSCustomObject]@{
                    Page = $Page
                    Visual = $Visual
                    Location = $Location
                    UsageType = $usageType
                    KindHint = $KindHint
                    Table = $table
                    Field = [string]$Node.Property
                    Path = $Path
                    SourceAlias = if ($source) { [string]$source } else { '(direct entity)' }
                }
                if ($table) {
                    $References.Add($record) | Out-Null
                } else {
                    $Unresolved.Add($record) | Out-Null
                }
            }
        }

        foreach ($property in $Node.PSObject.Properties) {
            $childPath = if ($Path) { "$Path.$($property.Name)" } else { $property.Name }
            $childHint = if ($property.Name -in @('Column', 'Measure', 'HierarchyLevel', 'Aggregation')) {
                $property.Name
            } else {
                $KindHint
            }
            Walk-FieldReferences -Node $property.Value -AliasMap $AliasMap -References $References -Unresolved $Unresolved -Page $Page -Visual $Visual -Location $Location -Path $childPath -KindHint $childHint
        }
        return
    }

    if ($Node -is [System.Collections.IEnumerable] -and $Node -isnot [string]) {
        $index = 0
        foreach ($item in $Node) {
            Walk-FieldReferences -Node $item -AliasMap $AliasMap -References $References -Unresolved $Unresolved -Page $Page -Visual $Visual -Location $Location -Path "$Path[$index]" -KindHint $KindHint
            $index++
        }
    }
}

function Add-JsonPart {
    param(
        $Raw,
        [System.Collections.Generic.List[object]]$References,
        [System.Collections.Generic.List[object]]$Unresolved,
        [System.Collections.Generic.List[object]]$ParseErrors,
        [string]$Page,
        [string]$Visual,
        [string]$Location
    )

    if ($null -eq $Raw -or [string]::IsNullOrWhiteSpace([string]$Raw)) { return }
    try {
        $object = if ($Raw -is [string]) { $Raw | ConvertFrom-Json } else { $Raw }
    } catch {
        $ParseErrors.Add([PSCustomObject]@{
            Page = $Page
            Visual = $Visual
            Location = $Location
            Error = $_.Exception.Message
        }) | Out-Null
        return
    }

    $aliasMap = @{}
    Walk-AliasMap -Node $object -AliasMap $aliasMap
    Walk-FieldReferences -Node $object -AliasMap $aliasMap -References $References -Unresolved $Unresolved -Page $Page -Visual $Visual -Location $Location -Path '' -KindHint ''
}

$resolvedPbix = (Resolve-Path -LiteralPath $PbixPath).Path
$resolvedAuditDir = (Resolve-Path -LiteralPath $AuditDir).Path
if ([string]::IsNullOrWhiteSpace($WorkDir)) {
    $WorkDir = Join-Path $resolvedAuditDir 'work\baseline'
}
New-Item -ItemType Directory -Path $WorkDir -Force | Out-Null
$resolvedWorkDir = (Resolve-Path -LiteralPath $WorkDir).Path
$baselineWorkDir = [IO.Path]::GetFullPath((Join-Path $resolvedAuditDir 'work\baseline'))
$finalWorkDir = [IO.Path]::GetFullPath((Join-Path $resolvedAuditDir 'work\final'))
$runPhase = if ($resolvedWorkDir.Equals($baselineWorkDir, [StringComparison]::OrdinalIgnoreCase)) {
    'baseline'
} elseif ($resolvedWorkDir.Equals($finalWorkDir, [StringComparison]::OrdinalIgnoreCase)) {
    'final'
} else {
    'custom'
}

function Read-ZipEntryText {
    param([System.IO.Compression.ZipArchiveEntry]$Entry, [Text.Encoding]$Encoding)
    $stream = $Entry.Open()
    try {
        $reader = New-Object System.IO.StreamReader($stream, $Encoding)
        try { return $reader.ReadToEnd().Trim([char]0xFEFF) } finally { $reader.Dispose() }
    } finally {
        $stream.Dispose()
    }
}

$references = New-Object 'System.Collections.Generic.List[object]'
$unresolved = New-Object 'System.Collections.Generic.List[object]'
$parseErrors = New-Object 'System.Collections.Generic.List[object]'
$visualCount = 0
$bookmarkCount = 0
$drillthroughCount = 0
$pageCount = 0

$archive = [System.IO.Compression.ZipFile]::OpenRead($resolvedPbix)
try {
    $layoutEntry = $archive.GetEntry('Report/Layout')
    if ($layoutEntry) {
        $layoutText = Read-ZipEntryText -Entry $layoutEntry -Encoding ([Text.Encoding]::Unicode)
        $layout = $layoutText | ConvertFrom-Json
        [IO.File]::WriteAllText((Join-Path $resolvedWorkDir 'report-layout-baseline.json'), $layoutText, (New-Object Text.UTF8Encoding($false)))

        Add-JsonPart -Raw $layout.filters -References $references -Unresolved $unresolved -ParseErrors $parseErrors -Page '(report)' -Visual '(report)' -Location 'ReportFilters'
        Add-JsonPart -Raw $layout.config -References $references -Unresolved $unresolved -ParseErrors $parseErrors -Page '(report)' -Visual '(report)' -Location 'ReportConfig'

        $pageCount = @($layout.sections).Count
        $bookmarkCount = ([regex]::Matches([string]$layout.config, 'bookmark', 'IgnoreCase')).Count
        foreach ($section in @($layout.sections)) {
            Add-JsonPart -Raw $section.filters -References $references -Unresolved $unresolved -ParseErrors $parseErrors -Page $section.displayName -Visual '(page)' -Location 'PageFilters'
            Add-JsonPart -Raw $section.config -References $references -Unresolved $unresolved -ParseErrors $parseErrors -Page $section.displayName -Visual '(page)' -Location 'PageConfig'
            if ([string]$section.filters -match 'Drillthrough') { $drillthroughCount++ }

            foreach ($container in @($section.visualContainers)) {
                $visualCount++
                try {
                    $visualConfig = $container.config | ConvertFrom-Json
                    $visualType = [string]$visualConfig.singleVisual.visualType
                    if (-not $visualType) { $visualType = '(group/other)' }
                    $visualName = [string]$visualConfig.name
                } catch {
                    $visualType = '(unparsed)'
                    $visualName = '(unparsed)'
                }
                $visualLabel = "$visualType/$visualName"
                Add-JsonPart -Raw $container.query -References $references -Unresolved $unresolved -ParseErrors $parseErrors -Page $section.displayName -Visual $visualLabel -Location 'Query'
                Add-JsonPart -Raw $container.filters -References $references -Unresolved $unresolved -ParseErrors $parseErrors -Page $section.displayName -Visual $visualLabel -Location 'VisualFilters'
                Add-JsonPart -Raw $container.config -References $references -Unresolved $unresolved -ParseErrors $parseErrors -Page $section.displayName -Visual $visualLabel -Location 'Config'
                Add-JsonPart -Raw $container.dataTransforms -References $references -Unresolved $unresolved -ParseErrors $parseErrors -Page $section.displayName -Visual $visualLabel -Location 'DataTransforms'
            }
        }
    } else {
        $definitionEntries = @($archive.Entries | Where-Object FullName -like 'Report/definition/*.json')
        if ($definitionEntries.Count -eq 0) { throw 'Neither legacy Report/Layout nor PBIR report definitions were found.' }
        $definitionDir = Join-Path $resolvedWorkDir 'report-definition-baseline'
        New-Item -ItemType Directory -Path $definitionDir -Force | Out-Null
        $pageNames = @{}
        foreach ($entry in $definitionEntries | Where-Object FullName -match '/pages/[^/]+/page\.json$') {
            $text = Read-ZipEntryText -Entry $entry -Encoding ([Text.Encoding]::UTF8)
            $page = $text | ConvertFrom-Json
            $pageNames[[string]$page.name] = [string]$page.displayName
            $pageCount++
            if ([string]$page.pageBinding.type -eq 'Drillthrough') { $drillthroughCount++ }
            Add-JsonPart -Raw $page -References $references -Unresolved $unresolved -ParseErrors $parseErrors -Page $page.displayName -Visual '(page)' -Location 'PageDefinition'
        }
        foreach ($entry in $definitionEntries) {
            $text = Read-ZipEntryText -Entry $entry -Encoding ([Text.Encoding]::UTF8)
            $relative = $entry.FullName.Substring('Report/definition/'.Length).Replace('/', [IO.Path]::DirectorySeparatorChar)
            $destination = Join-Path $definitionDir $relative
            New-Item -ItemType Directory -Path (Split-Path $destination) -Force | Out-Null
            [IO.File]::WriteAllText($destination, $text, (New-Object Text.UTF8Encoding($false)))

            if ($entry.FullName -match '/pages/([^/]+)/visuals/([^/]+)/visual\.json$') {
                $visualCount++
                $pageName = $pageNames[$Matches[1]]
                $visual = $text | ConvertFrom-Json
                $visualType = [string]$visual.visual.visualType
                if (-not $visualType) { $visualType = '(group/other)' }
                Add-JsonPart -Raw $visual -References $references -Unresolved $unresolved -ParseErrors $parseErrors -Page $pageName -Visual "$visualType/$($visual.name)" -Location 'VisualDefinition'
            } elseif ($entry.FullName -match '/bookmarks/[^/]+\.bookmark\.json$') {
                $bookmarkCount++
                Add-JsonPart -Raw ($text | ConvertFrom-Json) -References $references -Unresolved $unresolved -ParseErrors $parseErrors -Page '(bookmark)' -Visual $entry.Name -Location 'BookmarkDefinition'
            } elseif ($entry.FullName -eq 'Report/definition/report.json') {
                Add-JsonPart -Raw ($text | ConvertFrom-Json) -References $references -Unresolved $unresolved -ParseErrors $parseErrors -Page '(report)' -Visual '(report)' -Location 'ReportDefinition'
            }
        }
    }
} finally {
    $archive.Dispose()
}

$references | Sort-Object Page, Visual, UsageType, Table, Field, Path -Unique | Export-Csv -LiteralPath (Join-Path $resolvedWorkDir 'report-usage.csv') -NoTypeInformation -Encoding UTF8
$unresolved | Export-Csv -LiteralPath (Join-Path $resolvedWorkDir 'report-unresolved.csv') -NoTypeInformation -Encoding UTF8
$parseErrors | Export-Csv -LiteralPath (Join-Path $resolvedWorkDir 'report-parse-errors.csv') -NoTypeInformation -Encoding UTF8

$tables = Import-Csv -LiteralPath (Join-Path $resolvedWorkDir 'tables.csv') -Encoding UTF8
$columns = Import-Csv -LiteralPath (Join-Path $resolvedWorkDir 'columns.csv') -Encoding UTF8
$measures = Import-Csv -LiteralPath (Join-Path $resolvedWorkDir 'measures.csv') -Encoding UTF8
$edges = Import-Csv -LiteralPath (Join-Path $resolvedWorkDir 'lineage-edges.csv') -Encoding UTF8
$relationships = Import-Csv -LiteralPath (Join-Path $resolvedWorkDir 'relationships.csv') -Encoding UTF8

$tableById = @{}
foreach ($table in $tables) {
    $tableById[[string](Get-ColumnValue $table 'ID')] = [string](Get-ColumnValue $table 'Name')
}
$columnById = @{}
foreach ($column in $columns) {
    $columnById[[string](Get-ColumnValue $column 'ID')] = $column
}

# INFO.CALCDEPENDENCY() does not consistently expose field-parameter NAMEOF()
# targets. Parse the captured TMDL directly so those indirect consumers cannot
# be misclassified as unused. Treat every column in a detected parameter table
# as a protected bundle because the display, field-reference, and order columns
# are jointly required by Power BI.
$fieldParameterKeys = @{}
$fieldParameterTables = @{}
$fieldParameterUsage = New-Object 'System.Collections.Generic.List[object]'
$fieldParameterUnresolved = New-Object 'System.Collections.Generic.List[object]'
$measureTablesByName = @{}
foreach ($measure in $measures) {
    $measureName = [string](Get-ColumnValue $measure 'Name')
    $measureTable = $tableById[[string](Get-ColumnValue $measure 'TableID')]
    if (-not $measureTablesByName.ContainsKey($measureName)) {
        $measureTablesByName[$measureName] = New-Object 'System.Collections.Generic.List[string]'
    }
    $measureTablesByName[$measureName].Add($measureTable) | Out-Null
}

$tmdlTableDir = Join-Path $resolvedWorkDir 'tmdl\tables'
if (Test-Path -LiteralPath $tmdlTableDir) {
    foreach ($tmdlFile in Get-ChildItem -LiteralPath $tmdlTableDir -Filter '*.tmdl' -File) {
        $tmdlText = [IO.File]::ReadAllText($tmdlFile.FullName, [Text.Encoding]::UTF8)
        if ($tmdlText -notmatch '(?m)^\s*extendedProperty\s+ParameterMetadata\s*=') { continue }
        $tableMatch = [regex]::Match($tmdlText, "(?m)^table\s+(?:'(?<quoted>(?:''|[^'])+)'|(?<plain>.+?))\s*$")
        if (-not $tableMatch.Success) {
            $fieldParameterUnresolved.Add([PSCustomObject]@{
                ParameterTable = $tmdlFile.BaseName
                TargetExpression = '(table declaration)'
                Reason = 'Could not resolve field-parameter table name from TMDL.'
            }) | Out-Null
            continue
        }
        $parameterTable = if ($tableMatch.Groups['quoted'].Success) {
            $tableMatch.Groups['quoted'].Value.Replace("''", "'")
        } else {
            $tableMatch.Groups['plain'].Value.Trim()
        }
        $fieldParameterTables[$parameterTable] = $true

        foreach ($column in $columns) {
            $columnTable = $tableById[[string](Get-ColumnValue $column 'TableID')]
            if ($columnTable -eq $parameterTable) {
                $fieldParameterKeys["$columnTable`u001f$(Get-ModelColumnName $column)"] = $true
            }
        }

        $targetMatches = [regex]::Matches(
            $tmdlText,
            "NAMEOF\(\s*(?:(?:'(?<table>(?:''|[^'])+)'\s*)?\[(?<object>(?:[^\]]|\]\])+)\])\s*\)",
            [Text.RegularExpressions.RegexOptions]::IgnoreCase
        )
        foreach ($targetMatch in $targetMatches) {
            $targetObject = $targetMatch.Groups['object'].Value.Replace(']]', ']')
            $targetTable = $null
            $targetType = $null
            if ($targetMatch.Groups['table'].Success) {
                $targetTable = $targetMatch.Groups['table'].Value.Replace("''", "'")
                $targetType = 'Column'
            } elseif ($measureTablesByName.ContainsKey($targetObject) -and $measureTablesByName[$targetObject].Count -eq 1) {
                $targetTable = $measureTablesByName[$targetObject][0]
                $targetType = 'Measure'
            }

            if ($targetTable) {
                $fieldParameterKeys["$targetTable`u001f$targetObject"] = $true
                $fieldParameterUsage.Add([PSCustomObject]@{
                    ParameterTable = $parameterTable
                    TargetType = $targetType
                    TargetTable = $targetTable
                    TargetObject = $targetObject
                    Resolution = 'Resolved'
                }) | Out-Null
            } else {
                $fieldParameterUnresolved.Add([PSCustomObject]@{
                    ParameterTable = $parameterTable
                    TargetExpression = $targetMatch.Value
                    Reason = 'NAMEOF target was missing or ambiguous in the captured inventory.'
                }) | Out-Null
            }
        }
    }
}
$fieldParameterUsage |
    Sort-Object ParameterTable, TargetType, TargetTable, TargetObject -Unique |
    Export-Csv -LiteralPath (Join-Path $resolvedWorkDir 'field-parameter-usage.csv') -NoTypeInformation -Encoding UTF8
$fieldParameterUnresolved |
    Export-Csv -LiteralPath (Join-Path $resolvedWorkDir 'field-parameter-unresolved.csv') -NoTypeInformation -Encoding UTF8

$reportKeys = @{}
foreach ($reference in $references) {
    $reportKeys["$($reference.Table)`u001f$($reference.Field)"] = $true
}

$daxKeys = @{}
$structuralKeys = @{}
foreach ($edge in $edges) {
    $edgeType = [string](Get-ColumnValue $edge 'ObjectType')
    $refTable = [string](Get-ColumnValue $edge 'ReferencedTable')
    $refObject = [string](Get-ColumnValue $edge 'ReferencedObject')
    if ($refTable -and $refObject) {
        if ($edgeType -in @('CALC_COLUMN', 'CALC_TABLE', 'MEASURE')) {
            $daxKeys["$refTable`u001f$refObject"] = $true
        } elseif ($edgeType -eq 'HIERARCHY') {
            $structuralKeys["$refTable`u001f$refObject"] = $true
        }
    }
}
foreach ($key in $fieldParameterKeys.Keys) {
    $daxKeys[$key] = $true
}
$relationshipKeys = @{}
foreach ($relationship in $relationships) {
    $relationshipColumns = @()
    foreach ($idName in @('FromColumnID', 'ToColumnID')) {
        $column = $columnById[[string](Get-ColumnValue $relationship $idName)]
        if ($column) {
            $tableName = $tableById[[string](Get-ColumnValue $column 'TableID')]
            $columnName = Get-ModelColumnName $column
            $relationshipColumns += [PSCustomObject]@{ Table = $tableName; Column = $columnName }
        }
    }
    $isAutoDateVariation = @($relationshipColumns | Where-Object Table -like 'LocalDateTable_*').Count -gt 0
    foreach ($item in $relationshipColumns) {
        $key = "$($item.Table)`u001f$($item.Column)"
        $relationshipKeys[$key] = $true
        if ($isAutoDateVariation) { $structuralKeys[$key] = $true }
    }
}
foreach ($column in $columns) {
    $sortId = [string](Get-ColumnValue $column 'SortByColumnID')
    if ($sortId) {
        $sortColumn = $columnById[$sortId]
        if ($sortColumn) {
            $tableName = $tableById[[string](Get-ColumnValue $sortColumn 'TableID')]
            $columnName = Get-ModelColumnName $sortColumn
            $structuralKeys["$tableName`u001f$columnName"] = $true
        }
    }
}

$globalParseUncertainty = ($parseErrors.Count -gt 0 -or $unresolved.Count -gt 0 -or $fieldParameterUnresolved.Count -gt 0)
$auditRows = New-Object 'System.Collections.Generic.List[object]'
foreach ($column in $columns) {
    $tableName = $tableById[[string](Get-ColumnValue $column 'TableID')]
    $name = Get-ModelColumnName $column
    if (-not $name) { continue }
    $key = "$tableName`u001f$name"
    $reportUsed = $reportKeys.ContainsKey($key)
    $daxUsed = $daxKeys.ContainsKey($key)
    $relationshipUsed = $relationshipKeys.ContainsKey($key)
    $structuralUsed = $structuralKeys.ContainsKey($key) -or ([string](Get-ColumnValue $column 'IsKey') -eq 'True')
    $modelUsed = $daxUsed -or $structuralUsed
    $systemManaged = $tableName -like 'LocalDateTable_*' -or [string](Get-ColumnValue $column 'SystemFlags') -ne '0'
    $fieldParameterProtected = $fieldParameterKeys.ContainsKey($key) -and $fieldParameterTables.ContainsKey($tableName)
    $valid = [string](Get-ColumnValue $column 'State') -eq '1'
    $classification = if ($reportUsed -and $modelUsed) {
        'Report + model used'
    } elseif ($reportUsed) {
        'Report used'
    } elseif ($modelUsed -and -not $fieldParameterProtected) {
        'Model used'
    } elseif ($fieldParameterProtected) {
        'Field parameter metadata'
    } elseif ($globalParseUncertainty -or $systemManaged -or -not $valid) {
        'Uncertain'
    } elseif ($relationshipUsed) {
        'Relationship only'
    } else {
        'Proven unused in current PBIX'
    }
    $currentHidden = [string](Get-ColumnValue $column 'IsHidden')
    $currentDisplayFolder = [string](Get-ColumnValue $column 'DisplayFolder')
    $objectType = if ([string](Get-ColumnValue $column 'Type') -eq '2') { 'Calculated Column' } else { 'Column' }
    $actions = New-Object System.Collections.Generic.List[string]
    if ($objectType -eq 'Calculated Column' -and $currentDisplayFolder -ne '_Calculated Columns') {
        $actions.Add('Set folder: _Calculated Columns') | Out-Null
    }
    if ($classification -in @('Proven unused in current PBIX', 'Relationship only') -and $currentHidden -ne 'True') {
        $actions.Add('Hide') | Out-Null
    }
    if ($actions.Count -eq 0) { $actions.Add('None') | Out-Null }
    $auditRows.Add([PSCustomObject]@{
        ObjectType = $objectType
        Table = $tableName
        Name = $name
        Classification = $classification
        ReportUsed = $reportUsed
        ModelUsed = $modelUsed
        DaxUsed = $daxUsed
        RelationshipUsed = $relationshipUsed
        StructuralUsed = $structuralUsed
        SystemManaged = $systemManaged
        FieldParameterProtected = $fieldParameterProtected
        CurrentHidden = $currentHidden
        CurrentDisplayFolder = $currentDisplayFolder
        State = [string](Get-ColumnValue $column 'State')
        LineageTag = [string](Get-ColumnValue $column 'LineageTag')
        IntendedAction = ($actions -join '; ')
    }) | Out-Null
}

$measureSourceUncertainty = $false
foreach ($measure in $measures) {
    $tableName = $tableById[[string](Get-ColumnValue $measure 'TableID')]
    $name = [string](Get-ColumnValue $measure 'Name')
    $currentDisplayFolder = [string](Get-ColumnValue $measure 'DisplayFolder')
    $originalTableName = if ($tableName -eq $MeasureTableName) {
        if (-not [string]::IsNullOrWhiteSpace($currentDisplayFolder)) {
            $currentDisplayFolder
        } else {
            $measureSourceUncertainty = $true
            $null
        }
    } else {
        $tableName
    }
    $key = "$tableName`u001f$name"
    $reportUsed = $reportKeys.ContainsKey($key)
    $modelUsed = $daxKeys.ContainsKey($key)
    $valid = [string](Get-ColumnValue $measure 'State') -eq '1'
    $classification = if ($reportUsed -and $modelUsed) {
        'Report + model used'
    } elseif ($reportUsed) {
        'Report used'
    } elseif ($modelUsed) {
        'Model used'
    } elseif ($globalParseUncertainty -or -not $valid) {
        'Uncertain'
    } else {
        'Proven unused in current PBIX'
    }
    $currentHidden = [string](Get-ColumnValue $measure 'IsHidden')
    $measureAction = if (-not $originalTableName) {
        'Uncertain: original source table unknown'
    } elseif ($tableName -eq $MeasureTableName) {
        "Ensure folder: $originalTableName"
    } else {
        "Move to $MeasureTableName; folder: $originalTableName"
    }
    if ($classification -eq 'Proven unused in current PBIX') {
        if ($UnusedMeasurePolicy -eq 'Hide' -and $currentHidden -ne 'True') {
            $measureAction += '; hide'
        } elseif ($UnusedMeasurePolicy -eq 'KeepVisible') {
            $measureAction += '; keep visible (unused measure policy)'
        }
    }
    $auditRows.Add([PSCustomObject]@{
        ObjectType = 'Measure'
        Table = $tableName
        OriginalTable = $originalTableName
        Name = $name
        Classification = $classification
        ReportUsed = $reportUsed
        ModelUsed = $modelUsed
        DaxUsed = $modelUsed
        RelationshipUsed = $false
        StructuralUsed = $false
        SystemManaged = $false
        FieldParameterProtected = $false
        CurrentHidden = $currentHidden
        CurrentDisplayFolder = $currentDisplayFolder
        State = [string](Get-ColumnValue $measure 'State')
        LineageTag = [string](Get-ColumnValue $measure 'LineageTag')
        IntendedAction = $measureAction
    }) | Out-Null
}

$sortedAuditRows = @($auditRows | Sort-Object ObjectType, Table, Name)
$phaseAuditPath = Join-Path $resolvedWorkDir 'field-usage-audit.csv'
$sortedAuditRows | Export-Csv -LiteralPath $phaseAuditPath -NoTypeInformation -Encoding UTF8

$rootAuditPath = Join-Path $resolvedAuditDir 'field-usage-audit.csv'
if ($runPhase -eq 'final' -and (Test-Path -LiteralPath (Join-Path $baselineWorkDir 'field-usage-audit.csv'))) {
    $baselineAudit = Import-Csv -LiteralPath (Join-Path $baselineWorkDir 'field-usage-audit.csv') -Encoding UTF8
    $baselineByKey = @{}
    foreach ($row in $baselineAudit) {
        $baselineByKey["$($row.ObjectType)|$($row.Table)|$($row.Name)"] = $row
    }
    $mergedAudit = foreach ($row in $sortedAuditRows) {
        $baselineRow = $baselineByKey["$($row.ObjectType)|$($row.Table)|$($row.Name)"]
        $properties = [ordered]@{}
        foreach ($property in $row.PSObject.Properties) { $properties[$property.Name] = $property.Value }
        $properties['BaselineHidden'] = if ($baselineRow) { $baselineRow.CurrentHidden } else { $null }
        $properties['FinalHidden'] = $row.CurrentHidden
        $properties['HiddenByWorkflow'] = [bool]($baselineRow -and $baselineRow.CurrentHidden -ne 'True' -and $row.CurrentHidden -eq 'True')
        $properties['BaselineDisplayFolder'] = if ($baselineRow) { $baselineRow.CurrentDisplayFolder } else { $null }
        $properties['FinalDisplayFolder'] = $row.CurrentDisplayFolder
        $properties['DisplayFolderChangedByWorkflow'] = [bool]($baselineRow -and $baselineRow.CurrentDisplayFolder -ne $row.CurrentDisplayFolder)
        [PSCustomObject]$properties
    }
    $mergedAudit | Export-Csv -LiteralPath $rootAuditPath -NoTypeInformation -Encoding UTF8
} else {
    $sortedAuditRows | Export-Csv -LiteralPath $rootAuditPath -NoTypeInformation -Encoding UTF8
}

# Produce deterministic evidence for the human audit summary. The Markdown is a
# fragment to paste under a "Visible table usage" heading; it is kept under
# work/ so the audit root remains limited to the five contractual result files.
$visibleTableUsage = New-Object 'System.Collections.Generic.List[object]'
foreach ($table in $tables | Sort-Object { [string](Get-ColumnValue $_ 'Name') }) {
    $tableName = [string](Get-ColumnValue $table 'Name')
    if ([string](Get-ColumnValue $table 'IsHidden') -eq 'True') { continue }

    $tableAuditRows = @($auditRows | Where-Object Table -eq $tableName)
    $visibleFieldCount = @($tableAuditRows | Where-Object { $_.CurrentHidden -ne 'True' }).Count
    if ($visibleFieldCount -eq 0) { continue }

    $tableReferences = @($references | Where-Object Table -eq $tableName)
    $pageLocations = New-Object 'System.Collections.Generic.List[string]'
    foreach ($pageGroup in @($tableReferences | Where-Object { $_.Page -and $_.Page -notin @('(bookmark)', '(report)') } | Group-Object Page | Sort-Object Name)) {
        $visualTypes = @($pageGroup.Group | ForEach-Object {
            $visual = [string]$_.Visual
            if ($visual -and $visual -notin @('(page)', '(report)')) { ($visual -split '/', 2)[0] }
        } | Where-Object { $_ } | Sort-Object -Unique)
        $pageLocation = if ($visualTypes.Count) {
            "$($pageGroup.Name) ($($visualTypes -join ', '))"
        } else {
            $pageGroup.Name
        }
        $pageLocations.Add($pageLocation) | Out-Null
    }
    $specialLocations = New-Object 'System.Collections.Generic.List[string]'
    if (@($tableReferences | Where-Object Page -eq '(bookmark)').Count -gt 0) { $specialLocations.Add('Bookmarks') | Out-Null }
    if (@($tableReferences | Where-Object Page -eq '(report)').Count -gt 0) { $specialLocations.Add('Report-level configuration') | Out-Null }
    $whereUsed = @($pageLocations) + @($specialLocations)
    if ($whereUsed.Count -eq 0) { $whereUsed = @('No direct serialized report reference') }

    $usageTypes = @($tableReferences | ForEach-Object UsageType | Where-Object { $_ } | Sort-Object -Unique)
    $tableAuditRows = @($auditRows | Where-Object Table -eq $tableName)
    $reportFieldCount = @($tableAuditRows | Where-Object ReportUsed).Count
    $modelFieldCount = @($tableAuditRows | Where-Object ModelUsed).Count
    $relationshipFieldCount = @($tableAuditRows | Where-Object RelationshipUsed).Count
    $measureCount = @($measures | Where-Object { $tableById[[string](Get-ColumnValue $_ 'TableID')] -eq $tableName }).Count
    $parameterTargetCount = @($fieldParameterUsage | Where-Object ParameterTable -eq $tableName | Select-Object TargetType, TargetTable, TargetObject -Unique).Count

    $purposeParts = New-Object 'System.Collections.Generic.List[string]'
    if ($parameterTargetCount -gt 0) { $purposeParts.Add("Field-parameter targets: $parameterTargetCount") | Out-Null }
    if ($measureCount -gt 0) { $purposeParts.Add("Measures hosted: $measureCount") | Out-Null }
    if ($reportFieldCount -gt 0) { $purposeParts.Add("Report-used fields: $reportFieldCount") | Out-Null }
    if ($modelFieldCount -gt 0) { $purposeParts.Add("Model/dependency-used fields: $modelFieldCount") | Out-Null }
    if ($relationshipFieldCount -gt 0) { $purposeParts.Add("Relationship fields: $relationshipFieldCount") | Out-Null }
    if ($purposeParts.Count -eq 0) { $purposeParts.Add('Visible authoring table; no current in-scope consumer was detected') | Out-Null }

    $visibleTableUsage.Add([PSCustomObject]@{
        Table = $tableName
        WhereUsed = ($whereUsed -join '; ')
        UsageTypes = if ($usageTypes.Count) { $usageTypes -join '; ' } else { 'Model/authoring only' }
        PurposeEvidence = ($purposeParts -join '; ')
    }) | Out-Null
}
$visibleTableUsage | Export-Csv -LiteralPath (Join-Path $resolvedWorkDir 'visible-table-usage.csv') -NoTypeInformation -Encoding UTF8
$visibleTableMarkdown = New-Object 'System.Collections.Generic.List[string]'
$visibleTableMarkdown.Add('| Table | Where used | Purpose/evidence |') | Out-Null
$visibleTableMarkdown.Add('|---|---|---|') | Out-Null
foreach ($row in $visibleTableUsage) {
    $whereCell = if ($row.UsageTypes -eq 'Model/authoring only') { $row.WhereUsed } else { "$($row.WhereUsed) - $($row.UsageTypes)" }
    $visibleTableMarkdown.Add(('| `{0}` | {1} | {2} |' -f
        (ConvertTo-MarkdownCell $row.Table),
        (ConvertTo-MarkdownCell $whereCell),
        (ConvertTo-MarkdownCell $row.PurposeEvidence))) | Out-Null
}
[IO.File]::WriteAllLines((Join-Path $resolvedWorkDir 'visible-table-usage.md'), $visibleTableMarkdown, (New-Object Text.UTF8Encoding($false)))

$hideClassifications = @('Proven unused in current PBIX', 'Relationship only')
$columnsToHide = @($auditRows | Where-Object {
    $_.ObjectType -ne 'Measure' -and
    $_.Classification -in $hideClassifications -and
    $_.CurrentHidden -ne 'True'
})
$measuresToHide = @($auditRows | Where-Object {
    $_.ObjectType -eq 'Measure' -and
    $_.Classification -eq 'Proven unused in current PBIX' -and
    $_.CurrentHidden -ne 'True' -and
    $UnusedMeasurePolicy -eq 'Hide'
})
@($columnsToHide) + @($measuresToHide) |
    Select-Object Table, Name, ObjectType, Classification, CurrentHidden, LineageTag |
    Sort-Object Table, Name |
    Export-Csv -LiteralPath (Join-Path $resolvedWorkDir 'fields-to-hide.csv') -NoTypeInformation -Encoding UTF8

$columnsToHide |
    Select-Object Table, Name, ObjectType, Classification, CurrentHidden, LineageTag |
    Sort-Object Table, Name |
    Export-Csv -LiteralPath (Join-Path $resolvedWorkDir 'new-columns-to-hide.csv') -NoTypeInformation -Encoding UTF8

$measuresToHide |
    Select-Object Table, Name, ObjectType, Classification, CurrentHidden, LineageTag |
    Sort-Object Table, Name |
    Export-Csv -LiteralPath (Join-Path $resolvedWorkDir 'new-measures-to-hide.csv') -NoTypeInformation -Encoding UTF8

$auditRows |
    Where-Object ObjectType -eq 'Calculated Column' |
    Select-Object Table, Name, Classification, CurrentHidden, LineageTag |
    Sort-Object Table, Name |
    Export-Csv -LiteralPath (Join-Path $resolvedWorkDir 'calculated-columns.csv') -NoTypeInformation -Encoding UTF8

$auditRows |
    Where-Object ObjectType -eq 'Measure' |
    Select-Object @{ Name = 'CurrentTable'; Expression = { $_.Table } },
        @{ Name = 'OriginalSourceTable'; Expression = { $_.OriginalTable } },
        Name, Classification, CurrentHidden, LineageTag,
        @{ Name = 'DestinationTable'; Expression = { $MeasureTableName } },
        @{ Name = 'DestinationFolder'; Expression = { $_.OriginalTable } },
        @{ Name = 'NeedsMove'; Expression = { $_.Table -ne $MeasureTableName } } |
    Sort-Object OriginalSourceTable, Name |
    Export-Csv -LiteralPath (Join-Path $resolvedWorkDir 'measure-move-map.csv') -NoTypeInformation -Encoding UTF8

$manifest = [ordered]@{
    generatedAt = (Get-Date).ToString('o')
    phase = $runPhase
    sourcePbix = $resolvedPbix
    workDirectory = $resolvedWorkDir
    unusedMeasurePolicy = $UnusedMeasurePolicy
    report = [ordered]@{
        pageCount = $pageCount
        visualCount = $visualCount
        bookmarkTokenCount = $bookmarkCount
        drillthroughPageCount = $drillthroughCount
        referenceOccurrences = $references.Count
        uniqueReferencedFields = @($references | Select-Object Table, Field -Unique).Count
        unresolvedReferenceCount = $unresolved.Count
        parseErrorCount = $parseErrors.Count
        fieldParameterTargetCount = @($fieldParameterUsage | Select-Object ParameterTable, TargetType, TargetTable, TargetObject -Unique).Count
        unresolvedFieldParameterTargetCount = $fieldParameterUnresolved.Count
    }
    model = [ordered]@{
        tableCount = $tables.Count
        columnCount = $columns.Count
        userColumnCount = @($columns | Where-Object { [string](Get-ColumnValue $_ 'Type') -ne '3' }).Count
        engineGeneratedRowNumberColumnCount = @($columns | Where-Object { [string](Get-ColumnValue $_ 'Type') -eq '3' }).Count
        measureCount = $measures.Count
        relationshipCount = $relationships.Count
        calculatedColumnCount = @($auditRows | Where-Object ObjectType -eq 'Calculated Column').Count
    }
    classifications = @($auditRows | Group-Object Classification | Sort-Object Name | ForEach-Object { [ordered]@{ name = $_.Name; count = $_.Count } })
    intendedChanges = [ordered]@{
        measureTableName = $MeasureTableName
        createMeasureTable = -not (@($tables | Where-Object { [string](Get-ColumnValue $_ 'Name') -eq $MeasureTableName }).Count -gt 0)
        calculatedColumnFolder = '_Calculated Columns'
        measuresToMove = @($auditRows | Where-Object { $_.ObjectType -eq 'Measure' -and $_.Table -ne $MeasureTableName }).Count
        eligibleColumnsByClassification = @($auditRows | Where-Object { $_.ObjectType -ne 'Measure' -and $_.Classification -in $hideClassifications }).Count
        unusedMeasuresByClassification = @($auditRows | Where-Object { $_.ObjectType -eq 'Measure' -and $_.Classification -eq 'Proven unused in current PBIX' }).Count
        columnsToHide = $columnsToHide.Count
        measuresToHide = $measuresToHide.Count
        fieldsToHide = $columnsToHide.Count + $measuresToHide.Count
        alreadyHiddenSafeFields = @($auditRows | Where-Object {
            $_.CurrentHidden -eq 'True' -and (
                ($_.ObjectType -ne 'Measure' -and $_.Classification -in $hideClassifications) -or
                ($_.ObjectType -eq 'Measure' -and $_.Classification -eq 'Proven unused in current PBIX')
            )
        }).Count
        uncertainFieldsUnchanged = @($auditRows | Where-Object Classification -eq 'Uncertain').Count
        protectedFieldParameterFields = @($auditRows | Where-Object FieldParameterProtected).Count
        calculatedColumnFoldersToSet = @($auditRows | Where-Object {
            $_.ObjectType -eq 'Calculated Column' -and $_.CurrentDisplayFolder -ne '_Calculated Columns'
        }).Count
    }
    safeToMutate = -not $globalParseUncertainty -and -not $measureSourceUncertainty
}
$manifest | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $resolvedWorkDir 'change-manifest.json') -Encoding UTF8
if ($runPhase -ne 'final' -or -not (Test-Path -LiteralPath (Join-Path $resolvedAuditDir 'change-manifest.json'))) {
    $manifest | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $resolvedAuditDir 'change-manifest.json') -Encoding UTF8
}
$manifest | ConvertTo-Json -Depth 8
