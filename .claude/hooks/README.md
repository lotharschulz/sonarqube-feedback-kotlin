# Greenfield Editor Loop: hook contract

Kotlin port of `greenfield_word_freq` from
[InnerLoopGreenAndBrownfield](https://github.com/lotharschulz/InnerLoopGreenAndBrownfield),
described in [Editor Loop in Greenfield and Brownfield](https://www.lotharschulz.info/2026/11/18/editor-loop-in-greenfield-and-brownfield-same-code-two-gates/).

| Event | Script | Job |
|---|---|---|
| `PostToolUse` (Edit\|Write) | `post-edit-fmt.sh` | `ktlint --format` the edited `.kt`/`.kts` file, always exit 0 |
| `Stop`, `SubagentStop` | `stop-verify.sh` | run `verify.sh`, same retry budget for main agent and subagents |

**Flow:** see the diagram in [flow.md](flow.md).

`verify.sh` runs these checks in order and stops at the first failure:

| Step | Check | Fails on |
|---|---|---|
| 1 | `ktlint` | formatting and style violations |
| 2 | `gradlew testClasses` | compile errors and warnings |
| 3 | `gradlew test` | failing tests |
| 4 | `sonar-check.sh` | open issues or missed limits in the last SonarQube scan |

Step 4 only reads `issues.json` and `measures.json`; a missing file is skipped. The hooks
never scan. `bash sonar-fetch.sh --scan` in the repository root refreshes both files, see
[Remediation Loop](../../README.md#remediation-loop).

**Requirements:** `ktlint` 2.0.0 (`brew install ktlint`), JDK 27, `jq`. `java-env.sh` defaults
`JAVA_HOME` to Temurin 27 on macOS; an already set `JAVA_HOME` wins. In a sandboxed
session, Gradle needs read/write access to `~/.gradle`. Scanning also needs Docker and
`SONAR_TOKEN`.

**Exit codes of `stop-verify.sh`:** `0` passed, cache hit, or skipped (another run holds
the lock, or there is no `verify.sh`) · `2` failed, the agent gets the output on stderr
and continues · `1` gave up on the third consecutive failure (`MAX_ATTEMPTS=3`).

**Shared retry budget:** subagents report the session ID of the main agent, so both use one
counter. If a subagent uses the last attempt, the counter resets and the main agent starts
again at attempt 1.

**Fingerprinted** (a match with the last green run skips `verify.sh`): JDK version,
`ktlint` version, and the content of all tracked and untracked files in `src/`,
`gradle/`, `gradlew`, `*.gradle.kts`, `gradle.properties`, `.editorconfig`, `verify.sh`,
`sonar-check.sh`, `java-env.sh` and the gitignored `issues.json` and `measures.json`.
Add new build inputs to `compute_fingerprint`, otherwise edits there produce a false cache
hit. Without a git repository the check always runs in full.

**State** lives in `.claude/gate/` (gitignored): `gate.log` (audit trail),
`<session>.count` (retry counter), `green.fingerprint` (shared across sessions).
`rm -rf .claude/gate` resets everything.

**By hand:** `bash verify.sh` runs the same checks without the cache.
