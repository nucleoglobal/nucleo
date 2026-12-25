export type OrganizationState = "pending" | "active" | "suspended" | "closed";
export type MembershipState = "invited" | "active" | "revoked" | "suspended";
export type OrganizationRole = "owner" | "administrator" | "manager" | "agent" | "assistant" | "finance";

// This information must come from a verified session and a fresh DB query
// on the server, not from client-supplied role or org data.
export interface AuthorizationContext {
  authenticatedUserId: string | null;
  membership: {
    userId: string;
    organizationId: string;
    organizationState: OrganizationState;
    state: MembershipState;
    role: OrganizationRole;
  } | null;
}

export type AccessDecision = { allowed: true } | {
  allowed: false;
  reason: "unauthenticated" | "no_active_membership" | "wrong_organization" | "organization_unavailable" | "insufficient_role";
};

export function requireOrganizationAccess(context: AuthorizationContext, targetOrganizationId: string): AccessDecision {
  if (!context.authenticatedUserId) return { allowed: false, reason: "unauthenticated" };
  const membership = context.membership;
  if (!membership || membership.state !== "active" || membership.userId !== context.authenticatedUserId) {
    return { allowed: false, reason: "no_active_membership" };
  }
  if (membership.organizationId !== targetOrganizationId) return { allowed: false, reason: "wrong_organization" };
  if (membership.organizationState !== "active" && membership.organizationState !== "pending") {
    return { allowed: false, reason: "organization_unavailable" };
  }
  return { allowed: true };
}

// Initial read policy only; this does not confer grants or modify memberships.
export function requireTeamRead(context: AuthorizationContext, targetOrganizationId: string): AccessDecision {
  const access = requireOrganizationAccess(context, targetOrganizationId);
  if (!access.allowed) return access;
  const role = context.membership?.role;
  return role === "owner" || role === "administrator" ? { allowed: true } : { allowed: false, reason: "insufficient_role" };
}
