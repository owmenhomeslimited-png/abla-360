// Browser access is restricted to the ABLA GitHub Pages production origin.
export const ABLA_ALLOWED_ORIGINS = new Set([
  "https://owmenhomeslimited-png.github.io",
]);

export function isAllowedOrigin(req: Request): boolean {
  const origin = req.headers.get("Origin");
  // Non-browser callers still require the function's normal authentication.
  return !origin || ABLA_ALLOWED_ORIGINS.has(origin);
}

export function corsHeaders(req: Request): HeadersInit {
  const origin = req.headers.get("Origin");
  return {
    ...(origin && ABLA_ALLOWED_ORIGINS.has(origin) ? { "Access-Control-Allow-Origin": origin } : {}),
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-retry-count, traceparent, tracestate, baggage",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Access-Control-Max-Age": "86400",
    "Vary": "Origin",
  };
}
