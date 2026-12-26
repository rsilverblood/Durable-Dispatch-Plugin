---
name: ddsetup
description: Sets up Durable Dispatch with you step by step. It checks Windows and the Claude app, shows every setting, and changes only what you allow. Also for a new look at the settings later. With the word short, it asks one question.
argument-hint: "[short]"
disable-model-invocation: true
---

The user wants the setup of Durable Dispatch. Below, `D` is the folder `../durable-dispatch` (from the folder of this file). Paths that start with `references/` or `scripts/` are in `D`. This command is also the request of the user to propose the line for the instructions.

**With `short` at the end of this text**, or with words that mean it: read only `D/references/install.md`, and follow its part "The short setup".

**Without it:**
1. Read `D/references/all-settings.md`, `D/references/install.md` and `../../SETUP.md` in one message.
2. Follow `all-settings.md`.

What the user added: $ARGUMENTS
