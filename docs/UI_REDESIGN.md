# 🎨 Study Vault — UI/UX Redesign Specification (Phase 3)

## 1. Design Philosophy

Study Vault adopts a **minimal, typography-first, ChatGPT-inspired academic aesthetic** designed for multi-hour reading and study focus:

- **Restrained Surfaces:** High-contrast Zinc/Obsidian surfaces (`#09090B`, `#18181B`, `#27272A`) in Dark Mode and crisp neutral surfaces (`#F8FAFC`, `#FFFFFF`, `#F1F5F9`) in Light Mode.
- **No Visual Slop:** Zero excessive gradients, zero blurred neon halos on navigation chrome, restrained `1px` borders, and consistent `4pt`/`8pt` grid spacing (`AppSpacing`).
- **Study Mode Clarity:** Prominent `StudyModeBadge` (`#10A37F` Emerald accent) signals whenever strict material-only grounding is engaged and shows active source counts.
- **Readable Technical Content:** Custom `CodeBlockMarkdownBuilder` adds language headers, syntax coloration, and one-tap copy buttons, alongside `MathMarkdownPreprocessor` formatting inline and block mathematical expressions cleanly.

---

## 2. Adaptive 6-Destination Information Architecture

1. **Home (`/home`)**: Minimal academic hub (*Continue Learning*, *Recent Conversations*, *My Subjects*, *Recent Materials*, *Quick Actions*).
2. **AI Assistant (`/ai`)**: Full ChatGPT-style conversation workspace with slide-out searchable history drawer, streaming markdown, multi-material scoping, and expandable citations.
3. **My Materials (`/library`)**: Folder hierarchy, subject filtering, processing status badges (`Indexed`, `Indexing`, `Failed`), multi-select, and integrated PDF/Note viewer.
4. **Study Tools (`/tools`)**: Unified hub for material-grounded **Summaries**, **Flashcards (SM-2)**, **Practice Quizzes**, and **Important Questions**.
5. **Study Planner (`/planner`)**: Exam countdowns, milestone schedules, and daily spaced-repetition due queues.
6. **Settings (`/profile` & `/settings`)**: Scholar profile, Theme selector (Dark / Light / System), AI model/key preferences, Storage & Sync, Privacy Center.

---

## 3. Reusable Components (`lib/core/design/widgets/`)

- `StudyModeBadge` — Persistent grounding indicator pill.
- `CitationChip` & `CitationEvidenceCard` — Expandable source reference chips with inline passage preview and PDF page deep-linking.
- `PromptSuggestionCard` — Clean empty-state starter cards.
- `CodeBlockMarkdownBuilder` & `MathMarkdownPreprocessor` — Technical code and math rendering for study answers.
