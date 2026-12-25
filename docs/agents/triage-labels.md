# Triage labels

| Role | Label | On the tracker |
|---|---|---|
| Needs triage | `needs-triage` | no |
| Needs more information | `needs-info` | no |
| Ready for an agent | `ready-for-agent` | no |
| Ready for a human | `ready-for-human` | no |
| Won't fix | `Note:Wontfix` | yes |

Do not create a label: ask the owner, and keep the question as an open row in `FRICTION.md`. Until then an issue carries its kind and its triage state is said in a comment.

The kinds here are `Kind:Bug`, `Kind:Documentation`, `Kind:Enhancement`, `Kind:Question`, `Kind: Refactor` (with a space),
`Kind:Suggestion` and `Kind:Testing`; `Kind:Duplicate` and `Kind:Invalid` close one, and `Level:CoreTeam` is for the core team. `dependencies`,
`github_actions` and `elixir` are for Dependabot's PRs.
