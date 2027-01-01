import { describe, expect, test } from "bun:test";
import { MAX_SUBJECT_LENGTH, problemWith, subjectOf } from "./validate-commit-msg.ts";

describe("problemWith", () => {
  test("accepts a subject with an AddOn scope", () => {
    expect(problemWith("feat(lustre): add a trillion gem to the arrows")).toBeNull();
    expect(problemWith("fix(lbug): keep the bug button in place after a reload")).toBeNull();
    expect(problemWith("feat(sundry): keep a list of trades")).toBeNull();
    expect(problemWith("feat(tandem)!: drop the old saved settings")).toBeNull();
  });

  test("accepts shared scopes and no scope", () => {
    expect(problemWith("ci(repo): check pull request titles")).toBeNull();
    expect(problemWith("docs: explain the combat queue")).toBeNull();
    expect(problemWith("chore(agents): add the taint auditor")).toBeNull();
  });

  test("refuses unknown scopes, capitals, periods and long subjects", () => {
    expect(problemWith("feat(bug): old scope")).not.toBeNull();
    expect(problemWith("feat(media): add a font")).not.toBeNull();
    expect(problemWith("feat(lustre): Add a border")).not.toBeNull();
    expect(problemWith("fix(tandem): stop the flicker.")).not.toBeNull();
    expect(problemWith(`docs: ${"a".repeat(MAX_SUBJECT_LENGTH)}`)).not.toBeNull();
    expect(problemWith("added a thing")).not.toBeNull();
  });

  test("lets Git's own subjects through", () => {
    expect(problemWith("Merge branch 'main' into feature")).toBeNull();
    expect(problemWith('Revert "feat(lustre): add a trillion gem to the arrows"')).toBeNull();
    expect(problemWith("fixup! feat(lustre): add a trillion gem to the arrows")).toBeNull();
  });

  test("lets Dependabot's own subjects through, and no one else's capital", () => {
    expect(problemWith("ci: Bump the actions group with 2 updates")).toBeNull();
    expect(problemWith("build(deps): Bump rumdl from 0.4.1 to 0.4.4")).toBeNull();
    expect(problemWith("feat(lustre): Bump the glow")).not.toBeNull();
  });
});

describe("subjectOf", () => {
  test("skips comments and blank lines", () => {
    expect(subjectOf("# comment\n\nfeat(lbug): glow\n\nbody")).toBe("feat(lbug): glow");
  });
});
