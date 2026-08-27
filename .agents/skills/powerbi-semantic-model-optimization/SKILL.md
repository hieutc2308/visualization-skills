---
name: powerbi-semantic-model-optimization
description: Audit an open PBIX through the Power BI Modeling MCP, classify report and model field usage, safely hide unused fields, normalize measure references, consolidate measures into a dedicated table, and validate unchanged behavior and outputs.
---

# Power BI Semantic Model Optimization

Use this workflow when a user wants the same conservative optimization applied to an open Power BI Desktop model: understand field lineage and report usage, hide only safe candidates, organize calculated columns, normalize DAX measure references, and consolidate measures without changing report behavior or numbers.

## Non-negotiable invariants

- Do not guess the PBIX instance, object identity, original measure table, or unresolved dependency. Stop and ask when it cannot be established from evidence.
- Never refresh existing business-data tables between the before and after comparisons. If a new constant Power Query measure table must be processed once to materialize its single placeholder row, process only that new table and record the exception.
- Do not change DAX business logic, Power Query logic, relationships, data sources, formats, lineage tags, descriptions, or security definitions. Removing a verified table qualifier from a measure reference is the only routine DAX-text normalization allowed. A tool-managed operational annotation may change only when its exact key/value is disclosed and the user explicitly approves it before mutation.
- Do not delete model objects. Hiding and organizational metadata changes are the intended optimization.
- Treat external reports and downstream clients as out of scope unless the user expands the boundary. State this scope in the audit.
- At the very start of every run, save the open PBIX and create a timestamped byte-for-byte PBIX backup before analysis or mutation. Verify that the backup hash matches the just-saved source hash and never overwrite an earlier backup.
- Any parse error, unresolved report reference, invalid object state, semantic-model delta outside the approved plan, or value difference is a rollback condition. A persisted Power BI housekeeping delta that does not affect model behavior is instead a review condition: capture its exact path and before/after value, pause, and ask the user whether to accept or reject it. Never infer approval from a similar prior run. If rejected, restore the backup; if approved, record the exact exception and continue from the verified checkpoint.

## Efficient workflow

1. Identify the exact open PBIX with `connection_operations` `ListLocalInstances`. Save it, resolve its exact path, create the verified timestamped backup, and only then connect explicitly. Do not rely on the last-used connection when multiple Desktop instances exist.
2. Confirm whether edits should affect the main PBIX or a separate working copy. Resolve the unused-measure visibility policy at the same checkpoint: default to keeping unused measures visible unless the user explicitly opts into hiding them. Record the policy in the manifest. The startup backup is mandatory in either case and is not the same thing as an optional working copy.
3. Detect `LocalDateTable_*` objects. If Auto Date/Time was just disabled, have the user save, close, and reopen the PBIX, then reconnect before classifying affected date columns. Do not repeatedly audit stale local date tables.
4. Capture the pre-change model inventory, dependency graph, TMDL/metadata snapshot, report-definition snapshot, and neutral-context measure outputs. Read [references/dependency-audit.md](references/dependency-audit.md) and use [scripts/build-usage-audit.ps1](scripts/build-usage-audit.ps1) with the resolved unused-measure policy for deterministic report parsing, field-parameter target resolution, classification, ScopedEval visual calculation detection, and the visible-table usage summary.
5. Identify an existing consolidated measure table by structure and measure distribution, not by name alone. Reuse a single unambiguous candidate regardless of its name. If none exists, create `Measure` unless that name conflicts; if candidates or names are ambiguous, ask the user.
6. Review the generated change manifest. Classification totals, already-hidden fields, and new mutations must be separate counts. Mutate only when it reports no unresolved references or parse errors and every proposed object has a known lineage tag and valid state.
7. Before mutation, compare the captured model annotations with any operational metadata the MCP is known or observed to add. Obtain explicit approval for each exact key/value or keep it as a stop condition. Apply calculated-column folders, measure consolidation with pre-flight column qualification, model-wide measure-reference normalization, field-parameter disambiguation, and policy-approved safe hiding in an MCP transaction. For consolidation and DAX-reference details, read [references/measure-consolidation.md](references/measure-consolidation.md).
8. Commit only after MCP metadata checks and a fail-closed TMDL delta comparison pass. Use [scripts/validate-tmdl-delta.ps1](scripts/validate-tmdl-delta.ps1) for the exact planned visibility, folder, annotation, measure-move, and DAX-normalization deltas. Immediately after committing partition or calculated-table changes, execute a `Calculate` refresh via `model_operations`. Save the PBIX, close and reopen it, reconnect to the reopened instance, and run final validation against the saved model.
9. Do not use mouse or GUI automation. Perform supported save operations through the Modeling MCP. When Power BI Desktop must be closed or reopened, tell the user exactly what has already been saved, request only that manual action, and ask them to report any unexpected prompt rather than guessing which button they should choose.
10. Deliver the updated PBIX and backup plus a compact audit root. Keep process-only metadata and snapshots under `work/` as defined in [references/dependency-audit.md](references/dependency-audit.md). The human audit summary must contain one `Visible table usage` row for every table whose final `IsHidden` state is false, using the generated `work/final/visible-table-usage.md` evidence.

