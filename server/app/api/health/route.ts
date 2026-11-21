import { NextResponse } from "next/server";
import { mockMode, MODEL } from "@/lib/ai";

export const dynamic = "force-dynamic";

export function GET() {
  return NextResponse.json({
    ok: true,
    mode: mockMode() ? "sample" : "claude",
    model: MODEL,
    sharedLimits: !!(process.env.UPSTASH_REDIS_REST_URL && process.env.UPSTASH_REDIS_REST_TOKEN),
  });
}
