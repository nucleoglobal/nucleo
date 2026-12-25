import { getPublicHealth } from "../../../lib/foundation";

export function GET() {
  return Response.json(getPublicHealth(), {
    headers: { "Cache-Control": "no-store" },
  });
}
