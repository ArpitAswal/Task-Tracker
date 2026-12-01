---
name: flow-verification
description: Discovers feature code automatically, traces flows via live emulator/device logs when available or simulated code execution on success/failure, and appends results by flow heading into app-test-flow.md without creating test files.
---

# App Flow Verification Workflow

Trace requested features or recent bug fixes end-to-end, write the results under flow-specific headings in `app-test-flow.md`, and keep the codebase free of generated test files.

## Strict Constraints
- **No Test Files**: Never create or modify files in `test/` or `integration_test/`.
- **No Production Code Edits**: Do not modify application source code during verification; only document observed/traced behavior and bugs found.
- **Consolidated Report File**: Write and update `app-test-flow.md` (at the project root unless another path is specified), organizing each tested flow under its own clear heading (e.g., `## Authentication Flow`, `## Profile Setup Flow`, `## Settings Flow`). When adding a new flow later, append/update its section without wiping unrelated flow sections.

## Step 1: Auto-Discover Feature Code & Sub-Flows
1. Search the project source tree (such as `lib/` for Flutter/Dart) for files, providers/ViewModels/controllers, repositories, services, and UI screens related to the requested flow (e.g., authentication).
2. Identify every sub-flow and button/action handler within that feature (e.g., sign up, login, forgot password, password change, sign out).

## Step 2: Check Live Runtime vs. Simulated Code Trace
1. **Live Device / Emulator Check (Preferred When Possible)**: Check if a connected emulator/device, running app session, runtime logs, or runtime inspection tools are available and safe to use. If a button tap or action can be observed/recorded on a live device/emulator, capture the actual runtime steps, state changes, and logs/errors.
2. **Simulated Code-Path Trace (Fallback When Live Execution Isn't Possible)**: If no live device/emulator/runtime tool is available or safe to run, pick **one valid sample** (e.g., realistic name, `akjsbj@gmail.com`, valid credentials) and **one invalid sample** (e.g., malformed/empty input, wrong credentials, or missing/failed state) and step line-by-line through the discovered code:
   - **Success / Valid Path**: Trace validation, state updates, service/repository/API/DB calls, and UI/navigation behavior on success.
   - **Failure / Invalid Path**: Trace validation guards, error catching/mapping, user feedback/messages, state resets, and edge cases (empty state, double-tap, null/offline/error states).

## Step 3: Write to `app-test-flow.md`
1. Create or update `app-test-flow.md` with a top-level title and a dedicated heading per flow (for example, `## Authentication Flow`, `## Profile Setup Flow`, `## Settings Flow`).
2. Inside each flow section, record:
   - **Mode Used**: Live emulator/device trace or simulated code trace (and why).
   - **Discovered Files & Sub-Flows**: Relevant source files and user actions traced.
   - **Test Inputs & Scenario Walkthrough**: Real tap/log observations or valid vs. invalid step-by-step code traces on success and failure.
   - **Findings & Edge Cases**: Confirmed behavior, potential bugs/gaps (with `file:line` references), and recommended fixes (without editing production code).
3. Reply in chat with a brief summary of what was added/updated in `app-test-flow.md`.
