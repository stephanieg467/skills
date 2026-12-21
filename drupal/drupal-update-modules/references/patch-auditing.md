# Patch auditing

Commands below omit the `lando`/`ddev` prefix chosen in Step 1; add it.

## Check the plugin version first

Read the `cweagans/composer-patches` version in `composer.lock`. Patches are listed in the file named by `extra.patches-file` or `extra.composer-patches.patches-file`, usually `composer.patches.json`, or inline under `extra.patches`.

- **v1:** a patch that fails prints `Could not apply patch! Skipping.` and Composer still exits successfully, unless `extra.composer-exit-on-patch-failure` is true. Search the update output for that line; a clean exit does not mean every patch applied.
- **v2:** a patch that fails stops Composer. Applied patches are recorded in `patches.lock.json`. After changing the patch list, run `composer patches-relock` to rewrite the lock file, then `composer patches-repatch` to reapply. Commit both files.

## For each failing patch

1. **Check whether the fix shipped.** Read the patched code in the newly installed package (`web/modules/contrib/<project>`, `web/core`, or `vendor/`). An issue marked fixed may land in a later release, so read the code rather than the issue status. If the fix is present, remove the patch entry and delete its file from `patches/`.
2. **Look for an upstream replacement.** Use the issue number in the patch description or filename to find a newer patch or merge request that targets the new version. Save it to `patches/` instead of pointing at the merge request URL, because that URL's content changes with every push. Put the issue number, and the MR number and commit when there is one, in the description.
3. **Otherwise reroll it.** Work in a disposable clone of the project checked out at the new release tag (`git clone https://git.drupalcode.org/project/<project>.git`, then `git checkout <tag>`), not in the installed package directory. Composer owns that directory, and resetting it discards the other patches applied there. Apply with `git apply --3way`; a full clone has the history it needs. If that fails, use `git apply --reject` and resolve the `.rej` hunks by hand. Check that `git diff` holds only the intended change. Save it as `patches/<project>-<issue>-<short-description>.patch`.
4. **Verify.** Rerun the Composer command and confirm every patch applied. On v1, that means no `Skipping` line.

If a local patch has no upstream issue, suggest the user run `/drupalorg-contrib` to file one.

Report each patch you removed, replaced, or rerolled, with the reason.
