# Profile: <host>/<owner>/<repo>

File name: `~/correspondence/profiles/<host>__<owner>__<repo>.md`. Written only for a case May opened, from the repository's own files, and re-read when its default branch has moved. Every line names the file and commit it was taken from; "not found" is a valid entry, a guess is not.

- Reference clone: ~/upstream-clones/<host>/<owner>/<repo>, created and fetched by the liaison: anonymous https, fetch only, push URL disabled
- Default / base branch: <name> at <commit>, read <UTC>
- Profile written by: <subagent | case session>, <UTC>, for case <case directory name>

## Contribution rules found

| File | Commit | What it requires |
|---|---|---|
| CONTRIBUTING* / HACKING | | |
| SECURITY.md | | |
| PR / issue templates | | |
| .editorconfig / .clang-format / other formatter config | | |
| CI configuration | | |

## How they take changes

- Pull requests, mailed patches, or "describe it and we apply it": <which; source>
- Issue first, or patch directly: <which; source>

## Commit form

Taken from their last ~30 commits on the files we touch (`git log` in the clone).

- Subject: <prefix style, case, length, full stop>
- Body: <wrapped at; what it explains>
- Issue reference form: <e.g. "Fixes #N", "Closes: ...", none>
- Trailers they use: <list>

## Sign-off

- DCO / `Signed-off-by`: required | customary | absent. Source: <file:line or commits>
- An agent never adds `Signed-off-by` for an AI, and never for May on its own initiative. If it is required and missing, a patch gets `REVISE` with the finding "May adds it himself, directs it, or decides not to send".

## AI policy and trailer

- Their stated policy: <quote with file and commit, or "none found">
- Trailer form they use or ask for: <form, or "none">
- Our trailer here: `Assisted-by: LLM <model/tool>` unless May chose another form for this repository. May's choice, if any: <form> (May, <UTC>, <where he said it>)

## Code style on the touched files

- Indentation, braces, naming, logging calls: <observed, with file:line examples>
- Formatter or linter they run: <command; source>

## Tests and CI they expect

- <command or job>; source: <file>
- Tests they require that we cannot run: <name, or none>

## Security channel

- <address or form>; confirmed from: <file and commit, or URL>

## Lessons from earlier cases

Dated one-line notes about this repository; general lessons go to `profiles/GENERAL.md`.
- <UTC date>: <lesson>
