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
};
