# Known gaps

A gap (something that cannot be done yet, or a proposed decision the code does not follow) has a line here. Delete the
line and every mention of the gap in the commit that fixes it.

- [ ] The shared checks of [my-ai-project-setup](https://github.com/shahryarjb/my-ai-project-setup) (its Credo checks and the
  usage-rules links) are not here yet;
  then `docs/guardrails.md` gets their rows.
- [ ] The older source files have no SPDX header, so `reuse lint` does not pass (hard rule 17). No workflow runs it.
- [ ] The usage rules and the skills do not describe contracts (`callback`, `translate:`, `using:`), which 0.1.12 added.
- [ ] No test runs the installer a second time (`docs/agents/testing.md`).
