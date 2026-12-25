# Glossary

One word for one thing.

| Word | Meaning |
|---|---|
| Project | the app that uses this library; the CMS is one of many |
| Section, block | `guardedstruct do … end` |
| Guarded module | a module with such a block; it has `builder/1` |
| Builder | `builder/1` and `builder/2`: from a map to `{:ok, struct}` or `{:error, list}` |
| Derive | the string in `derives:` that says how a value is sanitized and validated |
| Op | one step of a derive, such as `trim` or `max_len=80` |
| Validator | a function a field names in `validator:`; a main validator is the one of the whole block |
| Core keys | `auto`, `from`, `on` and `domain`: a value or a rule that comes from elsewhere in the input |
| Sub field | a nested block, which becomes a module of its own |
| Conditional field | one key with several possible shapes, tried in order |
| Derive extension | a module that adds ops of a project |
| Contract | a block with a `callback`: what a plugin module declares and must define |
| Auto wire | the option that adds our change to an Ash resource by itself |
