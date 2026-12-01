---
description: Auto-discover feature code, trace flows via live device/emulator logs or simulated execution (success/failure), and log results into app-test-flow.md without creating test files.
---

1. Load `skills/flow-verification/SKILL.md`.
2. Identify the target flow to verify (e.g., Authentication, Task Creation/Filtering, Profile, Notifications/Settings). If the user did not specify the target flow, prompt them to specify the screen or flow.
3. Execute the 3-step verification pipeline in `skills/flow-verification/SKILL.md`:
   - **Step 1: Auto-Discover Feature Code & Sub-Flows**: Search `lib/` for screens, providers, repositories, and services related to the requested feature. Map out each user action and button handler.
   - **Step 2: Runtime vs. Simulated Trace**: Check for live device/emulator logs if available; otherwise perform a line-by-line simulated code trace using one valid sample (success path) and one invalid sample (failure path).
   - **Step 3: Document to `app-test-flow.md`**: Create or append findings under a dedicated flow heading (e.g., `## Authentication Flow`) in `app-test-flow.md` at project root. Never create test files in `test/` or modify production code.
4. Output a concise summary of the verified flow and point the user to `app-test-flow.md`.
