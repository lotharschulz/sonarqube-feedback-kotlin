# sonarqube-feedback-kotlin

Minimal Ktor server in Kotlin with a greenfield Editor Loop: Claude Code hooks run
formatting, compilation and tests, and check the last SonarQube results, before the agent
may stop.

See [.claude/hooks/README.md](.claude/hooks/README.md) for requirements, the hook
contract and the flow diagram.

```bash
./gradlew run    # serves http://localhost:8080, or the port in PORT
bash verify.sh   # ktlint, compile with warnings as errors, tests, last SonarQube findings
```

Both commands need JDK 27 installed. The bytecode targets Java 26, because Kotlin 2.4
cannot emit Java 27 bytecode yet. `verify.sh` also needs `ktlint` and `jq`.

## Remediation Loop

`bash sonar-fetch.sh --scan` runs the tests with coverage, scans the code and writes the
results to `measures.json` and `issues.json`. It needs Docker, `jq` and `SONAR_TOKEN`.
Writing the files does not make an agent act on them. There are three ways to close the
loop:

### Stop hook (active)

The last step of `verify.sh`, `sonar-check.sh`, checks both result files:

| File | Fails when |
|---|---|
| `issues.json` | there are open issues |
| `measures.json` | coverage is below 90%, duplication is above 3%, or there are any bugs, vulnerabilities or code smells |

The `Stop` hook then sends the agent back with each issue as `file:line: message (rule)`
and each missed limit. The limits are constants at the top of `sonar-check.sh`.

1. A scan writes both files.
2. The agent tries to stop. The hook exits 2 and lists the findings.
3. The agent fixes the code or adds tests and scans again, which refreshes both files.
4. No open issues and all limits met: the agent may stop.

- The hook reads the **last** scan and never scans itself. Fixed code stays blocked until
  the next scan, and new code is not checked until then.
- `verify.sh` stops at its first failing step, so findings show up only once formatting,
  compilation and tests pass.
- After the third failed attempt the hook gives up and reports to the user.
- A missing file is skipped. A missing measure, such as no coverage value, fails.

### Ask the agent

Ask in the prompt, or put the request in a project `CLAUDE.md`:

> Run `bash sonar-fetch.sh --scan`, fix every finding in `issues.json` and every missed
> limit in `measures.json`, and repeat until `bash sonar-check.sh` passes.

This starts a fresh scan, which the hook does not do. It is a request, though: the agent
can skip it. The hook catches what remains in the result files.

### CI (not set up yet)

Run a fresh scan for each push and fail the build on findings:

```bash
bash sonar-fetch.sh --scan && bash sonar-check.sh
```

Store `SONAR_TOKEN` as a CI secret, and make the check required so that code with
findings cannot be merged. This takes minutes instead of seconds, but does not depend on
an agent or a local scan. The agent does not see the result by itself: pass it the build
log, or fetch the findings with `bash sonar-fetch.sh`.

SonarQube Community Build has no branch or pull request analysis. Every scan updates the
same project, so scans of different branches overwrite each other.
