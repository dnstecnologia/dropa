const crypto = require("crypto");

/**
 * Normalizes money values in numeric or Brazilian R$ string format into a safe float.
 */
function parseMoney(value) {
  if (value === undefined || value === null) return 0.0;
  if (typeof value === "number") return Number.isNaN(value) ? 0.0 : value;
  let clean = String(value).replace("R$", "").replace(/\s/g, "").trim();
  if (clean.includes(",") && clean.includes(".")) {
    clean = clean.replace(/\./g, "").replace(",", ".");
  } else if (clean.includes(",")) {
    clean = clean.replace(",", ".");
  }
  const parsed = parseFloat(clean);
  return Number.isNaN(parsed) ? 0.0 : parsed;
}

/**
 * Normalizes answers/codes consistently across submission and stored challenge targets.
 */
function normalizeAnswer(str) {
  if (str === undefined || str === null) return "";
  return String(str)
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toUpperCase()
    .replace(/[^A-Z0-9\s]/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}

/**
 * Computes player league tier from cumulative XP.
 */
function getLeagueByXP(xp) {
  if (xp >= 6001) return "Lenda";
  if (xp >= 3001) return "Diamante";
  if (xp >= 1501) return "Ouro";
  if (xp >= 501) return "Prata";
  return "Bronze";
}

/**
 * Generates an unguessable claim token used for winner compare-and-verify locks.
 */
function generateClaimToken(userId) {
  const rand = crypto.randomBytes(6).toString("hex");
  return `${String(userId || "u")}_${Date.now()}_${rand}`;
}

/**
 * Builds a strict private ACL (owner read-only, no public access).
 */
function buildPrivateAcl(ParseLib, userId) {
  const acl = new ParseLib.ACL();
  acl.setPublicReadAccess(false);
  acl.setPublicWriteAccess(false);
  if (userId) {
    acl.setReadAccess(userId, true);
  }
  acl.setWriteAccess(userId || "", false);
  return acl;
}

/**
 * Creates and persists a private-ACL Transaction record.
 * Returns the saved Transaction or null if logging fails when throwOnError is false.
 */
async function createPrivateTransaction(
  ParseLib,
  { user, type, amount, description, status = "completed", extra = {}, throwOnError = false }
) {
  try {
    const Transaction = ParseLib.Object.extend("Transaction");
    const tx = new Transaction();
    tx.set("type", type);
    tx.set("amount", Number(parseMoney(amount).toFixed(2)));
    tx.set("description", description || type);
    tx.set("status", status);
    tx.set("user", user);
    Object.keys(extra).forEach((k) => {
      if (extra[k] !== undefined) {
        tx.set(k, extra[k]);
      }
    });
    tx.setACL(buildPrivateAcl(ParseLib, user.id));
    await tx.save(null, { useMasterKey: true });
    return tx;
  } catch (err) {
    if (throwOnError) throw err;
    console.error(`[createPrivateTransaction:${type}]`, err.message || err);
    return null;
  }
}

/**
 * Validates event availability, idempotent subscription state, and balance sufficiency.
 * Throws Parse.Error on invalid states or insufficient funds.
 */
function validateEventSubscription(ParseLib, event, user, eventId) {
  const status = event.get("status");
  const modStatus = event.get("moderationStatus");
  if (status !== "open") {
    throw new ParseLib.Error(
      ParseLib.Error.SCRIPT_FAILED,
      "Este evento não está aberto para novas inscrições."
    );
  }
  if (modStatus === "rejected" || modStatus === "suspended") {
    throw new ParseLib.Error(
      ParseLib.Error.OPERATION_FORBIDDEN,
      "Este evento está temporariamente indisponível."
    );
  }

  const userEvents = user.get("events") || {};
  if (userEvents[eventId]) {
    return { alreadySubscribed: true, ticketPrice: 0.0, currentBalance: parseMoney(user.get("balance")) };
  }

  const ticketPrice = Number(Math.max(0, parseMoney(event.get("price"))).toFixed(2));
  const currentBalance = Number(parseMoney(user.get("balance")).toFixed(2));
  if (ticketPrice > 0 && currentBalance < ticketPrice) {
    throw new ParseLib.Error(
      ParseLib.Error.SCRIPT_FAILED,
      `Saldo insuficiente (R$ ${ticketPrice.toFixed(2)}) para se inscrever neste evento.`
    );
  }

  return { alreadySubscribed: false, ticketPrice, currentBalance };
}

/**
 * Validates withdrawal amount rules server-side (min R$ 5,00 and balance check).
 */
function validateWithdrawalAmount(ParseLib, rawAmount, currentBalance, minWithdrawal = 5.0) {
  const numAmount = Number(parseMoney(rawAmount).toFixed(2));
  if (!Number.isFinite(numAmount) || numAmount <= 0) {
    throw new ParseLib.Error(ParseLib.Error.INVALID_QUERY, "Valor de saque inválido.");
  }
  if (numAmount < minWithdrawal) {
    throw new ParseLib.Error(
      ParseLib.Error.VALIDATION_ERROR,
      `O valor mínimo para saque é de R$ ${minWithdrawal.toFixed(2).replace(".", ",")}.`
    );
  }
  const safeBalance = Number(parseMoney(currentBalance).toFixed(2));
  if (numAmount > safeBalance) {
    throw new ParseLib.Error(
      ParseLib.Error.VALIDATION_ERROR,
      "Saldo insuficiente para o saque solicitado."
    );
  }
  return numAmount;
}

const SECRET_ENIGMA_FIELDS = [
  "code",
  "acceptedAnswers",
  "compassCoords",
  "arCoords",
  "mapCoords",
  "radarCoords",
  "claimToken",
];

/**
 * Removes sensitive fields from a serialized JSON Enigma object.
 */
function sanitizeEnigmaJson(json) {
  if (!json || typeof json !== "object") return json;
  SECRET_ENIGMA_FIELDS.forEach((f) => {
    delete json[f];
  });
  return json;
}

/**
 * Unsets sensitive fields on a live Parse.Object Enigma instance.
 */
function sanitizeEnigmaObject(enigma) {
  if (!enigma || typeof enigma.unset !== "function") return;
  SECRET_ENIGMA_FIELDS.forEach((f) => {
    enigma.unset(f);
  });
}

/**
 * Masks hint object fields when the player has not purchased a paid hint.
 */
function maskLockedHintJson(json, seqOrder) {
  const safeOrder = seqOrder ?? json.order ?? 1;
  json.order = safeOrder;
  json.title = `Pergaminho #${safeOrder}`;
  json.data = null;
  json.text = null;
  json.contentUrl = null;
  json.description = "Pista bloqueada. Adquira para desvendar este segredo.";
  return json;
}

/**
 * Returns a privacy-preserving bucketed distance label (rounded to 100m / >=150m floor)
 * so players can prioritize nearby chests without allowing coordinate triangulation.
 */
function formatApproxDistanceBucket(distanceKm) {
  if (distanceKm === null || distanceKm === undefined || Number.isNaN(distanceKm) || distanceKm < 0) {
    return { approxDistanceMeters: null, approxDistanceLabel: null };
  }
  const rawMeters = distanceKm * 1000;
  if (rawMeters <= 150) {
    return { approxDistanceMeters: 150, approxDistanceLabel: "< 150m" };
  }
  if (rawMeters < 1000) {
    const bucketMeters = Math.ceil(rawMeters / 100) * 100;
    return { approxDistanceMeters: bucketMeters, approxDistanceLabel: `~${bucketMeters}m` };
  }
  const roundedKm = Number(distanceKm.toFixed(1));
  return {
    approxDistanceMeters: Math.round(roundedKm * 1000),
    approxDistanceLabel: `~${roundedKm.toFixed(1)} km`,
  };
}

/**
 * Strips non-digits from CPF.
 */
function normalizeCpf(value) {
  if (value === undefined || value === null) return "";
  return String(value).replace(/\D/g, "");
}

/**
 * Formats an 11-digit CPF as 000.000.000-00.
 */
function formatCpf(value) {
  const clean = normalizeCpf(value);
  if (clean.length !== 11) return clean;
  return `${clean.slice(0, 3)}.${clean.slice(3, 6)}.${clean.slice(6, 9)}-${clean.slice(9, 11)}`;
}

/**
 * Validates Brazilian CPF digits (length 11, not all repeated digits, valid mod-11 check digits).
 */
function isValidCpf(value) {
  const clean = normalizeCpf(value);
  if (clean.length !== 11) return false;
  if (/^(\d)\1{10}$/.test(clean)) return false;

  const digits = clean.split("").map((d) => parseInt(d, 10));
  let sum = 0;
  for (let i = 0; i < 9; i++) sum += digits[i] * (10 - i);
  let d1 = (sum * 10) % 11;
  if (d1 === 10) d1 = 0;
  if (d1 !== digits[9]) return false;

  sum = 0;
  for (let i = 0; i < 10; i++) sum += digits[i] * (11 - i);
  let d2 = (sum * 10) % 11;
  if (d2 === 10) d2 = 0;
  return d2 === digits[10];
}

/**
 * Normalizes a Brazilian birth date string or Date to canonical DD/MM/YYYY if valid calendar date, else "".
 */
function normalizeBirthDate(value) {
  if (value === undefined || value === null) return "";
  let day;
  let month;
  let year;

  if (value instanceof Date && !Number.isNaN(value.getTime())) {
    day = value.getUTCDate();
    month = value.getUTCMonth() + 1;
    year = value.getUTCFullYear();
  } else {
    const raw = String(value).trim();
    if (!raw) return "";
    let match = raw.match(/^(\d{1,2})[\/\-](\d{1,2})[\/\-](\d{4})$/);
    if (match) {
      day = parseInt(match[1], 10);
      month = parseInt(match[2], 10);
      year = parseInt(match[3], 10);
    } else {
      match = raw.match(/^(\d{4})-(\d{2})-(\d{2})/);
      if (match) {
        year = parseInt(match[1], 10);
        month = parseInt(match[2], 10);
        day = parseInt(match[3], 10);
      } else {
        const digits = raw.replace(/\D/g, "");
        if (digits.length === 8) {
          day = parseInt(digits.slice(0, 2), 10);
          month = parseInt(digits.slice(2, 4), 10);
          year = parseInt(digits.slice(4, 8), 10);
        } else {
          return "";
        }
      }
    }
  }

  const currentYear = new Date().getUTCFullYear();
  if (year < 1900 || year > currentYear || month < 1 || month > 12 || day < 1 || day > 31) {
    return "";
  }
  const dt = new Date(Date.UTC(year, month - 1, day));
  if (
    dt.getUTCFullYear() !== year ||
    dt.getUTCMonth() !== month - 1 ||
    dt.getUTCDate() !== day
  ) {
    return "";
  }
  return `${String(day).padStart(2, "0")}/${String(month).padStart(2, "0")}/${year}`;
}

/**
 * Normalizes account privilege scope into 'admin', 'creator', or 'player'.
 */
function normalizeAccountScope(role, isAdmin) {
  const cleanRole = String(role || "").trim().toLowerCase();
  if (isAdmin === true || cleanRole === "admin" || cleanRole === "administrador") {
    return "admin";
  }
  if (cleanRole === "creator") {
    return "creator";
  }
  return "player";
}

/**
 * Enforces immutability of CPF and Birth Date once set on an existing account.
 */
function assertImmutableIdentityFields(ParseLib, { isNew, oldCpf, newCpf, oldBirthDate, newBirthDate }) {
  if (isNew) return;
  const cleanOldCpf = normalizeCpf(oldCpf);
  const cleanNewCpf = normalizeCpf(newCpf);
  if (cleanOldCpf && cleanNewCpf !== cleanOldCpf) {
    throw new ParseLib.Error(
      ParseLib.Error.OPERATION_FORBIDDEN,
      "O CPF não pode ser alterado após a criação da conta."
    );
  }
  const normOldBirth = normalizeBirthDate(oldBirthDate);
  const normNewBirth = normalizeBirthDate(newBirthDate);
  if (normOldBirth && normNewBirth !== normOldBirth) {
    throw new ParseLib.Error(
      ParseLib.Error.OPERATION_FORBIDDEN,
      "A data de nascimento não pode ser alterada após a criação da conta."
    );
  }
}

/**
 * Resolves and enforces mandatory Pix withdrawal solely via the account's registered CPF.
 */
function resolveMandatoryPixCpf(ParseLib, user, requestedPixKey, requestedPixType) {
  const scope = normalizeAccountScope(user.get("role"), user.get("isAdmin"));
  let registeredCpf = normalizeCpf(user.get("cpf"));
  if (!registeredCpf && scope === "player") {
    const usernameDigits = normalizeCpf(user.get("username"));
    if (isValidCpf(usernameDigits)) {
      registeredCpf = usernameDigits;
    }
  }
  if (!isValidCpf(registeredCpf)) {
    throw new ParseLib.Error(
      ParseLib.Error.VALIDATION_ERROR,
      "Sua conta precisa ter um CPF válido cadastrado para realizar saques via Pix."
    );
  }

  if (requestedPixType !== undefined && requestedPixType !== null && String(requestedPixType).trim() !== "") {
    if (String(requestedPixType).trim().toUpperCase() !== "CPF") {
      throw new ParseLib.Error(
        ParseLib.Error.VALIDATION_ERROR,
        "Saques via Pix são permitidos exclusivamente utilizando o CPF cadastrado na conta."
      );
    }
  }

  if (requestedPixKey !== undefined && requestedPixKey !== null && String(requestedPixKey).trim() !== "") {
    if (normalizeCpf(requestedPixKey) !== registeredCpf) {
      throw new ParseLib.Error(
        ParseLib.Error.VALIDATION_ERROR,
        "A chave Pix informada deve ser obrigatoriamente o CPF titular da conta."
      );
    }
  }

  return { pixKey: registeredCpf, pixKeyType: "CPF" };
}

/**
 * Normalizes a creator Instagram handle (accepts '@user', 'user', or instagram.com URL).
 * Returns canonical '@handle' when valid, or '' if empty/invalid.
 */
function normalizeInstagramHandle(value) {
  if (value === undefined || value === null) return "";
  let clean = String(value).trim();
  clean = clean.replace(/^https?:\/\/(www\.)?instagram\.com\//i, "");
  clean = clean.split("?")[0].split("/")[0].trim();
  clean = clean.replace(/^@+/, "").trim();
  if (!clean) return "";
  if (!/^[A-Za-z0-9._]{2,30}$/.test(clean) || !/[A-Za-z0-9]/.test(clean)) {
    return "";
  }
  return `@${clean}`;
}

/**
 * Normalizes a referral code into canonical 'ENIGMA-XXXXXX' uppercase format.
 * Returns '' if empty or malformed.
 */
function normalizeReferralCode(raw) {
  if (raw === undefined || raw === null) return "";
  let clean = String(raw).trim().toUpperCase().replace(/\s+/g, "");
  if (!clean) return "";
  if (!clean.startsWith("ENIGMA-")) {
    clean = `ENIGMA-${clean}`;
  }
  const suffix = clean.slice("ENIGMA-".length);
  if (!/^[A-Z0-9]{4,20}$/.test(suffix)) return "";
  return clean;
}

/**
 * Resolves a referrer by code (exact indexed match with recent-user ID prefix fallback),
 * blocks self-referrals (same ID, linked creator, or same CPF), and atomically grants
 * the R$ 2,00 + 50 XP welcome bonus + private transactions to both users.
 */
async function resolveAndApplyReferralBonus(
  ParseLib,
  { newUser, referralCode, strict = false }
) {
  const canonical = normalizeReferralCode(referralCode);
  if (!canonical) {
    if (strict) {
      throw new ParseLib.Error(
        ParseLib.Error.INVALID_QUERY,
        "Código de indicação inválido ou obrigatório."
      );
    }
    return { applied: false, reason: "empty" };
  }

  if (newUser.get("referredBy")) {
    if (strict) {
      throw new ParseLib.Error(
        ParseLib.Error.SCRIPT_FAILED,
        "Você já utilizou um código de indicação anteriormente."
      );
    }
    return { applied: false, reason: "already_referred" };
  }

  const rawId = canonical.slice("ENIGMA-".length);

  let referrer = await new ParseLib.Query(ParseLib.User)
    .equalTo("referralCode", canonical)
    .first({ useMasterKey: true });

  if (!referrer) {
    const userQuery = new ParseLib.Query(ParseLib.User);
    userQuery.descending("createdAt");
    userQuery.limit(1000);
    const recentUsers = await userQuery.find({ useMasterKey: true });
    referrer = recentUsers.find(
      (u) =>
        u &&
        u.id &&
        (u.id.toUpperCase() === rawId || u.id.toUpperCase().startsWith(rawId))
    );
  }

  if (!referrer) {
    if (strict) {
      throw new ParseLib.Error(
        ParseLib.Error.OBJECT_NOT_FOUND,
        "Código de indicação não encontrado ou inválido."
      );
    }
    return { applied: false, reason: "not_found" };
  }

  const newCpf = normalizeCpf(newUser.get("cpf"));
  const refCpf = normalizeCpf(referrer.get("cpf"));
  const sameLinkedAccount =
    (newUser.get("linkedCreatorId") &&
      newUser.get("linkedCreatorId") === referrer.id) ||
    (referrer.get("linkedCreatorId") &&
      referrer.get("linkedCreatorId") === newUser.id);

  if (
    referrer.id === newUser.id ||
    sameLinkedAccount ||
    (newCpf && refCpf && newCpf === refCpf)
  ) {
    if (strict) {
      throw new ParseLib.Error(
        ParseLib.Error.SCRIPT_FAILED,
        "Você não pode indicar a si mesmo!"
      );
    }
    return { applied: false, reason: "self_referral" };
  }

  const canonicalReferrerCode =
    referrer.get("referralCode") ||
    `ENIGMA-${referrer.id.substring(0, 6).toUpperCase()}`;
  const bonusAmount = 2.0;

  const currentRefereeBalance = parseMoney(newUser.get("balance"));
  newUser.set(
    "balance",
    Number((currentRefereeBalance + bonusAmount).toFixed(2))
  );
  newUser.set("referredBy", referrer.id);
  newUser.set("referralCodeApplied", canonicalReferrerCode);
  newUser.set("xp", (newUser.get("xp") || 0) + 50);
  await newUser.save(null, { useMasterKey: true });

  if (typeof referrer.fetch === "function") {
    await referrer.fetch({ useMasterKey: true });
  }
  if (!referrer.get("referralCode")) {
    referrer.set("referralCode", canonicalReferrerCode);
  }
  const currentReferrerBalance = parseMoney(referrer.get("balance"));
  referrer.set(
    "balance",
    Number((currentReferrerBalance + bonusAmount).toFixed(2))
  );
  referrer.set("xp", (referrer.get("xp") || 0) + 50);
  referrer.set("referralsCount", (referrer.get("referralsCount") || 0) + 1);
  await referrer.save(null, { useMasterKey: true });

  await createPrivateTransaction(ParseLib, {
    user: newUser,
    type: "bonus",
    amount: bonusAmount,
    description: `Bônus Convite de Amigo (${canonicalReferrerCode})`,
    extra: { referrerId: referrer.id },
  });

  await createPrivateTransaction(ParseLib, {
    user: referrer,
    type: "bonus",
    amount: bonusAmount,
    description: `Bônus por Indicar Amigo (${newUser.get("name") || "Novo Jogador"})`,
    extra: { refereeId: newUser.id },
  });

  return {
    applied: true,
    bonusGranted: bonusAmount,
    referrerId: referrer.id,
    referralCode: canonicalReferrerCode,
  };
}

module.exports = {
  parseMoney,
  normalizeAnswer,
  getLeagueByXP,
  generateClaimToken,
  buildPrivateAcl,
  createPrivateTransaction,
  validateEventSubscription,
  validateWithdrawalAmount,
  sanitizeEnigmaJson,
  sanitizeEnigmaObject,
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
};
