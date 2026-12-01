const PORTAL_ROOTS = ["/studio", "/admin", "/cliente"];

function resolveFallbackPath(pathname) {
  for (const prefix of PORTAL_ROOTS) {
    if (pathname === prefix || pathname.startsWith(`${prefix}/`)) {
      return `${prefix}/index.html`;
    }
  }
  return "/index.html";
}

function isLikelyStaticFile(pathname) {
  const lastSegment = pathname.split("/").pop() || "";
  return /\.[a-z0-9]{1,8}$/i.test(lastSegment);
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const accept = request.headers.get("accept") || "";
    const isHtmlNav =
      request.method === "GET" &&
      (accept.includes("text/html") || !isLikelyStaticFile(url.pathname));

    if (!isHtmlNav) {
      return new Response("Not Found", { status: 404 });
    }

    const fallbackPath = resolveFallbackPath(url.pathname);
    console.log(
      JSON.stringify({
        event: "spa_fallback",
        method: request.method,
        path: url.pathname,
        target: fallbackPath,
      })
    );

    const targetUrl = new URL(fallbackPath, url.origin);
    const assetResponse = await env.ASSETS.fetch(
      new Request(targetUrl.toString(), {
        method: "GET",
        headers: request.headers,
      })
    );

    const headers = new Headers(assetResponse.headers);
    headers.set("Cache-Control", "no-store");
    return new Response(assetResponse.body, {
      status: assetResponse.status,
      statusText: assetResponse.statusText,
      headers,
    });
  },
};
