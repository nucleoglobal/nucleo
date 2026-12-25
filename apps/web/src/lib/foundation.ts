export const foundation = Object.freeze({
  name: "Núcleo",
  version: "0.1.0",
  status: "local-foundation",
} as const);

// The health endpoint intentionally exposes no credentials, tenant data,
// provider settings or diagnostics.
export function getPublicHealth() {
  return { status: "ok" as const, application: foundation.name };
}
