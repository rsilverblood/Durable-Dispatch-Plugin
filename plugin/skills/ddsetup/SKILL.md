---
name: ddsetup
description: Sets up Durable Dispatch with you step by step. It checks Windows and the Claude app, shows every setting, and changes only what you allow. It finds a setup that is there already and keeps its values. With the word short, it asks one question.
argument-hint: "[short]"
disable-model-invocation: true
---

The user wants the setup of Durable Dispatch. Below, `D` is the folder `../durable-dispatch` (from the folder of this file). Paths that start with `references/` or `scripts/` are in `D`. This command is also the request of the user to propose the line for the instructions.

**With `short` at the end of this text**, or with words that mean it: read only `D/references/install.md`, and follow its part "The short setup".

**Without it:**
1. Read `D/references/all-settings.md` and `D/references/install.md` in one message.
2. Follow `all-settings.md`.

**In both ways, look first and ask later:** a computer that has a setup already keeps all its values, and the user answers nothing twice (`D/references/install.md`, "A setup that is there already").

What the user added: $ARGUMENTS