## Deliberately omitted work

- Do not start an all-session query trace or manually exercise every visual, slicer, bookmark, drill path, and action button. Static report-definition parsing plus deterministic metadata and output comparison is the standard workflow.
- Do not create a separate optimized PBIX when the user explicitly chose direct main-file editing. The mandatory startup backup still applies.
- Do not repeat full inventory or report parsing between small mutation batches. Capture one authoritative baseline and one final post-reopen snapshot; use narrow checks during the transaction.
- Do not run broad multi-filter business scenarios unless the user requests them or static validation leaves a specific ambiguity.

## Verified resume after a review or rollback

Treat a user decision about one fully disclosed housekeeping delta as a continuation of the same run when the same saved PBIX and captured final snapshot remain unchanged. If the delta is approved, add its exact path/value evidence to the manifest and continue the remaining checks. If it is rejected, restore and verify the backup. Reuse the existing backup and baseline after an in-transaction rollback only when the same Desktop instance remains open, the saved PBIX hash is unchanged, and a fresh TMDL comparison proves the model returned exactly to baseline. Restart from save/backup and rebuild the baseline if the PBIX was refreshed, externally edited, or no longer matches the recorded checkpoint hashes.

## Acceptance criteria

- Report parsing covers report/page/visual filters, bindings, formatting expressions, hidden visuals, bookmarks, drillthrough, tooltips, and field parameters, with zero unresolved references and zero parse errors. Every field-parameter `NAMEOF()` target is resolved, its three-column metadata bundle is protected, and indirect targets count as model-used. Scoped visual calculations (`ScopedEval`) are detected and disclosed.
- Only `Proven unused in current PBIX` columns, explicitly policy-approved unused measures, and permitted `Relationship only` columns are newly hidden. By default, unused measures remain visible as authoring assets. `Uncertain`, system-managed, invalid, report-used, or model-used objects are unchanged.
- Every calculated column uses `_Calculated Columns`.
- Every measure is in the discovered or newly created consolidated measure table; its folder is its original source table; all non-location metadata is unchanged. Column references within moved measures are explicitly table-qualified.
- Executable DAX references measures as `[Measure Name]` without a table qualifier across measures, calculated columns/tables, field parameters, calculation items, format expressions, and other DAX-bearing objects. Column references remain table-qualified.
- The audit root contains only the human summary, field audit, applied-change list, machine-readable manifest, and rollback manifest. Process-only files live under `work/`.
- The human summary contains a complete visible-table usage table derived from the final snapshot, including direct report locations and honest model-only/authoring-only evidence when no serialized report reference exists.
- All measures and calculated objects are valid after reopen, calculated tables are refreshed and populated, the report structure counts are unchanged, and baseline measure outputs match exactly.
- The final report and merged field audit distinguish pre-existing hidden fields, user-hidden fields validated as safe, and fields hidden by this workflow. Baseline and final field audits remain under their respective `work/` directories.
- Hash evidence names and compares `initialSourceHash`, `backupHash`, and `finalOptimizedHash` separately. The first two must match at backup creation; the final hash is not expected to match after approved mutations.

