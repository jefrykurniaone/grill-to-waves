# Releasing

Versions follow SemVer and are tagged `vX.Y.Z`. Before 1.0.0, a minor release may change the rules or
the installers' flags, and its `CHANGELOG.md` entry says what to do after updating. Each GitHub
Release carries `install.sh` and `install.ps1` whose default `--ref` is that release's tag.

To cut one:

1. On a branch, add a `## vX.Y.Z — <date>` heading at the top of `CHANGELOG.md`, above the dated
   entries it ships, with a summary under it: that section becomes the release notes. Merge it
   through a pull request.
2. Tag the merge commit on `main` with a lightweight tag and push the tag:

   ```bash
   git switch main && git pull
   git tag vX.Y.Z
   git push origin vX.Y.Z
   ```

`.github/workflows/release.yml` then runs CI and publishes the release as latest, with the notes and
both stamped installers. It stops before publishing on an annotated tag (a shallow clone of one warns
that it is not a commit), on a tag off `main`, and on a missing or empty `CHANGELOG.md` section.
`bash .github/scripts/prepare-release.sh vX.Y.Z dist` previews the notes and installers locally.
