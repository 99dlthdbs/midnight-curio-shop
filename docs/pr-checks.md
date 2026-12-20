# PR checks

The `PR checks` workflow checks the pull request's merge result using a standard GitHub-hosted Ubuntu runner. If the result contains the game project, it builds `default.project.json` with Rojo 7.4.4 and runs the rules, mocked server persistence, mixed-version, client recovery, local customer arrival, prompt replacement, counter visibility, representative refresh, feedback sizing, preview rotation, and layout tests with Lune 0.8.9. It also runs the shop geometry test with Python. Both release archives are checked against pinned SHA-256 hashes. A missing project file, rules module, or rules test in a partial project fails detection.

The detection job resolves the first parent of the exact merge commit under test and checks that parent for existing project files. It does not rely on the pull request event's base SHA, which can be older than that merge parent. A missing or non-merge commit fails the detection job.

The original `main` contains only documentation: when the project file, `src`, and `tests` are all absent from both the tested merge parent and the merge result, the build-and-test job is explicitly **skipped**. Detection succeeding in that case does not mean that a build or test ran. If any of those paths exists in the tested parent, removing the entire project fails detection; otherwise, all three required files must be present in a project. This workflow does not run the Roblox Studio smoke or play tests, which need Studio.

The workflow runs on PR open, head update, reopening, or editing the base. An existing PR needs a new applicable event after its merge result first includes this workflow; adding it to `main` does not update another PR's head branch. In particular, a PR whose base is another feature branch will not pick up the workflow from `main` until that base or its head contains it, or the PR is retargeted to a base that does. The workflow has no branch protection configuration; repository maintainers can configure required checks after considering the explicitly skipped no-project case.

The mixed-version test uses the server and rules copied from main commit `84c55057f4f81ce40b8fd1d09e9362a881d04e77` as fixtures. The test uses an in-memory store and does not exercise a published DataStore or live servers.

The compatible rollback candidate fixtures are copied from commit `3c85f856fb8147bfc2304ad6c406af735522b906`. They exercise the same server and rules as the pinned baseline, not a different tested fix or a deployed rollback.
