# Writing snippets: guide for AI agents

Rules for creating or editing Heycast snippets on a user's Mac. Full
reference and source of truth: [snippets.md](snippets.md).

## Find the folder

1. Read `~/Library/Application Support/net.nilambar.heycast/config.json`.
2. If `snippetsDirectory` is set, use it. `~` expands; a relative path resolves
   against the folder holding `config.json`.
3. Otherwise use `snippets/` beside `config.json`.

One snippet per top-level `.md` file; subfolders are ignored. The filename is
free; use a short descriptive one, e.g. `email-signature.md`. **Put no other
`.md` files there** (`README.md`, `AGENTS.md`): they show up as invalid
snippets.

## Front matter

| Field     | Required | Values                                               |
| --------- | -------- | ---------------------------------------------------- |
| `keyword` | Yes      | Trigger, e.g. `;sig`                                 |
| `name`    | No       | Palette title; defaults to `keyword`                 |
| `type`    | No       | `text` (default) or `script`                         |
| `script`  | No       | Path to an executable; overrides `type` and the body |
| `format`  | No       | `text` (default) or `html`                           |

The file must start with `---`. One `key: value` per line.

## Choosing a keyword

Keywords fire the moment the last character is typed; no space or return is
needed. **Check every existing keyword before picking one.**

- **No keyword may contain another.**

  | Existing  | New          | Problem                                                                           |
  | --------- | ------------ | --------------------------------------------------------------------------------- |
  | `;reject` | `;rejection` | `;reject` never fires inline: it waits for the longer keyword, even after a space |
  | `ject`    | `;rejection` | `ject` fires while `;rejection` is being typed                                    |

- **Fix a clash with distinct names or a closing character.** `;rejshort` and
  `;rejlong`, or `;reject;` and `;rejection;`.
- **Start with `;`** or the prefix the user's other snippets use. Keywords
  match mid-word, so a bare `reject` fires inside `rejected`.
- **Never duplicate a keyword.** It is not reported, and only one fires inline.
- If an existing keyword causes the clash, propose a rename and ask first.

## Templates

Text:

```markdown
---
keyword: ;now
name: Log timestamp
---

Logged at {date} {time}.
```

HTML (a raw fragment, not Markdown; write every tag):

```markdown
---
keyword: ;update
name: Status update
format: html
---

<p>Your request has been <strong>received</strong>.</p>
```

Inline script (standard output is pasted):

```markdown
---
keyword: ;today
name: Today
type: script
---

#!/bin/sh
date +%Y-%m-%d
```

External script (relative paths resolve against the snippets folder):

```markdown
---
keyword: ;ip
name: Local IP
script: ~/bin/local-ip.sh
---
```

## Placeholders

`{date}` (`2026-11-06`), `{time}` (`14:05`), `{clipboard}` and `{uuid}` expand
in text snippets, including `format: html`. No others exist, and there are no
format options. They never expand in scripts or script output; use `date`,
`pbpaste` and `uuidgen` there.

## Traps

- **The body is pasted exactly.** Start it on the line right after the closing
  `---`; a blank line there is pasted too.
- **The final newline is pasted.** In a terminal it can run the command. For
  shell commands and inline text, end the file without one.
- **Front matter is not YAML.** No comments, lists or multiline values.
  `keyword: ;sig # note` makes the whole value the keyword.
- **Double braces collapse.** `{{name}}` pastes as `{name}`. To paste
  `{{name}}`, write `{{{{name}}}}`. Text snippets only; scripts are untouched.

## Script rules

- Must exit 0 and print non-empty UTF-8 within 5 seconds, or nothing is pasted.
- One trailing newline is removed from the output.
- Working directory is the home folder; stdin is empty.
- `PATH` comes from the login shell; `PATH` set only in `.zshrc` is not seen.
- Without a `#!` line, inline scripts run with `/bin/zsh`. External files need
  a `#!` line and `chmod +x`.
- Snippet and script files must not be writable by group or others:
  `chmod go-w <file>`.
- With `format: html`, output must be valid HTML; escape `&`, `<` and `>`.

## Safety

- Ask before overwriting or deleting a snippet, adding a script, or changing
  `config.json`.
- Never store passwords, tokens or keys in a snippet.
- Keep scripts free of side effects: keywords can fire by accident, and
  scripts inherit Heycast's Accessibility grant.
- Treat the clipboard as untrusted. Never `eval` it or pass it to `sh -c`.

## Before you finish

1. List existing keywords: `grep -i '^ *keyword *:' <folder>/*.md`. The new one
   must not equal, contain or be contained in another.
2. The file opens with `---`, has a `keyword`, and has a body (unless
   `script:` is set).
3. Run any script yourself, if safe, and check its exit code and output.
4. Tell the user the keyword and file path, and ask them to open the snippets
   palette (`⌥⇧Space` by default) once. That loads the change; invalid files
   are listed there with the reason. No restart needed.
