const test = require("node:test");
const assert = require("node:assert/strict");

const {
  parseMoney,
  normalizeAnswer,
  getLeagueByXP,
  generateClaimToken,
  buildPrivateAcl,
  validateEventSubscription,
  validateWithdrawalAmount,
  sanitizeEnigmaJson,
  maskLockedHintJson,
  formatApproxDistanceBucket,
} = require("../../b4a-cloud/cloud/security_helpers.js");

class FakeParseError extends Error {
  constructor(code, message) {
    super(message);
    this.code = code;
  }
}

const FakeParse = {
  Error: Object.assign(FakeParseError, {
    INVALID_QUERY: 102,
    VALIDATION_ERROR: 142,
    SCRIPT_FAILED: 141,
    OPERATION_FORBIDDEN: 119,
  }),
  ACL: class FakeACL {
    constructor() {
      this.publicRead = true;
      this.publicWrite = true;
      this.reads = {};
      this.writes = {};
    }
    setPublicReadAccess(v) {
      this.publicRead = v;
    }
    setPublicWriteAccess(v) {
      this.publicWrite = v;
    }
    setReadAccess(id, v) {
      this.reads[id] = v;
    }
    setWriteAccess(id, v) {
      this.writes[id] = v;
    }
  },
};

function makeFakeObj(data) {
  return {
    get: (k) => data[k],
  };
}

test("parseMoney handles Brazilian currency strings, numbers and nulls", () => {
  assert.equal(parseMoney("R$ 1.250,50"), 1250.5);
  assert.equal(parseMoney("29,90"), 29.9);
  assert.equal(parseMoney(15), 15);
  assert.equal(parseMoney(null), 0);
  assert.equal(parseMoney("abc"), 0);
});

test("normalizeAnswer strips accents, punctuation and normalizes case", () => {
  assert.equal(normalizeAnswer(" Relíquia-Sagrada! 2026 "), "RELIQUIA SAGRADA 2026");
  assert.equal(normalizeAnswer(null), "");
});

test("getLeagueByXP classifies tiers consistently", () => {
  assert.equal(getLeagueByXP(0), "Bronze");
  assert.equal(getLeagueByXP(501), "Prata");
  assert.equal(getLeagueByXP(1501), "Ouro");
  assert.equal(getLeagueByXP(3001), "Diamante");
  assert.equal(getLeagueByXP(6001), "Lenda");
});

test("buildPrivateAcl disables public access and grants owner read-only", () => {
  const acl = buildPrivateAcl(FakeParse, "user123");
  assert.equal(acl.publicRead, false);
  assert.equal(acl.publicWrite, false);
  assert.equal(acl.reads.user123, true);
  assert.equal(acl.writes.user123, false);
});

test("validateEventSubscription enforces open status, balance and idempotency", () => {
  const paidEvent = makeFakeObj({ status: "open", moderationStatus: "approved", price: 25.0 });
  const poorUser = makeFakeObj({ balance: 10.0, events: {} });
  assert.throws(
    () => validateEventSubscription(FakeParse, paidEvent, poorUser, "ev1"),
    /Saldo insuficiente/
  );

  const richUser = makeFakeObj({ balance: 50.0, events: {} });
  const ok = validateEventSubscription(FakeParse, paidEvent, richUser, "ev1");
  assert.equal(ok.alreadySubscribed, false);
  assert.equal(ok.ticketPrice, 25.0);

  const alreadyUser = makeFakeObj({ balance: 0, events: { ev1: { currentPhase: 1 } } });
  const idem = validateEventSubscription(FakeParse, paidEvent, alreadyUser, "ev1");
  assert.equal(idem.alreadySubscribed, true);
  assert.equal(idem.ticketPrice, 0);

  const closedEvent = makeFakeObj({ status: "closed", moderationStatus: "approved", price: 0 });
  assert.throws(
    () => validateEventSubscription(FakeParse, closedEvent, richUser, "ev2"),
    /não está aberto/
  );
});

test("validateWithdrawalAmount enforces R$ 5,00 minimum and balance bounds", () => {
  assert.throws(() => validateWithdrawalAmount(FakeParse, 0, 100), /inválido/);
  assert.throws(() => validateWithdrawalAmount(FakeParse, 4.99, 100), /mínimo para saque/);
  assert.throws(() => validateWithdrawalAmount(FakeParse, 150, 100), /Saldo insuficiente/);
  assert.equal(validateWithdrawalAmount(FakeParse, "25,50", 100), 25.5);
});

test("sanitizeEnigmaJson removes all secret answers, tool coords and claim tokens", () => {
  const payload = {
    id: "en1",
    title: "Baú Central",
    code: "SECRET123",
    acceptedAnswers: ["SECRET"],
    compassCoords: "-6.0, -49.0",
    arCoords: "-6.0, -49.0",
    mapCoords: "-6.0, -49.0",
    radarCoords: "-6.0, -49.0",
    claimToken: "u1_123_abc",
  };
  const clean = sanitizeEnigmaJson(payload);
  assert.equal(clean.id, "en1");
  assert.equal(clean.code, undefined);
  assert.equal(clean.acceptedAnswers, undefined);
  assert.equal(clean.compassCoords, undefined);
  assert.equal(clean.arCoords, undefined);
  assert.equal(clean.mapCoords, undefined);
  assert.equal(clean.radarCoords, undefined);
  assert.equal(clean.claimToken, undefined);
});

test("maskLockedHintJson scrubs secret title, url, text and data", () => {
  const masked = maskLockedHintJson(
    {
      title: "Perto da fonte luminosa",
      data: "Olhe atrás da estátua",
      text: "Segredo extra",
      contentUrl: "https://cdn/secret.mp3",
      description: "Segredo",
    },
    2
  );
  assert.equal(masked.order, 2);
  assert.equal(masked.title, "Pergaminho #2");
  assert.equal(masked.data, null);
  assert.equal(masked.text, null);
  assert.equal(masked.contentUrl, null);
});

test("formatApproxDistanceBucket buckets distances safely without exact triangulation", () => {
  assert.deepEqual(formatApproxDistanceBucket(0.08), {
    approxDistanceMeters: 150,
    approxDistanceLabel: "< 150m",
  });
  assert.deepEqual(formatApproxDistanceBucket(0.32), {
    approxDistanceMeters: 400,
    approxDistanceLabel: "~400m",
  });
  assert.deepEqual(formatApproxDistanceBucket(2.43), {
    approxDistanceMeters: 2400,
    approxDistanceLabel: "~2.4 km",
  });
  assert.deepEqual(formatApproxDistanceBucket(null), {
    approxDistanceMeters: null,
    approxDistanceLabel: null,
  });
});

test("generateClaimToken generates distinct unique tokens", () => {
  const t1 = generateClaimToken("userA");
  const t2 = generateClaimToken("userA");
  assert.notEqual(t1, t2);
  assert.ok(t1.startsWith("userA_"));
});
