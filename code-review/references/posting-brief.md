# Posting Brief

Post the comments in your prompt to the PR/MR exactly as written. Do not edit their text, except to add the heading described under Failures, and do not post anything else.

Write each comment body to its own file outside the repo first. Bodies contain backticks and `suggestion` blocks, which break when quoted on the command line.

## GitHub

1. Get the head commit: `gh pr view <number> --json headRefOid,url`.
2. Post each file comment on the new-side line:
   `gh api repos/{owner}/{repo}/pulls/<number>/comments -F body=@<body-file> -f commit_id=<headRefOid> -f path=<path> -F line=<line> -f side=RIGHT`
3. Post the summary last: `gh pr comment <number> --body-file <body-file>`.

## GitLab

1. Post each file comment on the new-side line:
   `glab mr note create <iid> --file <path> --line <line> < <body-file>`
2. Post the summary last: `glab mr note create <iid> < <body-file>`.

## Failures

- If a comment is rejected because its line is not in the PR/MR diff, add its path and line as a bold heading at the top of the body, such as **`src/cart/CartService.php:88`**, followed by a blank line. Then post it as a general comment instead (`gh pr comment` or `glab mr note create` without `--file`). The heading is needed because a general comment does not show a location.
- If a post fails for any other reason, stop and do not retry. A retry after a request that actually succeeded posts a duplicate, and duplicates cannot be taken back quietly.

Return, for each comment in order: its `path:line` and the posted URL, or the error and whether anything after it was posted.
