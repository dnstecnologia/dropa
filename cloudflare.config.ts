export default {
  accountId: "133cd8d0acd60b5e4ffac1211a8d4f9f",
  worker: {
    name: "dropa",
    compatibilityDate: "2026-11-30",
    compatibilityFlags: ["nodejs_compat"],
    entrypoint: "./cloudflare/worker.mjs",
    workersDev: true,
    assets: {
      htmlHandling: "auto-trailing-slash",
      notFoundHandling: "none",
      runWorkerFirst: false,
    },
    env: {
      ASSETS: { type: "assets" },
    },
    observability: {
      enabled: true,
      logs: {
        enabled: true,
        headSamplingRate: 1,
      },
      traces: {
        enabled: true,
        headSamplingRate: 0.01,
      },
    },
  },
};
