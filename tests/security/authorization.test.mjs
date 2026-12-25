import test from "node:test";
import assert from "node:assert/strict";
import { requireOrganizationAccess, requireTeamRead } from "../../apps/web/src/lib/authorization.ts";

const context = (overrides = {}) => ({
  authenticatedUserId: "user-a",
  membership: { userId: "user-a", organizationId: "org-a", organizationState: "active", state: "active", role: "owner", ...overrides },
});

test("owner can read own organization and team", () => {
  assert.deepEqual(requireOrganizationAccess(context(), "org-a"), { allowed: true });
  assert.deepEqual(requireTeamRead(context(), "org-a"), { allowed: true });
});
test("organization isolation even when caller is an owner", () => {
  assert.deepEqual(requireOrganizationAccess(context(), "org-b"), { allowed: false, reason: "wrong_organization" });
  assert.equal(requireTeamRead(context(), "org-b").allowed, false);
});
test("unauthenticated and mismatched identities fail closed", () => {
  assert.equal(requireOrganizationAccess({ authenticatedUserId: null, membership: null }, "org-a").allowed, false);
  assert.equal(requireOrganizationAccess(context({ userId: "user-b" }), "org-a").allowed, false);
});
test("revoked or suspended memberships never authorize", () => {
  for (const state of ["revoked", "suspended", "invited"]) {
    assert.equal(requireOrganizationAccess(context({ state }), "org-a").allowed, false);
  }
});
test("closed or suspended organizations are not available", () => {
  for (const organizationState of ["suspended", "closed"]) {
    assert.equal(requireOrganizationAccess(context({ organizationState }), "org-a").allowed, false);
  }
});
test("agents read own scope but not entire team", () => {
  assert.equal(requireOrganizationAccess(context({ role: "agent" }), "org-a").allowed, true);
  assert.deepEqual(requireTeamRead(context({ role: "agent" }), "org-a"), { allowed: false, reason: "insufficient_role" });
});
