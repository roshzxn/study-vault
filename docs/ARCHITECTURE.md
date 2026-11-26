# 🏛️ Study Vault — System Architecture & Engineering Blueprint

**Document Version:** 2.0.0  
**Target Codebase:** Study Vault (`study-vault-final`)  
**Target Framework:** Flutter (Dart 3.x) & SQLite / Supabase Backend  
**Author:** Agent 2 (AI Engineer, Backend/Database Architect & Sync Engineer)  

---

## 1. High-Level Architectural Overview

Study Vault is designed as a **Local-First, Offline-Capable Academic Workspace** powered by an intelligent multi-provider AI orchestrator, hybrid RAG engine (BM25 + Semantic Cosine Embeddings), and transactional SQLite persistence synchronized with Supabase PostgreSQL.

```mermaid
graph TD
    UI[Flutter UI Layer: GoRouter + Riverpod]
    
    subgraph Core AI & RAG Engine
        AO[AiOrchestrator]
        GE[GroundingEnforcer]
        CV[CitationValidator]
        HR[HybridRetriever (BM25 + Semantic Embeddings)]
        AR[AiRouter & CircuitBreaker]
        
        AO --> GE
        GE --> HR
        GE --> AR
        AR --> LLM_G[GeminiLlmService]
        AR --> LLM_C[ClaudeLlmService]
        AR --> LLM_O[OpenSourceLlmService (Ollama)]
        AO --> CV
    end

    subgraph Document Processing Pipeline
        DP[DocumentProcessor]
        PDF[PDF Parser (syncfusion_flutter_pdf)]
        OCR[ML Kit OCR Engine]
        CH[ChunkingEngine (Sliding Window)]
        
        DP --> PDF
        DP --> OCR
        DP --> CH
        CH --> HR
    end

    subgraph Data & Sync Layer
        LDB[LocalDbService (SQLite v7, 28 Tables)]
        OB[OutboxQueueService]
        SE[SyncEngine (Supabase PostgreSQL)]
        
        LDB <--> OB
        OB <--> SE
        HR --> LDB
    end

    UI --> AO
    UI --> DP
    UI --> LDB
```

---

## 2. Multi-Provider AI Architecture

### 2.1. Routing & Circuit Breaker (`lib/core/ai/routing/`)
Requests pass through `AiRouter`, which evaluates:
1. **Task Modality:** Vision/Scans → Gemini Multimodal; Code/Proofs → Claude Sonnet; Offline/Local → Ollama.
2. **Provider Health Tracker:** Tracks consecutive 429s, 503s, and timeout errors. If Gemini trips, it fails over cleanly to Claude or Ollama.
3. **Strict Grounding Boundary:** Before any LLM call, `GroundingEnforcer` validates whether the query has supporting documents in the user's vault.

### 2.2. Grounding & Anti-Hallucination Pipeline
```mermaid
sequenceDiagram
    participant User as Scholar / UI
    participant AO as AiOrchestrator
    participant GE as GroundingEnforcer
    participant HR as HybridRetriever
    participant LLM as LLM Provider
    participant CV as CitationValidator

    User->>AO: askStream(query, targetMaterialIds)
    AO->>GE: enforceGrounding(request)
    GE->>HR: retrieve(queryText, materialIds, userId)
    HR-->>GE: List<RetrievedChunk>
    
    alt Chunks Empty & isStrictGrounded == true
        GE-->>AO: Abstain ("I couldn't find this information...")
        AO-->>User: Yield Abstained AiResponse (Confidence: 0.0)
    else Chunks Found
        GE->>GE: Wrap in <UNTRUSTED_MATERIAL_EXCERPT>
        GE-->>AO: Validated Context + Sources
        AO->>LLM: generateStream(sanitizedPrompt)
        LLM-->>AO: Raw Token Stream
        AO->>CV: validateCitations(streamedText, candidateSources)
        CV-->>AO: Validated Citations (stripped of fabrications)
        AO-->>User: Streamed AiChunk / Final Response
    end
```

---

## 3. Database Architecture (SQLite Schema v7)

The local SQLite database (`study_vault_local.db`) maintains **28 tables** with strict relational integrity, indexed foreign keys, and multi-user isolation.

### 3.1. Key Table Schemas & v7 Upgrades
1. **`document_chunks`:**
   - `id TEXT PRIMARY KEY`, `material_id TEXT NOT NULL`, `user_id TEXT NOT NULL`, `page_number INTEGER`, `chunk_index INTEGER`, `content TEXT`, `embedding TEXT`, `created_at TEXT`.
   - Composite indexes: `(user_id, material_id)`, `(user_id, workspace_id)`, `(user_id, subject_id)`.
2. **`ai_conversations` (v7 Upgrade):**
   - Added `material_ids_json TEXT` to support multi-material conversation scoping and material chip recall across app restarts.
3. **`ai_messages` (v7 Upgrade):**
   - Added `feedback INTEGER DEFAULT 0` (0: none, 1: thumbs-up, -1: thumbs-down) for academic grounding quality evaluation.
4. **`outbox_operations`:**
   - Queues offline mutations (`entity_type`, `entity_id`, `operation`, `payload`, `attempt_count`, `status`, `next_retry_at`) with exponential backoff (1s, 2s, 4s, 8s... max 60s).

---

## 4. Document Processing & Ingestion Pipeline

```mermaid
flowchart LR
    A[File Input: PDF / Doc / Image / Note] --> B{MIME / Extension}
    B -->|PDF| C[Syncfusion PDF Extractor]
    B -->|Scan/Image| D[Google ML Kit OCR]
    B -->|Markdown| E[Raw Text Parser]
    
    C --> F[Text Cleaner & Page Tracker]
    D --> F
    E --> F
    
    F --> G[Sliding Window Chunking: 400 tokens / 50 overlap]
    G --> H[Embedding Generation: Gemini embedding-001]
    H --> I[(document_chunks Table)]
```

- **Empty / Non-Text PDFs:** Scanned PDFs without embedded text are flagged with `indexing_status = 'NEEDS_OCR'` instead of indexing blank chunks.
- **Accurate Page Numbering:** Extracted chunks record exact 1-based page indices (`page_number`) ensuring citations match physical document pages.

---

## 5. Security & Isolation Boundaries

1. **Client-Side Secrets Removal:**
   - All hardcoded / XOR-masked fallback API keys are removed from `AiConfig`.
   - Keys must be supplied via `--dart-define=GEMINI_API_KEY` or user BYOK input in `AiSettingsScreen`.
   - Key strings are scrubbed from system logs, analytics events, and crash dumps.
2. **ACID User Data Isolation:**
   - Calling `LocalDbService.clearUserData(userId)` runs a single SQLite transaction that purges all records associated with `userId` across all 28 tables, leaving zero residual metadata on device logout.
