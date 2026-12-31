// Browser access is restricted to the ABLA GitHub Pages production origin and explicitly approved preview origins.
export const ABLA_ALLOWED_ORIGINS = new Set([
  "https://owmenhomeslimited-png.github.io",
  "https://abla-assessment-preview-ohliop6i7-tonma1.vercel.app",
  "https://abla-assessment-preview-74up28f9j-tonma1.vercel.app",
  "https://abla-assessment-preview-tonma1.vercel.app",
  "https://abla-assessment-preview-lz1i9n91a-tonma1.vercel.app",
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
