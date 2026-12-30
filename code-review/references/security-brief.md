# Security Review Brief

Find where this change lets someone do, see, or exhaust something they should not.

## Process

1. Read the removed lines first. When a check was removed or moved, find the line that still gives the same guarantee on every path to the protected operation.
2. For each new or changed entry point (route, handler, server action, job, webhook, command), list the controls it needs before you read its body, such as login, permission on this object, CSRF protection, or input limits. Then find the line that applies each one, and compare it with sibling entry points. A missing control leaves no suspicious line to notice.
3. Follow untrusted input to where it is used, and read the helpers that handle it, even unchanged ones. A helper's name does not prove what it does. Data that another user stored earlier is still untrusted.
4. Try to disprove each candidate. Look for a control that already stops it in callers, middleware, route definitions, wrappers, and the installed version's framework defaults. Report it only if you can name who attacks, what they control or receive, the path, the missing control, and what they gain.
5. Before you finish, check that you reached a decision on every changed file, including CI, config, and dependency files.

## Easy to miss

- **Fields, not just objects**: access to a record does not grant every field. Check what is sent to the browser, including props passed to client components, and which fields a request can write.
- **Shared caches**: a cached response, render array, or memoized call whose key or cache contexts do not separate people who may see different data.
- **Alternate paths**: the same operation reached through another route, format, API version, bulk action, or direct server action call. Hidden UI protects nothing, and middleware protects only the paths it matches.
- **Names in queries**: placeholders protect values, not a column or operator chosen by the request. Even without injection, sorting or filtering by a hidden column reveals its values.
- **Failure paths**: a check that throws, times out, or gets an empty value, and then allows the action.
- **Access that outlives its removal**: queued jobs, sessions, and cached decisions that keep working after a permission is revoked.
- **Secrets**: credentials added to code, logs, build output, or browser code. The fix includes rotating the credential, because deleting it does not undo the exposure.
- **CI and dependencies**: untrusted pull request code, caches, or artifacts reaching a job that has secrets or write access.

## What counts

- Do not report a missing extra layer when another control already gives the same guarantee, or a gain for someone already trusted with it.
- Set severity by what the attacker gains and how easily. If you could not check a step, such as a dependency's behaviour, still report the finding and name that step in Evidence. Do not lower the severity for it or move it to the checks you could not run.
