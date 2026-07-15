$rawInput = [Console]::In.ReadToEnd()

# PostToolUse supplies the tool payload as JSON. Only add context when the
# edit appears to concern a repository skill, keeping unrelated edits quiet.
if ($rawInput -match '(?i)(^|[\\/\s"''])skills[\\/]') {
    @{
        hookSpecificOutput = @{
            hookEventName     = 'PostToolUse'
            additionalContext = 'A skill was changed. Before finishing, update the root README skill index and inspect skills/pbip-visualization-skill-creator/SKILL.md. Add any reusable lesson to that meta-skill; if no reusable lesson exists, leave it unchanged after reviewing it.'
        }
    } | ConvertTo-Json -Depth 5 -Compress
}
