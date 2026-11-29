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
  normalizeCpf,
  formatCpf,
  isValidCpf,
  normalizeBirthDate,
  normalizeAccountScope,
  assertImmutableIdentityFields,
  resolveMandatoryPixCpf,
  normalizeInstagramHandle,
  normalizeReferralCode,
  resolveAndApplyReferralBonus,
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

test("CPF normalization, formatting and mod-11 validation reject invalid CPFs", () => {
  assert.equal(normalizeCpf("529.982.247-25"), "52998224725");
  assert.equal(formatCpf("52998224725"), "529.982.247-25");
  assert.equal(isValidCpf("529.982.247-25"), true);
  assert.equal(isValidCpf("111.111.111-11"), false);
  assert.equal(isValidCpf("52998224726"), false);
  assert.equal(isValidCpf("12345"), false);
});

test("normalizeBirthDate validates calendar dates and formats DD/MM/YYYY", () => {
  assert.equal(normalizeBirthDate("5/3/1995"), "05/03/1995");
  assert.equal(normalizeBirthDate("1995-03-05"), "05/03/1995");
  assert.equal(normalizeBirthDate("05031995"), "05/03/1995");
  assert.equal(normalizeBirthDate("29/02/2000"), "29/02/2000");
  assert.equal(normalizeBirthDate("29/02/2001"), "");
  assert.equal(normalizeBirthDate("31/04/1998"), "");
  assert.equal(normalizeBirthDate("01/01/2099"), "");
});

test("normalizeAccountScope keeps player, creator and admin separated", () => {
  assert.equal(normalizeAccountScope("player", false), "player");
  assert.equal(normalizeAccountScope("creator", false), "creator");
  assert.equal(normalizeAccountScope("player", true), "admin");
  assert.equal(normalizeAccountScope("administrador", false), "admin");
});

test("assertImmutableIdentityFields blocks changing CPF or birthDate after creation", () => {
  assert.doesNotThrow(() =>
    assertImmutableIdentityFields(FakeParse, {
      isNew: false,
      oldCpf: "529.982.247-25",
      newCpf: "52998224725",
      oldBirthDate: "05/03/1995",
      newBirthDate: "5/3/1995",
    })
  );

  assert.throws(
    () =>
      assertImmutableIdentityFields(FakeParse, {
        isNew: false,
        oldCpf: "52998224725",
        newCpf: "39053344705",
        oldBirthDate: "05/03/1995",
        newBirthDate: "05/03/1995",
      }),
    /CPF não pode ser alterado/
  );

  assert.throws(
    () =>
      assertImmutableIdentityFields(FakeParse, {
        isNew: false,
        oldCpf: "52998224725",
        newCpf: "52998224725",
        oldBirthDate: "05/03/1995",
        newBirthDate: "06/03/1995",
      }),
    /data de nascimento não pode ser alterada/
  );
});

test("resolveMandatoryPixCpf forces account CPF only and blocks non-CPF or third-party keys", () => {
  const validUser = makeFakeObj({
    role: "player",
    cpf: "529.982.247-25",
  });

  assert.deepEqual(resolveMandatoryPixCpf(FakeParse, validUser, null, null), {
    pixKey: "52998224725",
    pixKeyType: "CPF",
  });
  assert.deepEqual(
    resolveMandatoryPixCpf(FakeParse, validUser, "529.982.247-25", "CPF"),
    { pixKey: "52998224725", pixKeyType: "CPF" }
  );

  assert.throws(
    () => resolveMandatoryPixCpf(FakeParse, validUser, "user@email.com", "EMAIL"),
    /exclusivamente utilizando o CPF/
  );
  assert.throws(
    () => resolveMandatoryPixCpf(FakeParse, validUser, "39053344705", "CPF"),
    /CPF titular da conta/
  );

  const userWithoutCpf = makeFakeObj({ role: "player", username: "invalid", cpf: "" });
  assert.throws(
    () => resolveMandatoryPixCpf(FakeParse, userWithoutCpf, "", "CPF"),
    /CPF válido cadastrado/
  );
});

test("normalizeInstagramHandle normalizes handles and URLs and rejects invalid values", () => {
  assert.equal(normalizeInstagramHandle("@o_enigma.oficial"), "@o_enigma.oficial");
  assert.equal(normalizeInstagramHandle("o_enigma.oficial"), "@o_enigma.oficial");
  assert.equal(
    normalizeInstagramHandle("https://www.instagram.com/o.enigma_2026/?igsh=xyz"),
    "@o.enigma_2026"
  );
  assert.equal(normalizeInstagramHandle(""), "");
  assert.equal(normalizeInstagramHandle("@@@"), "");
  assert.equal(normalizeInstagramHandle("nome com espaco"), "");
  assert.equal(normalizeInstagramHandle(".."), "");
});

test("normalizeReferralCode canonicalizes ENIGMA codes", () => {
  assert.equal(normalizeReferralCode("abc123"), "ENIGMA-ABC123");
  assert.equal(normalizeReferralCode("  enigma-xyz987  "), "ENIGMA-XYZ987");
  assert.equal(normalizeReferralCode(""), "");
  assert.equal(normalizeReferralCode("a"), "");
});

test("resolveAndApplyReferralBonus credits referrer + referee and blocks self-referral by CPF", async () => {
  const savedTx = [];
  function makeMutableUser(id, initial) {
    const data = { ...initial };
    return {
      id,
      get: (k) => data[k],
      set: (k, v) => {
        data[k] = v;
      },
      fetch: async () => {},
      save: async () => {},
      _data: data,
    };
  }

  const referrer = makeMutableUser("REF123456", {
    name: "Indicador",
    cpf: "52998224725",
    balance: 10,
    xp: 100,
    referralsCount: 0,
    referralCode: "ENIGMA-REF123",
  });
  const referee = makeMutableUser("NEW654321", {
    name: "Convidado",
    cpf: "39053344705",
    balance: 0,
    xp: 0,
  });

  const MockParse = {
    Error: FakeParse.Error,
    ACL: FakeParse.ACL,
    User: class MockUser {},
    Object: {
      extend: () =>
        class MockTx {
          constructor() {
            this._data = {};
          }
          set(k, v) {
            this._data[k] = v;
          }
          setACL(a) {
            this._acl = a;
          }
          async save() {
            savedTx.push(this);
          }
        },
    },
    Query: class MockQuery {
      equalTo(_k, val) {
        this._val = val;
        return this;
      }
      descending() {
        return this;
      }
      limit() {
        return this;
      }
      async first() {
        return this._val === "ENIGMA-REF123" ? referrer : null;
      }
      async find() {
        return [referrer];
      }
    },
  };

  const res = await resolveAndApplyReferralBonus(MockParse, {
    newUser: referee,
    referralCode: "ENIGMA-REF123",
    strict: false,
  });

  assert.equal(res.applied, true);
  assert.equal(res.bonusGranted, 2);
  assert.equal(referee.get("balance"), 2);
  assert.equal(referee.get("xp"), 50);
  assert.equal(referee.get("referredBy"), "REF123456");
  assert.equal(referrer.get("balance"), 12);
  assert.equal(referrer.get("xp"), 150);
  assert.equal(referrer.get("referralsCount"), 1);
  assert.equal(savedTx.length, 2);

  const sameCpfUser = makeMutableUser("DUP999", {
    cpf: "529.982.247-25",
    balance: 0,
    xp: 0,
  });
  await assert.rejects(
    () =>
      resolveAndApplyReferralBonus(MockParse, {
        newUser: sameCpfUser,
        referralCode: "ENIGMA-REF123",
        strict: true,
      }),
    /indicar a si mesmo/
  );
});
