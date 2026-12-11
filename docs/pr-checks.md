# PR checks

The `PR checks` workflow checks the pull request's merge result using a standard GitHub-hosted Ubuntu runner. If the result contains the game project, it builds `default.project.json` with Rojo 7.4.4 and runs `tests/CurioRules.test.luau` with Lune 0.8.9. Both release archives are checked against pinned SHA-256 hashes. A missing project file, rules module, or rules test in a partial project fails detection.

The original `main` contains only documentation: when the project file, `src`, and `tests` are all absent, the build-and-test job is explicitly **skipped**. Detection succeeding in that case does not mean that a build or test ran. Once game files are introduced, all three required files must be present. This workflow does not run the Roblox Studio smoke or play tests, which need Studio.

The workflow runs on PR open, head update, reopening, or editing the base. An existing PR needs a new applicable event after its merge result first includes this workflow; adding it to `main` does not update another PR's head branch. In particular, a PR whose base is another feature branch will not pick up the workflow from `main` until that base or its head contains it, or the PR is retargeted to a base that does. The workflow has no branch protection configuration; repository maintainers can configure required checks after considering the explicitly skipped no-project case.
