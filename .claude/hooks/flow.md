# Flow: always check everything on Stop hook

run all 4 steps of verify.sh on every Stop hook

```mermaid
flowchart LR
    Prompt(["User prompt"])
    subgraph Turn["EACH TURN"]
        Edit["<b>Agent edits a file</b><br/>(Edit / Write)"]
        Format{{"PostToolUse<br/>post-edit-fmt.sh"}}
        Done["agent decides<br/>it is done"]
        Gate["<b>Stop / SubagentStop</b><br/>stop-verify.sh<br/>cache miss → verify.sh:<br/>ktlint · compile · test<br/>· sonar-check.sh"]
    end
    End(["Turn ends<br/>pass, or cache hit"])
    NeverBlocks["always exit 0<br/>never blocks"]
    CacheHit["fingerprint cache hit<br/>→ skip verify.sh entirely"]
    Scan["sonar-fetch.sh --scan<br/>run by user or agent, never by a hook"]
    Results[("issues.json<br/>measures.json")]
    GiveUp["exit 1: attempt = MAX_ATTEMPTS = 3<br/>gate gives up, reports to user"]

    Prompt -->|1| Edit
    Edit -->|2| Format
    Format -->|3| Edit
    Edit -->|4| Done
    Done -->|5| Gate
    Gate -->|"6 · exit 0"| End
    Gate -->|"exit 2 · attempt < 3<br/>fix and retry, back to 2<br/>SonarQube findings: also rescan"| Edit
    Format -.-> NeverBlocks
    Gate -.-> CacheHit
    Gate -.-> GiveUp
    Scan -.->|writes| Results
    Results -.->|read by sonar-check.sh| Gate

    classDef start fill:#cde4cd,stroke:#4f7a52,color:#1f2a1f
    classDef checkpoint fill:#e6e6e6,stroke:#666,color:#1f1f1f
    classDef hook fill:#f8e8c8,stroke:#c08a35,color:#3a2a10
    classDef working fill:#b0c7e0,stroke:#456f9a,color:#10243a
    classDef gate fill:#edc8c8,stroke:#a94442,color:#4a1515
    classDef optional fill:#f5f5f7,stroke:#999,color:#333,stroke-dasharray:5 5
    class Prompt start
    class Done,End checkpoint
    class Format hook
    class Edit working
    class Gate gate
    class NeverBlocks,CacheHit,GiveUp,Scan,Results optional
```
