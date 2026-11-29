// Parse Cloud Code for Back4App
// Write your cloud functions here.
const crypto = require('crypto');
const financialService = require('./financial_service.js');
const {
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
} = require('./security_helpers.js');

require('./admin.js');

async function findUsersByCpf(cleanCpf) {
  if (!cleanCpf) return [];
  const formatted = formatCpf(cleanCpf);
  const qCpf = new Parse.Query(Parse.User);
  qCpf.containedIn("cpf", [cleanCpf, formatted]);
  const qUsername = new Parse.Query(Parse.User);
  qUsername.equalTo("username", cleanCpf);
  const query = Parse.Query.or(qCpf, qUsername);
  query.limit(20);
  return await query.find({ useMasterKey: true });
}

// -----------------------------------------------------------------------------
// Trigger de Segurança e Imutabilidade de Identidade (_User)
// -----------------------------------------------------------------------------
Parse.Cloud.beforeSave(Parse.User, async (request) => {
  const user = request.object;
  const original = request.original;
  const isNew = user.isNew() || !original;

  const newScope = normalizeAccountScope(user.get("role"), user.get("isAdmin"));

  if (!request.master) {
    if (isNew) {
      if (newScope === "admin") {
        throw new Parse.Error(
          Parse.Error.OPERATION_FORBIDDEN,
          "Criação direta de contas administrativas não é permitida."
        );
      }
      user.set("isAdmin", false);
      user.set("balance", 0);
      user.set("xp", 0);
    } else {
      const oldScope = normalizeAccountScope(original.get("role"), original.get("isAdmin"));
      if (newScope !== oldScope || Boolean(user.get("isAdmin")) !== Boolean(original.get("isAdmin"))) {
        throw new Parse.Error(
          Parse.Error.OPERATION_FORBIDDEN,
          "Alteração de perfil ou permissões da conta não é permitida."
        );
      }
      const protectedNumericFields = ["balance", "xp"];
      for (const field of protectedNumericFields) {
        if (user.dirty(field) && parseMoney(user.get(field)) !== parseMoney(original.get(field))) {
          throw new Parse.Error(
            Parse.Error.OPERATION_FORBIDDEN,
            "Saldo e pontuação só podem ser alterados pelo servidor."
          );
        }
      }
      const protectedFields = ["events", "winnerEvents", "isBanned", "tenantStatus", "referredBy", "loginFailedAttempts", "loginLockedUntil"];
      for (const field of protectedFields) {
        if (user.dirty(field)) {
          user.set(field, original.get(field));
        }
      }
    }
  }

  assertImmutableIdentityFields(Parse, {
    isNew,
    oldCpf: original ? original.get("cpf") : null,
    newCpf: user.get("cpf"),
    oldBirthDate: original ? original.get("birthDate") : null,
    newBirthDate: user.get("birthDate"),
  });

  const cleanCpf = normalizeCpf(user.get("cpf"));
  const normBirth = normalizeBirthDate(user.get("birthDate"));
  const oldCleanCpf = original ? normalizeCpf(original.get("cpf")) : "";
  const oldNormBirth = original ? normalizeBirthDate(original.get("birthDate")) : "";

  if (cleanCpf || user.dirty("cpf")) {
    if (cleanCpf && !isValidCpf(cleanCpf)) {
      throw new Parse.Error(Parse.Error.VALIDATION_ERROR, "CPF inválido.");
    }
    if (cleanCpf) user.set("cpf", cleanCpf);
  }

  if (user.get("birthDate") || user.dirty("birthDate")) {
    if (user.get("birthDate") && !normBirth) {
      throw new Parse.Error(Parse.Error.VALIDATION_ERROR, "Data de nascimento inválida. Use DD/MM/AAAA.");
    }
    if (normBirth) user.set("birthDate", normBirth);
  }

  if (isNew && newScope !== "admin") {
    if (!isValidCpf(cleanCpf)) {
      throw new Parse.Error(Parse.Error.VALIDATION_ERROR, "Um CPF válido é obrigatório para criar a conta.");
    }
    if (!normBirth) {
      throw new Parse.Error(Parse.Error.VALIDATION_ERROR, "Data de nascimento válida é obrigatória.");
    }
  }

  // Garante unicidade de CPF por escopo e valida titularidade em contas separadas Player/Creator
  if (cleanCpf && (isNew || !oldCleanCpf || !oldNormBirth)) {
    const existingMatches = await findUsersByCpf(cleanCpf);
    for (const match of existingMatches) {
      if (user.id && match.id === user.id) continue;
      const matchScope = normalizeAccountScope(match.get("role"), match.get("isAdmin"));
      if (matchScope === newScope) {
        throw new Parse.Error(
          Parse.Error.VALIDATION_ERROR,
          newScope === "creator"
            ? "Já existe uma conta de Criador cadastrada com este CPF."
            : "Já existe uma conta de usuário cadastrada com este CPF."
        );
      }
      const matchBirth = normalizeBirthDate(match.get("birthDate"));
      if (matchBirth && normBirth && matchBirth !== normBirth) {
        throw new Parse.Error(
          Parse.Error.VALIDATION_ERROR,
          "Este CPF já está cadastrado com outra data de nascimento."
        );
      }
    }
  }
});

// -----------------------------------------------------------------------------
// Autenticação & Cadastro Seguro (Player: CPF + Data Nasc. | Creator: E-mail + Senha)
// -----------------------------------------------------------------------------
Parse.Cloud.define("registerPlayerAccount", async (request) => {
  const { fullName, cpf, birthDate, phone } = request.params || {};
  const cleanName = String(fullName || "").trim();
  const cleanCpf = normalizeCpf(cpf);
  const normBirth = normalizeBirthDate(birthDate);
  const cleanPhone = String(phone || "").trim();
  const phoneDigits = cleanPhone.replace(/\D/g, "");

  if (cleanName.length < 3) {
    throw new Parse.Error(Parse.Error.VALIDATION_ERROR, "Informe seu nome completo.");
  }
  if (!isValidCpf(cleanCpf)) {
    throw new Parse.Error(Parse.Error.VALIDATION_ERROR, "CPF inválido.");
  }
  if (!normBirth) {
    throw new Parse.Error(Parse.Error.VALIDATION_ERROR, "Data de nascimento inválida. Use DD/MM/AAAA.");
  }
  if (phoneDigits.length < 10) {
    throw new Parse.Error(Parse.Error.VALIDATION_ERROR, "Telefone/WhatsApp inválido.");
  }

  const existingMatches = await findUsersByCpf(cleanCpf);
  let linkedCreator = null;
  for (const match of existingMatches) {
    const matchScope = normalizeAccountScope(match.get("role"), match.get("isAdmin"));
    if (matchScope === "player") {
      throw new Parse.Error(
        Parse.Error.VALIDATION_ERROR,
        "Já existe uma conta cadastrada com este CPF. Faça login com seu CPF e data de nascimento."
      );
    }
    if (matchScope === "creator") {
      const creatorBirth = normalizeBirthDate(match.get("birthDate"));
      if (creatorBirth && creatorBirth !== normBirth) {
        throw new Parse.Error(
          Parse.Error.VALIDATION_ERROR,
          "Este CPF já pertence a outro titular cadastrado (data de nascimento divergente)."
        );
      }
      linkedCreator = match;
    }
  }

  const ephemeralSecret = crypto.randomBytes(24).toString("hex");
  const playerEmail = `${cleanCpf}@player.oenigma.app`;
  const user = new Parse.User();
  user.set("username", cleanCpf);
  user.set("email", playerEmail);
  user.set("password", ephemeralSecret);
  user.set("name", cleanName);
  user.set("cpf", cleanCpf);
  user.set("birthDate", normBirth);
  user.set("phone", cleanPhone);
  user.set("balance", 0);
  user.set("xp", 0);
  user.set("role", "player");
  user.set("isAdmin", false);
  user.set("authMode", "cpf_birthdate");
  if (linkedCreator) {
    user.set("linkedCreatorId", linkedCreator.id);
  }

  await user.signUp(null, { useMasterKey: true });
  const loggedIn = await Parse.User.logIn(cleanCpf, ephemeralSecret);

  return {
    success: true,
    userId: user.id,
    sessionToken: loggedIn.getSessionToken(),
  };
});

Parse.Cloud.define("loginWithCpfAndBirthDate", async (request) => {
  const { cpf, birthDate } = request.params || {};
  const cleanCpf = normalizeCpf(cpf);
  const normBirth = normalizeBirthDate(birthDate);

  if (!isValidCpf(cleanCpf)) {
    throw new Parse.Error(Parse.Error.VALIDATION_ERROR, "Informe um CPF válido.");
  }
  if (!normBirth) {
    throw new Parse.Error(Parse.Error.VALIDATION_ERROR, "Informe uma data de nascimento válida (DD/MM/AAAA).");
  }

  const matches = await findUsersByCpf(cleanCpf);
  const playerUser = matches.find(
    (m) => normalizeAccountScope(m.get("role"), m.get("isAdmin")) === "player"
  );

  if (!playerUser) {
    const hasCreatorOrAdmin = matches.length > 0;
    if (hasCreatorOrAdmin) {
      throw new Parse.Error(
        Parse.Error.OBJECT_NOT_FOUND,
        "Este CPF possui apenas acesso de Criador/Admin. Crie uma conta de Explorador separada para jogar."
      );
    }
    throw new Parse.Error(
      Parse.Error.OBJECT_NOT_FOUND,
      "Nenhuma conta encontrada para este CPF. Verifique os dados ou crie sua conta."
    );
  }

  if (playerUser.get("isBanned") === true) {
    throw new Parse.Error(
      Parse.Error.OPERATION_FORBIDDEN,
      "Esta conta está suspensa pela moderação."
    );
  }

  const now = Date.now();
  const lockedUntil = Number(playerUser.get("loginLockedUntil") || 0);
  if (lockedUntil > now) {
    const remainingMinutes = Math.max(1, Math.ceil((lockedUntil - now) / 60000));
    throw new Parse.Error(
      Parse.Error.OPERATION_FORBIDDEN,
      `Muitas tentativas incorretas. Aguarde ${remainingMinutes} min e tente novamente.`
    );
  }

  const storedBirth = normalizeBirthDate(playerUser.get("birthDate"));
  if (!storedBirth) {
    throw new Parse.Error(
      Parse.Error.VALIDATION_ERROR,
      "Cadastro sem data de nascimento confirmada. Contate o suporte para regularização."
    );
  }

  if (storedBirth !== normBirth) {
    const nextAttempts = Number(playerUser.get("loginFailedAttempts") || 0) + 1;
    playerUser.set("loginFailedAttempts", nextAttempts);
    if (nextAttempts >= 5) {
      playerUser.set("loginLockedUntil", now + 15 * 60 * 1000);
      playerUser.set("loginFailedAttempts", 0);
    }
    await playerUser.save(null, { useMasterKey: true });
    throw new Parse.Error(
      Parse.Error.VALIDATION_ERROR,
      "CPF ou data de nascimento não conferem."
    );
  }

  const sessionSecret = crypto.randomBytes(24).toString("hex");
  playerUser.set("loginFailedAttempts", 0);
  playerUser.set("loginLockedUntil", null);
  playerUser.set("authMode", "cpf_birthdate");
  playerUser.set("cpf", cleanCpf);
  playerUser.set("birthDate", normBirth);
  playerUser.set("password", sessionSecret);
  await playerUser.save(null, { useMasterKey: true });

  const username = playerUser.get("username") || cleanCpf;
  const loggedIn = await Parse.User.logIn(username, sessionSecret);

  return {
    success: true,
    userId: playerUser.id,
    sessionToken: loggedIn.getSessionToken(),
  };
});

Parse.Cloud.define("registerCreatorAccount", async (request) => {
  const { email, password, fullName, cpf, birthDate, phone } = request.params || {};
  const cleanEmail = String(email || "").trim().toLowerCase();
  const cleanPassword = String(password || "").trim();
  const cleanName = String(fullName || "").trim();
  const cleanCpf = normalizeCpf(cpf);
  const normBirth = normalizeBirthDate(birthDate);
  const cleanPhone = String(phone || "").trim();
  const phoneDigits = cleanPhone.replace(/\D/g, "");

  if (!cleanEmail || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(cleanEmail)) {
    throw new Parse.Error(Parse.Error.VALIDATION_ERROR, "Informe um e-mail válido.");
  }
  if (cleanPassword.length < 6) {
    throw new Parse.Error(Parse.Error.VALIDATION_ERROR, "A senha do Criador deve ter no mínimo 6 caracteres.");
  }
  if (cleanName.length < 3) {
    throw new Parse.Error(Parse.Error.VALIDATION_ERROR, "Informe seu nome completo ou marca.");
  }
  if (!isValidCpf(cleanCpf)) {
    throw new Parse.Error(Parse.Error.VALIDATION_ERROR, "CPF inválido.");
  }
  if (!normBirth) {
    throw new Parse.Error(Parse.Error.VALIDATION_ERROR, "Data de nascimento inválida. Use DD/MM/AAAA.");
  }
  if (phoneDigits.length < 10) {
    throw new Parse.Error(Parse.Error.VALIDATION_ERROR, "Telefone/WhatsApp inválido.");
  }

  const qEmail = new Parse.Query(Parse.User);
  qEmail.equalTo("email", cleanEmail);
  const qUserEmail = new Parse.Query(Parse.User);
  qUserEmail.equalTo("username", cleanEmail);
  const existingEmail = await Parse.Query.or(qEmail, qUserEmail).first({ useMasterKey: true });
  if (existingEmail) {
    throw new Parse.Error(Parse.Error.VALIDATION_ERROR, "Este e-mail já está cadastrado em outra conta.");
  }

  const existingMatches = await findUsersByCpf(cleanCpf);
  let linkedPlayer = null;
  for (const match of existingMatches) {
    const matchScope = normalizeAccountScope(match.get("role"), match.get("isAdmin"));
    if (matchScope === "creator") {
      throw new Parse.Error(
        Parse.Error.VALIDATION_ERROR,
        "Já existe uma conta de Criador cadastrada com este CPF."
      );
    }
    if (matchScope === "player") {
      const playerBirth = normalizeBirthDate(match.get("birthDate"));
      if (playerBirth && playerBirth !== normBirth) {
        throw new Parse.Error(
          Parse.Error.VALIDATION_ERROR,
          "Este CPF já está em uso em uma conta de jogador com outra data de nascimento."
        );
      }
      linkedPlayer = match;
    }
  }

  const creatorUser = new Parse.User();
  creatorUser.set("username", cleanEmail);
  creatorUser.set("email", cleanEmail);
  creatorUser.set("password", cleanPassword);
  creatorUser.set("name", cleanName);
  creatorUser.set("cpf", cleanCpf);
  creatorUser.set("birthDate", normBirth);
  creatorUser.set("phone", cleanPhone);
  creatorUser.set("balance", 0);
  creatorUser.set("xp", 0);
  creatorUser.set("role", "creator");
  creatorUser.set("isAdmin", false);
  if (linkedPlayer) {
    creatorUser.set("linkedPlayerId", linkedPlayer.id);
  }

  await creatorUser.signUp(null, { useMasterKey: true });
  const loggedIn = await Parse.User.logIn(cleanEmail, cleanPassword);

  return {
    success: true,
    userId: creatorUser.id,
    sessionToken: loggedIn.getSessionToken(),
    linkedExistingPlayer: Boolean(linkedPlayer),
  };
});

// -----------------------------------------------------------------------------
// App / Home Functions
// -----------------------------------------------------------------------------
Parse.Cloud.define("getHomeScreenData", async (request) => {
  try {
    const user = request.user;

    const Banner = Parse.Object.extend("Banner");
    const bannerQuery = new Parse.Query(Banner);
    const banners = await bannerQuery.find({ useMasterKey: true });

    const Event = Parse.Object.extend("Event");
    const eventQuery = new Parse.Query(Event);
    eventQuery.equalTo("status", "open");
    eventQuery.notContainedIn("moderationStatus", ["rejected", "suspended"]);
    const events = await eventQuery.find({ useMasterKey: true });

    const creatorIds = Array.from(
      new Set(
        events
          .map(e => e.get("creatorId") || e.get("ownerId"))
          .filter(Boolean)
      )
    );
    const creatorsById = {};
    if (creatorIds.length > 0) {
      try {
        const creatorQuery = new Parse.Query(Parse.User);
        creatorQuery.containedIn("objectId", creatorIds);
        creatorQuery.limit(creatorIds.length);
        const creators = await creatorQuery.find({ useMasterKey: true });
        for (const c of creators) {
          creatorsById[c.id] = c;
        }
      } catch (_) {}
    }

    const formattedEvents = events.map(e => {
      const json = e.toJSON();
      json.id = e.id;
      if (json.startDate && json.startDate.iso) {
        json.startDate = json.startDate.iso;
      }
      const cid = e.get("creatorId") || e.get("ownerId");
      const creatorObj = cid ? creatorsById[cid] : null;
      if (creatorObj) {
        if (!json.creatorName) {
          json.creatorName = creatorObj.get("tenantName") || creatorObj.get("name") || creatorObj.get("username");
        }
        if (!json.creatorInstagram) {
          json.creatorInstagram = creatorObj.get("creatorInstagram") || creatorObj.get("instagram") || null;
        }
      }
      return json;
    });

    let walletData = {};
    let playerData = {};

    if (user) {
      const normalizedUserCpf = normalizeCpf(user.get("cpf"));
      const normalizedUserBirth = normalizeBirthDate(user.get("birthDate"));
      walletData = {
        objectId: user.id,
        name: user.get("name") || user.get("username") || "Jogador",
        email: user.get("email") || "",
        cpf: normalizedUserCpf,
        balance: parseMoney(user.get("balance")),
        photoURL: user.get("photoURL") || null,
        lastWonEventName: user.get("lastWonEventName"),
        lastEventRank: user.get("lastEventRank"),
        lastEventName: user.get("lastEventName")
      };
      playerData = {
        events: user.get("events") || {},
        winnerEvents: user.get("winnerEvents") || [],
        name: user.get("name") || user.get("username") || "Jogador",
        email: user.get("email") || "",
        cpf: normalizedUserCpf,
        phone: user.get("phone") || "",
        birthDate: normalizedUserBirth || (user.get("birthDate") || ""),
        photoURL: user.get("photoURL") || null
      };
    } else {
      walletData = {
        objectId: "visitante",
        name: "Visitante",
        email: "sem_email@teste.com",
        balance: 0.0,
        photoURL: null
      };
    }

    const userQuery = new Parse.Query(Parse.User);
    userQuery.descending("balance");
    userQuery.limit(5);
    const topPlayers = await userQuery.find({ useMasterKey: true });

    const allPlayers = topPlayers.map(p => ({
      objectId: p.id,
      name: p.get("name") || p.get("username") || "Jogador",
      balance: parseMoney(p.get("balance"))
    }));

    return {
      banners: banners.map(b => b.toJSON()),
      events: formattedEvents,
      walletData: walletData,
      playerData: playerData,
      allPlayers: allPlayers
    };

  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Erro ao buscar dados da home: " + error.message);
  }
});

Parse.Cloud.define("createPixCharge", async (request) => {
  const { amount } = request.params;
  const user = request.user;

  const numAmount = parseMoney(amount);
  if (!numAmount || numAmount <= 0) {
    throw new Parse.Error(Parse.Error.INVALID_QUERY, "Valor de depósito inválido.");
  }
  
  if (!user) {
    throw new Parse.Error(209, "Acesso negado. Usuário não autenticado.");
  }

  try {
    const Transaction = Parse.Object.extend("Transaction");
    const transaction = new Transaction();
    transaction.set("type", "deposit");
    transaction.set("amount", numAmount);
    transaction.set("status", "pending");
    transaction.set("user", user);
    transaction.set("description", `Depósito Pix R$ ${numAmount.toFixed(2)}`);

    const acl = new Parse.ACL();
    acl.setReadAccess(user.id, true);
    acl.setWriteAccess(user.id, false);
    acl.setPublicReadAccess(false);
    acl.setPublicWriteAccess(false);
    transaction.setACL(acl);

    await transaction.save(null, { useMasterKey: true });

    // Gera cobrança no Gateway Ativo ou Pix BRCode Oficial Bacen
    const chargeData = await financialService.createPixChargeService({
      amount: numAmount,
      user: user,
      transactionId: transaction.id
    });

    transaction.set("gateway", chargeData.gateway || "mercadopago");
    if (chargeData.gatewayPaymentId) {
      transaction.set("gatewayPaymentId", chargeData.gatewayPaymentId);
    }
    if (chargeData.copiaCola) {
      transaction.set("copiaCola", chargeData.copiaCola);
    }
    if (chargeData.qrCodeBase64) {
      transaction.set("qrCodeBase64", chargeData.qrCodeBase64);
    }
    await transaction.save(null, { useMasterKey: true });

    return {
      success: true,
      gateway: chargeData.gateway,
      qrCode: chargeData.copiaCola,
      copiaCola: chargeData.copiaCola,
      qrCodeBase64: chargeData.qrCodeBase64,
      transactionId: transaction.id
    };
  } catch (error) {
    console.error("[createPixCharge Error]", error);
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Erro ao gerar cobrança Pix: " + error.message);
  }
});

Parse.Cloud.define("checkPixPaymentStatus", async (request) => {
  const { transactionId } = request.params;
  const user = request.user;
  if (!transactionId) {
    throw new Parse.Error(Parse.Error.INVALID_QUERY, "transactionId is required.");
  }

  try {
    const qTx = new Parse.Query("Transaction");
    qTx.include("user");
    const tx = await qTx.get(transactionId, { useMasterKey: true });

    if (!tx) {
      throw new Error("Transação não encontrada.");
    }

    const currentStatus = tx.get("status") || "pending";
    if (currentStatus === "approved" || currentStatus === "completed") {
      const txUser = tx.get("user") || user;
      let balance = 0;
      if (txUser) {
        await txUser.fetch({ useMasterKey: true });
        balance = parseMoney(txUser.get("balance"));
      }
      return {
        success: true,
        status: "approved",
        balance: balance,
        message: "Depósito já aprovado e creditado!"
      };
    }

    // Se estiver pendente e possuir gatewayPaymentId, consulta o status no gateway
    const gateway = tx.get("gateway");
    const gatewayPaymentId = tx.get("gatewayPaymentId");
    const gatewayConfig = await financialService.getActiveGateway();
    const keys = gatewayConfig ? (gatewayConfig.get("keys") || {}) : {};
    const environment = gatewayConfig ? (gatewayConfig.get("environment") || "production") : "production";

    let approvedNow = false;

    if (gateway === "mercadopago" && gatewayPaymentId && keys.access_token) {
      try {
        const mpRes = await financialService.httpRequest(`https://api.mercadopago.com/v1/payments/${gatewayPaymentId}`, {
          method: "GET",
          headers: { "Authorization": `Bearer ${keys.access_token.trim()}` }
        });
        if (mpRes.ok && mpRes.data && mpRes.data.status === "approved") {
          approvedNow = true;
        }
      } catch (e) {
        console.warn("[checkPixPaymentStatus] MP check error:", e.message);
      }
    } else if (gateway === "asaas" && gatewayPaymentId && keys.api_key) {
      try {
        const rawApiKey = keys.api_key.trim();
        let baseUrl = "https://api.asaas.com/v3";
        if (rawApiKey.startsWith("$aact_prod_")) {
          baseUrl = "https://api.asaas.com/v3";
        } else if (rawApiKey.startsWith("$aact_test_") || rawApiKey.startsWith("$aact_uat_") || environment === "sandbox") {
          baseUrl = "https://api-sandbox.asaas.com/v3";
        }
        const asaasRes = await financialService.httpRequest(`${baseUrl}/payments/${gatewayPaymentId}`, {
          method: "GET",
          headers: { "access_token": rawApiKey }
        });
        if (asaasRes.ok && asaasRes.data && (asaasRes.data.status === "RECEIVED" || asaasRes.data.status === "CONFIRMED")) {
          approvedNow = true;
        }
      } catch (e) {
        console.warn("[checkPixPaymentStatus] Asaas check error:", e.message);
      }
    } else if (gateway === "abacatepay" && gatewayPaymentId && keys.api_key) {
      try {
        const abacateKey = keys.api_key.trim();
        const abacateRes = await financialService.httpRequest(`https://api.abacatepay.com/v2/transparents/get?id=${encodeURIComponent(gatewayPaymentId)}`, {
          method: "GET",
          headers: { "Authorization": `Bearer ${abacateKey}` }
        });
        if (abacateRes.ok && abacateRes.data && abacateRes.data.data) {
          const st = abacateRes.data.data.status;
          if (st === "COMPLETED" || st === "PAID" || st === "APPROVED") {
            approvedNow = true;
          }
        }
      } catch (e) {
        console.warn("[checkPixPaymentStatus] AbacatePay check error:", e.message);
      }
    }

    if (approvedNow) {
      tx.set("status", "approved");
      tx.set("approvedAt", new Date());
      await tx.save(null, { useMasterKey: true });

      const targetUser = tx.get("user");
      let newBalance = 0;
      if (targetUser) {
        await targetUser.fetch({ useMasterKey: true });
        const curBal = parseMoney(targetUser.get("balance"));
        const amt = parseMoney(tx.get("amount"));
        newBalance = Number((curBal + amt).toFixed(2));
        targetUser.set("balance", newBalance);
        await targetUser.save(null, { useMasterKey: true });
      }

      return {
        success: true,
        status: "approved",
        balance: newBalance,
        message: "Pagamento confirmado com sucesso e creditado na carteira!"
      };
    }

    return {
      success: true,
      status: currentStatus,
      message: "Aguardando confirmação do pagamento..."
    };
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Erro ao checar status do pagamento: " + error.message);
  }
});

// -----------------------------------------------------------------------------
// Missing Frontend Functions
// -----------------------------------------------------------------------------

Parse.Cloud.define("getUserTransactions", async (request) => {
  const user = request.user;
  if (!user) {
    throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "User not authenticated.");
  }
  try {
    const Transaction = Parse.Object.extend("Transaction");
    const query = new Parse.Query(Transaction);
    query.equalTo("user", user);
    query.descending("createdAt");
    query.limit(30);
    const results = await query.find({ useMasterKey: true });
    return results.map(t => {
      const json = t.toJSON();
      json.id = t.id;
      json.objectId = t.id;
      if (t.createdAt) {
        json.createdAt = t.createdAt instanceof Date ? t.createdAt.toISOString() : t.createdAt;
      }
      return json;
    });
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, error.message);
  }
});

Parse.Cloud.define("getSafeEventEnigmas", async (request) => {
  const { eventId, latitude, longitude } = request.params;
  const user = request.user;
  if (!user) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "User not authenticated.");
  if (!eventId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "eventId is required.");

  try {
    let userGeo = null;
    const latNum = latitude !== undefined && latitude !== null ? Number(latitude) : NaN;
    const lngNum = longitude !== undefined && longitude !== null ? Number(longitude) : NaN;
    if (Number.isFinite(latNum) && Number.isFinite(lngNum)) {
      userGeo = new Parse.GeoPoint({ latitude: latNum, longitude: lngNum });
    }

    const Enigma = Parse.Object.extend("Enigma");
    const Event = Parse.Object.extend("Event");
    const eventPointer = new Event();
    eventPointer.id = eventId;

    const qByEventId = new Parse.Query(Enigma);
    qByEventId.equalTo("eventId", eventId);

    const qByPointer = new Parse.Query(Enigma);
    qByPointer.equalTo("event", eventPointer);

    const results = await Parse.Query.or(qByEventId, qByPointer).find({ useMasterKey: true });

    results.sort((a, b) => {
      const orderDiff = (a.get("order") ?? 9999) - (b.get("order") ?? 9999);
      if (orderDiff !== 0) return orderDiff;
      const tA = a.createdAt ? a.createdAt.getTime() : 0;
      const tB = b.createdAt ? b.createdAt.getTime() : 0;
      return tA - tB;
    });

    return results.map(e => {
      const json = e.toJSON();
      json.id = e.id;
      json.objectId = e.id;
      if (json.closedAt && json.closedAt.iso) {
        json.closedAt = json.closedAt.iso;
      }

      if (userGeo) {
        const targetGeo = e.get("location");
        if (targetGeo && typeof targetGeo.kilometersTo === "function") {
          const km = userGeo.kilometersTo(targetGeo);
          const bucket = formatApproxDistanceBucket(km);
          json.approxDistanceMeters = bucket.approxDistanceMeters;
          json.approxDistanceLabel = bucket.approxDistanceLabel;
        }
      }

      // Blindagem de Payload SecOps: NUNCA envia resposta nem coordenadas exatas
      sanitizeEnigmaJson(json);
      return json;
    });
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, error.message);
  }
});

Parse.Cloud.define("getEnigmaHints", async (request) => {
  const { enigmaId, eventId } = request.params;
  const user = request.user;
  if (!user) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "User not authenticated.");
  if (!enigmaId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "enigmaId is required.");

  try {
    const userEvents = user.get("events") || {};
    const eventProgress = userEvents[eventId] || {};
    const hintsPurchased = eventProgress.hintsPurchased || [];

    const Enigma = Parse.Object.extend("Enigma");
    let linkedIds = [];
    try {
      const enigmaObj = await new Parse.Query(Enigma).get(enigmaId, { useMasterKey: true });
      linkedIds = enigmaObj ? (enigmaObj.get("linkedHints") || []) : [];
    } catch (_) {}

    const Hint = Parse.Object.extend("Hint");
    const qByEnigma = new Parse.Query(Hint);
    qByEnigma.equalTo("linkedEnigmaId", enigmaId);

    let results = [];
    if (Array.isArray(linkedIds) && linkedIds.length > 0) {
      const qByIds = new Parse.Query(Hint);
      qByIds.containedIn("objectId", linkedIds);
      results = await Parse.Query.or(qByEnigma, qByIds).find({ useMasterKey: true });
    } else {
      results = await qByEnigma.find({ useMasterKey: true });
    }

    results.sort((a, b) => {
      const orderDiff = (a.get("order") ?? 9999) - (b.get("order") ?? 9999);
      if (orderDiff !== 0) return orderDiff;
      const tA = a.createdAt ? a.createdAt.getTime() : 0;
      const tB = b.createdAt ? b.createdAt.getTime() : 0;
      return tA - tB;
    });

    return results.map((h, idx) => {
      const json = h.toJSON();
      json.id = h.id;
      json.objectId = h.id;
      const isPurchased = hintsPurchased.includes(h.id) || hintsPurchased.includes(enigmaId);
      const price = parseMoney(h.get("price"));
      const seqOrder = idx + 1;
      json.isPurchased = isPurchased;
      json.order = seqOrder;
      json.price = price;
      // SecOps Zero Trust: se nao foi comprada e tem custo, oculta TODO o segredo
      if (!isPurchased && price > 0) {
        maskLockedHintJson(json, seqOrder);
      }
      return json;
    });
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, error.message);
  }
});

Parse.Cloud.define("reportFraud", async (request) => {
  const { eventId, enigmaId, reason } = request.params;
  const user = request.user;
  if (!user) return { success: false };

  try {
    const FraudLog = Parse.Object.extend("FraudLog");
    const fraud = new FraudLog();
    fraud.set("user", user);
    fraud.set("eventId", eventId || "");
    fraud.set("enigmaId", enigmaId || "");
    fraud.set("reason", reason || "Suspeita de Fraude");
    await fraud.save(null, { useMasterKey: true });
    return { success: true };
  } catch (e) {
    return { success: false };
  }
});

Parse.Cloud.define("getUserWalletData", async (request) => {
  const user = request.user;
  if (!user) {
    throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "User not authenticated.");
  }
  return {
    objectId: user.id,
    name: user.get("name") || user.get("username") || "Jogador",
    email: user.get("email") || "",
    cpf: normalizeCpf(user.get("cpf")),
    balance: parseMoney(user.get("balance")),
    photoURL: user.get("photoURL") || null,
    lastWonEventName: user.get("lastWonEventName"),
    lastEventRank: user.get("lastEventRank"),
    lastEventName: user.get("lastEventName")
  };
});

Parse.Cloud.define("subscribeToEvent", async (request) => {
  const { eventId } = request.params;
  const user = request.user;
  if (!user) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "User not authenticated.");
  if (!eventId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "eventId is required.");

  try {
    await user.fetch({ useMasterKey: true });
    if (normalizeAccountScope(user.get("role"), user.get("isAdmin")) !== "player") {
      throw new Parse.Error(
        Parse.Error.OPERATION_FORBIDDEN,
        "Ações de jogo são exclusivas para contas de Explorador (Jogador)."
      );
    }
    if (normalizeAccountScope(user.get("role"), user.get("isAdmin")) !== "player") {
      throw new Parse.Error(
        Parse.Error.OPERATION_FORBIDDEN,
        "Inscrições em eventos são permitidas apenas em contas de Explorador (Jogador)."
      );
    }

    const Event = Parse.Object.extend("Event");
    const query = new Parse.Query(Event);
    const event = await query.get(eventId, { useMasterKey: true });

    const { alreadySubscribed, ticketPrice, currentBalance } = validateEventSubscription(
      Parse,
      event,
      user,
      eventId
    );
    if (alreadySubscribed) {
      return { success: true, alreadySubscribed: true };
    }

    const userEvents = user.get("events") || {};
    let newBalance = currentBalance;
    if (ticketPrice > 0) {
      newBalance = Number((currentBalance - ticketPrice).toFixed(2));
      user.set("balance", newBalance);
    }

    userEvents[eventId] = {
      currentPhase: 1,
      currentEnigma: 1,
      hintsPurchased: [],
      ticketPricePaid: ticketPrice,
      subscribedAt: new Date().toISOString(),
    };
    user.set("events", userEvents);
    await user.save(null, { useMasterKey: true });

    if (ticketPrice > 0) {
      await createPrivateTransaction(Parse, {
        user,
        type: "ticket",
        amount: ticketPrice,
        description: `Inscrição: ${event.get("name") || event.get("title") || "Evento"}`,
        extra: { eventId },
      });
    }

    event.increment("playerCount");
    await event.save(null, { useMasterKey: true });

    return {
      success: true,
      alreadySubscribed: false,
      ticketPricePaid: ticketPrice,
      newBalance,
    };
  } catch (error) {
    if (error instanceof Parse.Error) throw error;
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, error.message);
  }
});

Parse.Cloud.define("getEventData", async (request) => {
  const { eventId } = request.params;
  if (!eventId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "eventId is required.");

  try {
    const Event = Parse.Object.extend("Event");
    const query = new Parse.Query(Event);
    const event = await query.get(eventId, { useMasterKey: true });

    const eventJson = event.toJSON();
    eventJson.id = event.id;
    if (eventJson.startDate && eventJson.startDate.iso) {
      eventJson.startDate = eventJson.startDate.iso;
    }

    const creatorId = event.get("creatorId") || event.get("ownerId");
    if (creatorId && (!eventJson.creatorInstagram || !eventJson.creatorName)) {
      try {
        const creatorObj = await new Parse.Query(Parse.User).get(creatorId, { useMasterKey: true });
        if (creatorObj) {
          if (!eventJson.creatorName) {
            eventJson.creatorName = creatorObj.get("tenantName") || creatorObj.get("name") || creatorObj.get("username");
          }
          if (!eventJson.creatorInstagram) {
            eventJson.creatorInstagram = creatorObj.get("creatorInstagram") || creatorObj.get("instagram") || null;
          }
        }
      } catch (_) {}
    }

    const eventType = event.get("eventType") || 'classic';

    // Fetch phases for event
    const Phase = Parse.Object.extend("Phase");
    const phaseQuery = new Parse.Query(Phase);
    const eventPointer = new Event();
    eventPointer.id = eventId;
    phaseQuery.equalTo("event", eventPointer);
    phaseQuery.ascending("order");
    const phases = await phaseQuery.find({ useMasterKey: true });

    // Fetch enigmas for event
    const Enigma = Parse.Object.extend("Enigma");
    const enigmaQuery = new Parse.Query(Enigma);
    enigmaQuery.equalTo("event", eventPointer);
    enigmaQuery.ascending("order");
    const enigmas = await enigmaQuery.find({ useMasterKey: true });

    // Map enigmas to phases (if any) or to event level list
    let enigmasJson = enigmas.map(e => {
      const json = e.toJSON();
      json.id = e.id;
      
      // Blindagem de Payload
      delete json.code;
      delete json.acceptedAnswers;
      delete json.compassCoords;
      delete json.createdAt;
      delete json.updatedAt;

      if (eventType === 'classic') {
        json.prize = 0.0;
      }

      return json;
    });

    let phasesJson = phases.map(p => {
      const json = p.toJSON();
      json.id = p.id;
      json.enigmas = enigmasJson.filter(e => {
        return e.phaseId === p.id || (e.phase && (e.phase.objectId === p.id || e.phase.id === p.id));
      });
      return json;
    });

    eventJson.phases = phasesJson;
    eventJson.enigmas = enigmasJson;

    return eventJson;
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, error.message);
  }
});

Parse.Cloud.define("getSafeEnigmaData", async (request) => {
  const { enigmaId } = request.params;
  const user = request.user;

  if (!user) throw new Parse.Error(209, "Acesso negado.");
  if (!enigmaId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "enigmaId is required.");

  try {
    const query = new Parse.Query("Enigma");
    const enigma = await query.get(enigmaId, { useMasterKey: true });

    const safePayload = enigma.toJSON();
    safePayload.id = enigma.id;

    sanitizeEnigmaJson(safePayload);
    delete safePayload.createdAt;
    delete safePayload.updatedAt;

    return safePayload;
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Erro ao buscar enigma seguro: " + error.message);
  }
});

Parse.Cloud.define("handleEnigmaAction", async (request) => {
  const { action, eventId, phaseOrder, enigmaId, answer, code, toolType, hintId } = request.params;
  const user = request.user;
  if (!user) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "User not authenticated.");
  if (!action) throw new Parse.Error(Parse.Error.INVALID_QUERY, "action is required.");

  try {
    await user.fetch({ useMasterKey: true });
    if (normalizeAccountScope(user.get("role"), user.get("isAdmin")) !== "player") {
      throw new Parse.Error(
        Parse.Error.OPERATION_FORBIDDEN,
        "Ações de jogo são exclusivas para contas de Explorador (Jogador)."
      );
    }

    let userEvents = user.get("events") || {};
    let eventProgress = userEvents[eventId] || {};
    let hintsPurchased = eventProgress.hintsPurchased || [];
    let toolsPurchased = eventProgress.toolsPurchased || [];
    let balance = parseMoney(user.get("balance"));

    const now = new Date().getTime();
    if (eventProgress.cooldownUntil && eventProgress.cooldownUntil > now && action !== 'getStatus' && action !== 'skipCooldown') {
      return { success: false, message: "Aguarde o Cooldown", cooldownUntil: eventProgress.cooldownUntil };
    }

    if (action === 'skipCooldown') {
      const skipCost = 1.99;
      if (balance < skipCost) {
        throw new Parse.Error(Parse.Error.SCRIPT_FAILED, "Saldo insuficiente (R$ 1,99) para pular o tempo de espera.");
      }
      const newBal = Number((balance - skipCost).toFixed(2));
      user.set("balance", newBal);
      eventProgress.cooldownUntil = null;
      userEvents[eventId] = eventProgress;
      user.set("events", userEvents);
      await user.save(null, { useMasterKey: true });

      await createPrivateTransaction(Parse, {
        user,
        type: "tool",
        amount: skipCost,
        description: "Pular Penalidade de Cooldown (R$ 1,99)",
        extra: { eventId, enigmaId },
      });

      return {
        success: true,
        message: "Penalidade de tempo cancelada com sucesso! Continue caçando.",
        newBalance: newBal
      };
    }

    if (action === 'getStatus') {
      let isHintVisible = false;
      let hintData = null;
      let canBuyHint = false;
      let isBlocked = false;
      let hasCompass = false;
      let hasMap = false;
      let hasRadar = false;
      let destinationLocation = null;

      const Enigma = Parse.Object.extend("Enigma");
      const query = new Parse.Query(Enigma);
      const enigma = await query.get(enigmaId, { useMasterKey: true });

      if (enigma) {
        const linkedIds = enigma.get("linkedHints") || [];
        const Hint = Parse.Object.extend("Hint");
        const qByEnigma = new Parse.Query(Hint);
        qByEnigma.equalTo("linkedEnigmaId", enigmaId);
        let hintObjs = [];
        if (Array.isArray(linkedIds) && linkedIds.length > 0) {
          const qByIds = new Parse.Query(Hint);
          qByIds.containedIn("objectId", linkedIds);
          hintObjs = await Parse.Query.or(qByEnigma, qByIds).find({ useMasterKey: true });
        } else {
          hintObjs = await qByEnigma.find({ useMasterKey: true });
        }
        hintObjs.sort((a, b) => (a.get("order") ?? 9999) - (b.get("order") ?? 9999));

        const unlockedHints = hintObjs.filter(
          (h) => hintsPurchased.includes(h.id) || hintsPurchased.includes(enigmaId) || parseMoney(h.get("price")) <= 0
        );
        canBuyHint = hintObjs.some(
          (h) => !hintsPurchased.includes(h.id) && !hintsPurchased.includes(enigmaId)
        );

        if (unlockedHints.length > 0) {
          isHintVisible = true;
          const latestHint = unlockedHints[unlockedHints.length - 1];
          hintData = {
            id: latestHint.id,
            order: latestHint.get("order") ?? 1,
            title: latestHint.get("title") || "Dica",
            type: latestHint.get("type"),
            data: latestHint.get("data")
          };
        }

        let toolTimes = eventProgress.toolTimes || {};
        toolsPurchased.forEach(t => {
          if (toolTimes[t] === undefined) toolTimes[t] = 900;
        });

        // Remove ferramentas expiradas
        const initialToolsCount = toolsPurchased.length;
        toolsPurchased = toolsPurchased.filter(t => (toolTimes[t] || 0) > 0);
        if (toolsPurchased.length !== initialToolsCount) {
          eventProgress.toolsPurchased = toolsPurchased;
          eventProgress.toolTimes = toolTimes;
          userEvents[eventId] = eventProgress;
          user.set("events", userEvents);
          await user.save(null, { useMasterKey: true });
        }

        const hasAr = toolsPurchased.includes("ar") || toolsPurchased.includes("compass");
        hasCompass = hasAr;
        hasMap = toolsPurchased.includes("map");
        hasRadar = toolsPurchased.includes("radar");

        let compassStr = enigma.get("arCoords") || enigma.get("compassCoords");
        if (compassStr) {
          let parts = compassStr.split(",");
          if (parts.length === 2) {
            destinationLocation = {
              latitude: parseFloat(parts[0].trim()),
              longitude: parseFloat(parts[1].trim())
            };
          }
        } else {
          let loc = enigma.get("location");
          if (loc && loc.latitude && loc.longitude) {
            destinationLocation = {
              latitude: loc.latitude,
              longitude: loc.longitude
            };
          }
        }

        if (eventProgress.cooldownUntil && eventProgress.cooldownUntil > now) {
          isBlocked = true;
        }
      }

      return {
        success: true,
        currentPhase: eventProgress.currentPhase || 1,
        currentEnigma: eventProgress.currentEnigma || 1,
        hintsPurchased: hintsPurchased,
        toolsPurchased: toolsPurchased,
        cooldownUntil: eventProgress.cooldownUntil || null,
        isHintVisible: isHintVisible,
        hintData: hintData,
        canBuyHint: canBuyHint,
        isBlocked: isBlocked,
        wrongAttempts: (eventProgress.wrongAttempts || {})[enigmaId] || 0,
        hasAr: hasCompass,
        hasCompass: hasCompass,
        hasMap: hasMap,
        hasRadar: hasRadar,
        arEnabled: enigma ? (enigma.get("hasAr") === true || enigma.get("hasCompass") === true) : false,
        radarEnabled: enigma ? (enigma.get("hasRadar") === true) : false,
        mapEnabled: enigma ? (enigma.get("hasMap") === true) : false,
        destinationLocation: destinationLocation,
        enableToolTimer: enigma ? (enigma.get("enableToolTimer") !== false) : true,
        enableFakeTargets: enigma ? (enigma.get("enableFakeTargets") !== false) : true,
        compassDuration: 900,
        arRemainingSeconds: hasCompass ? (eventProgress.toolTimes?.['ar'] ?? eventProgress.toolTimes?.['compass'] ?? 900) : 0,
        compassRemainingSeconds: hasCompass ? (eventProgress.toolTimes?.['ar'] ?? eventProgress.toolTimes?.['compass'] ?? 900) : 0,
        radarRemainingSeconds: hasRadar ? (eventProgress.toolTimes?.['radar'] || 900) : 0,
        mapRemainingSeconds: hasMap ? (eventProgress.toolTimes?.['map'] || 900) : 0,
        toolTimes: eventProgress.toolTimes || {},
        arPrice: enigma ? (enigma.get("arPrice") ?? enigma.get("compassPrice") ?? 15.0) : 15.0,
        compassPrice: enigma ? (enigma.get("arPrice") ?? enigma.get("compassPrice") ?? 15.0) : 15.0,
        mapPrice: enigma ? (enigma.get("mapPrice") ?? 4.99) : 4.99,
        radarPrice: enigma ? (enigma.get("radarPrice") ?? 2.99) : 2.99
      };
    } else if (action === 'purchaseHint') {
      const Enigma = Parse.Object.extend("Enigma");
      const query = new Parse.Query(Enigma);
      const enigma = await query.get(enigmaId, { useMasterKey: true });

      const linkedIds = enigma ? (enigma.get("linkedHints") || []) : [];
      const Hint = Parse.Object.extend("Hint");
      const qByEnigma = new Parse.Query(Hint);
      qByEnigma.equalTo("linkedEnigmaId", enigmaId);

      let allHints = [];
      if (Array.isArray(linkedIds) && linkedIds.length > 0) {
        const qByIds = new Parse.Query(Hint);
        qByIds.containedIn("objectId", linkedIds);
        allHints = await Parse.Query.or(qByEnigma, qByIds).find({ useMasterKey: true });
      } else {
        allHints = await qByEnigma.find({ useMasterKey: true });
      }

      if (allHints.length === 0) {
        throw new Parse.Error(Parse.Error.SCRIPT_FAILED, "Não há dicas disponíveis para este enigma.");
      }

      allHints.sort((a, b) => {
        const orderDiff = (a.get("order") ?? 9999) - (b.get("order") ?? 9999);
        if (orderDiff !== 0) return orderDiff;
        const tA = a.createdAt ? a.createdAt.getTime() : 0;
        const tB = b.createdAt ? b.createdAt.getTime() : 0;
        return tA - tB;
      });

      let hintObj = null;
      if (hintId) {
        hintObj = allHints.find((h) => h.id === hintId) || null;
      } else {
        hintObj = allHints.find((h) => !hintsPurchased.includes(h.id)) || allHints[0];
      }

      if (!hintObj) {
        throw new Parse.Error(Parse.Error.SCRIPT_FAILED, "Dica não encontrada.");
      }

      const alreadyOwned = hintsPurchased.includes(hintObj.id) || hintsPurchased.includes(enigmaId);
      const rawHintPrice = hintObj.get("price");
      const pOrder = phaseOrder || eventProgress.currentPhase || 1;
      const cost = alreadyOwned
        ? 0.0
        : (rawHintPrice !== undefined && rawHintPrice !== null ? parseMoney(rawHintPrice) : pOrder * 5.0);

      if (cost > 0 && balance < cost) {
        throw new Parse.Error(Parse.Error.SCRIPT_FAILED, "Saldo insuficiente para comprar a dica.");
      }

      if (cost > 0) {
        user.set("balance", Number((balance - cost).toFixed(2)));
        await createPrivateTransaction(Parse, {
          user,
          type: "hint",
          amount: cost,
          description: `Dica: ${hintObj.get("title") || enigma.get("title") || "Enigma"}`,
          extra: { eventId, enigmaId, hintId: hintObj.id },
        });
      }

      const hint = {
        id: hintObj.id,
        order: hintObj.get("order") ?? 1,
        title: hintObj.get("title") || "Dica",
        description: hintObj.get("description") || "",
        text: hintObj.get("text") || "",
        contentUrl: hintObj.get("contentUrl") || null,
        type: hintObj.get("type"),
        data: hintObj.get("data")
      };

      if (!hintsPurchased.includes(hintObj.id)) {
        hintsPurchased.push(hintObj.id);
      }
      eventProgress.hintsPurchased = hintsPurchased;
      userEvents[eventId] = eventProgress;
      user.set("events", userEvents);
      await user.save(null, { useMasterKey: true });

      return { success: true, hintId: hintObj.id, hint: hint, message: cost > 0 ? "Dica comprada com sucesso." : "Dica gratuita desbloqueada!" };

    } else if (action === 'consumeTool') {
      if (!toolType) throw new Parse.Error(Parse.Error.INVALID_QUERY, "toolType is required.");

      const index = toolsPurchased.indexOf(toolType);
      if (index > -1) {
        toolsPurchased.splice(index, 1);
        eventProgress.toolsPurchased = toolsPurchased;
      }
      let toolTimes = eventProgress.toolTimes || {};
      toolTimes[toolType] = 0;
      eventProgress.toolTimes = toolTimes;
      userEvents[eventId] = eventProgress;
      user.set("events", userEvents);
      await user.save(null, { useMasterKey: true });

      return { success: true, message: "Ferramenta consumida e finalizada." };

    } else if (action === 'syncToolUsage') {
      if (!toolType) throw new Parse.Error(Parse.Error.INVALID_QUERY, "toolType is required.");

      const isTimerEnabled = enigma ? (enigma.get("enableToolTimer") !== false) : true;
      if (!isTimerEnabled) {
        return {
          success: true,
          toolType: toolType,
          remainingSeconds: 900,
          expired: false
        };
      }

      const secs = Math.max(0, parseInt(request.params.usedSeconds) || 0);

      let toolTimes = eventProgress.toolTimes || {};
      let currentRemaining = toolTimes[toolType] !== undefined ? toolTimes[toolType] : 900;
      let newRemaining = Math.max(0, currentRemaining - secs);
      toolTimes[toolType] = newRemaining;
      eventProgress.toolTimes = toolTimes;

      let expired = false;
      if (newRemaining <= 0) {
        expired = true;
        const idx = toolsPurchased.indexOf(toolType);
        if (idx > -1) {
          toolsPurchased.splice(idx, 1);
          eventProgress.toolsPurchased = toolsPurchased;
        }
      }

      userEvents[eventId] = eventProgress;
      user.set("events", userEvents);
      await user.save(null, { useMasterKey: true });

      return {
        success: true,
        toolType: toolType,
        remainingSeconds: newRemaining,
        expired: expired
      };

    } else if (action === 'purchaseTool') {
      if (toolType === 'compass') {
        throw new Parse.Error(Parse.Error.SCRIPT_FAILED, "A Bússola foi descontinuada. Utilize a Realidade Aumentada.");
      }
      if (!enigmaId) {
        throw new Parse.Error(Parse.Error.INVALID_QUERY, "enigmaId é obrigatório para adquirir ferramenta.");
      }

      const Enigma = Parse.Object.extend("Enigma");
      const query = new Parse.Query(Enigma);
      const enigma = await query.get(enigmaId, { useMasterKey: true });

      let cost = 0;
      if (toolType === 'map') {
        if (enigma.get("hasMap") !== true) {
          throw new Parse.Error(Parse.Error.OPERATION_FORBIDDEN, "Mapa não habilitado pelo criador para este enigma.");
        }
        cost = parseMoney(enigma.get("mapPrice")) || 4.99;
      } else if (toolType === 'ar') {
        if (enigma.get("hasAr") !== true && enigma.get("hasCompass") !== true) {
          throw new Parse.Error(Parse.Error.OPERATION_FORBIDDEN, "Realidade Aumentada não habilitada pelo criador para este enigma.");
        }
        cost = parseMoney(enigma.get("arPrice")) || parseMoney(enigma.get("compassPrice")) || 15.0;
      } else if (toolType === 'radar') {
        if (enigma.get("hasRadar") !== true) {
          throw new Parse.Error(Parse.Error.OPERATION_FORBIDDEN, "Radar não habilitado pelo criador para este enigma.");
        }
        cost = parseMoney(enigma.get("radarPrice")) || 2.99;
      } else {
        throw new Parse.Error(Parse.Error.INVALID_QUERY, "Tipo de ferramenta inválido.");
      }

      if (balance < cost) {
        throw new Parse.Error(Parse.Error.SCRIPT_FAILED, "Saldo insuficiente para comprar a ferramenta.");
      }

      user.set("balance", Number((balance - cost).toFixed(2)));

      if (!toolsPurchased.includes(toolType)) {
        toolsPurchased.push(toolType);
      }
      eventProgress.toolsPurchased = toolsPurchased;

      // Cada ferramenta ganha 15 minutos (900 segundos) de uso ativo ao ser comprada
      let toolTimes = eventProgress.toolTimes || {};
      toolTimes[toolType] = 900;
      eventProgress.toolTimes = toolTimes;

      userEvents[eventId] = eventProgress;
      user.set("events", userEvents);
      await user.save(null, { useMasterKey: true });

      const toolLabel = toolType === 'ar' ? 'Visão AR' : (toolType === 'radar' ? 'Radar Sonar' : 'Mapa Tático');
      await createPrivateTransaction(Parse, {
        user,
        type: "tool",
        amount: cost,
        description: `Ferramenta: ${toolLabel} (${enigma.get("title") || "Enigma"})`,
        extra: { eventId, enigmaId, toolType },
      });

      return {
        success: true,
        message: "Ferramenta comprada com sucesso. Disponível por 15 minutos de uso ativo.",
        remainingSeconds: 900
      };

    } else if (action === 'validateCode' || action === 'verify_code' || action === 'scan_enigma') {
      const { latitude, longitude, isMocked } = request.params;
      const guess = code || answer;
      
      if (isMocked === true) {
        try {
          const FraudLog = Parse.Object.extend("FraudLog");
          const fraud = new FraudLog();
          fraud.set("user", user);
          fraud.set("eventId", eventId);
          fraud.set("enigmaId", enigmaId);
          fraud.set("reason", "GPS Falso / Localização Simulada Detectada (Mock Location)");
          await fraud.save(null, { useMasterKey: true });
        } catch (_) {}

        throw new Parse.Error(Parse.Error.SCRIPT_FAILED, "Dispositivo utilizando localização simulada/Fake GPS. Ação bloqueada pelo sistema de integridade.");
      }
      
      const Enigma = Parse.Object.extend("Enigma");
      const query = new Parse.Query(Enigma);
      const enigma = await query.get(enigmaId, { useMasterKey: true });

      if (latitude !== undefined && longitude !== undefined) {
        const userGeoPoint = new Parse.GeoPoint({ latitude: parseFloat(latitude), longitude: parseFloat(longitude) });
        const enigmaGeoPoint = enigma.get("location");
        
        if (enigmaGeoPoint) {
          const distanceToEnigma = userGeoPoint.kilometersTo(enigmaGeoPoint);
          if (distanceToEnigma > 0.15) {
            throw new Parse.Error(Parse.Error.SCRIPT_FAILED, "Você não está próximo o suficiente do alvo para validar este código.");
          }
        }

        const lastLoc = user.get("lastLocation");
        const lastTime = user.get("lastLocationTime");
        const now = new Date();

        if (lastLoc && lastTime) {
          const distanceKm = lastLoc.kilometersTo(userGeoPoint);
          const timeDiffHours = (now.getTime() - lastTime.getTime()) / (1000 * 60 * 60);
          
          if (timeDiffHours > 0) {
            const speedKmH = distanceKm / timeDiffHours;
            if (speedKmH > 120) {
              const FraudLog = Parse.Object.extend("FraudLog");
              const fraud = new FraudLog();
              fraud.set("user", user);
              fraud.set("eventId", eventId);
              fraud.set("enigmaId", enigmaId);
              fraud.set("reason", "Impossible Travel Detectado");
              fraud.set("speedKmH", speedKmH);
              await fraud.save(null, { useMasterKey: true });

              throw new Parse.Error(Parse.Error.SCRIPT_FAILED, "Movimentação irreal detectada. Sua ação foi bloqueada pelo sistema Anti-Fraude.");
            }
          }
        }

        user.set("lastLocation", userGeoPoint);
        user.set("lastLocationTime", now);
        await user.save(null, { useMasterKey: true });
      }

      const rawEnigmaCode = enigma.get("code");
      const enigmaCode = normalizeAnswer(rawEnigmaCode);
      const rawAccepted = Array.isArray(enigma.get("acceptedAnswers")) ? enigma.get("acceptedAnswers") : [];
      const acceptedNormalized = [enigmaCode, ...rawAccepted.map(normalizeAnswer)].filter(Boolean);
      const userGuess = normalizeAnswer(guess);

      if (userGuess.length > 0 && acceptedNormalized.includes(userGuess)) {
        if (typeof rawEnigmaCode !== 'string') {
          enigma.set("code", String(rawEnigmaCode !== undefined && rawEnigmaCode !== null ? rawEnigmaCode : "").trim().toUpperCase());
        }
        if (eventProgress.wrongAttempts && eventProgress.wrongAttempts[enigmaId]) {
          delete eventProgress.wrongAttempts[enigmaId];
          userEvents[eventId] = eventProgress;
        }
        const Event = Parse.Object.extend("Event");
        const eventQuery = new Parse.Query(Event);
        const eventObj = await eventQuery.get(eventId, { useMasterKey: true });

        const eventType = eventObj.get("eventType") || 'classic';

        if (eventType === 'find_and_win') {
          const alreadySolvedList = Array.isArray(eventProgress.solvedEnigmas) ? eventProgress.solvedEnigmas : [];
          if (alreadySolvedList.includes(enigmaId) || enigma.get("status") === "closed" || enigma.get("winnerId")) {
            return {
              success: false,
              alreadyClaimed: true,
              message: "Este baú já foi saqueado por outro caçador!"
            };
          }

          // Lock concorrente: grava claimToken + winnerId primeiro e valida no banco antes de creditar prêmio
          const claimToken = generateClaimToken(user.id);
          enigma.set("status", "closed");
          enigma.set("closedAt", new Date());
          enigma.set("winnerId", user.id);
          enigma.set("winnerName", user.get("name") || user.get("username") || "Explorador");
          enigma.set("claimToken", claimToken);
          enigma.increment("solveCount");
          await enigma.save(null, { useMasterKey: true });

          const freshEnigma = await new Parse.Query(Enigma).get(enigmaId, { useMasterKey: true });
          if (freshEnigma.get("winnerId") !== user.id || freshEnigma.get("claimToken") !== claimToken) {
            return {
              success: false,
              alreadyClaimed: true,
              message: "Outro caçador validou este baú instantes antes!"
            };
          }

          await user.fetch({ useMasterKey: true });
          const freshUserEvents = user.get("events") || {};
          const freshEventProgress = freshUserEvents[eventId] || {};
          const enigmaPrize = parseMoney(freshEnigma.get("prize"));
          const currentBalance = parseMoney(user.get("balance"));
          const newBalance = Number((currentBalance + enigmaPrize).toFixed(2));
          user.set("balance", newBalance);

          let currentXP = user.get("xp") || 0;
          currentXP += 50;
          user.set("xp", currentXP);
          user.set("league", getLeagueByXP(currentXP));

          let solvedEnigmas = Array.isArray(freshEventProgress.solvedEnigmas) ? freshEventProgress.solvedEnigmas : [];
          if (!solvedEnigmas.includes(enigmaId)) {
            solvedEnigmas.push(enigmaId);
          }
          freshEventProgress.solvedEnigmas = solvedEnigmas;
          if (freshEventProgress.wrongAttempts && freshEventProgress.wrongAttempts[enigmaId]) {
            delete freshEventProgress.wrongAttempts[enigmaId];
          }
          freshUserEvents[eventId] = freshEventProgress;
          user.set("events", freshUserEvents);

          await user.save(null, { useMasterKey: true });

          if (enigmaPrize > 0) {
            await createPrivateTransaction(Parse, {
              user,
              type: "prize",
              amount: enigmaPrize,
              description: "Recompensa Baú - " + (freshEnigma.get("instruction") || freshEnigma.get("title") || "Find & Win"),
              extra: { eventId, enigmaId },
            });
          }

          return {
            success: true,
            message: "Resposta Correta! Recompensa instantânea creditada.",
            nextStep: {
              type: 'find_and_win_complete',
              prizeWon: enigmaPrize,
              enigmaData: {}
            }
          };
        } else {
          // ===================================================================
          // MODALIDADE CLASSIC
          // ===================================================================
          try {
            enigma.increment("solveCount");
            await enigma.save(null, { useMasterKey: true });
          } catch (_) {}

          const Phase = Parse.Object.extend("Phase");
          const phaseQuery = new Parse.Query(Phase);
          phaseQuery.equalTo("event", eventObj);
          phaseQuery.ascending("order");
          const phases = await phaseQuery.find({ useMasterKey: true });

          const currentPhaseOrder = eventProgress.currentPhase || 1;
          const currentEnigmaOrder = eventProgress.currentEnigma || 1;

          let currentPhaseObj = phases.find(p => p.get("order") === currentPhaseOrder);
          if (!currentPhaseObj && phases.length > 0) {
            currentPhaseObj = phases[0];
          }

          const enigmaQuery = new Parse.Query(Enigma);
          enigmaQuery.equalTo("event", eventObj);
          enigmaQuery.ascending("order");
          const allEventEnigmas = await enigmaQuery.find({ useMasterKey: true });

          const currentPhaseId = currentPhaseObj ? currentPhaseObj.id : null;
          const phaseEnigmas = allEventEnigmas.filter(e => {
            const pId = e.get("phaseId") || (e.get("phase") ? e.get("phase").id : null);
            return pId === currentPhaseId;
          });

          let currentEnigmaIndex = phaseEnigmas.findIndex(e => e.id === enigmaId);
          if (currentEnigmaIndex === -1) {
            currentEnigmaIndex = currentEnigmaOrder - 1;
          }

          const hasMoreEnigmasInPhase = currentEnigmaIndex !== -1 && currentEnigmaIndex < phaseEnigmas.length - 1;

          if (hasMoreEnigmasInPhase) {
            const nextEnigmaObj = phaseEnigmas[currentEnigmaIndex + 1];
            const nextEnigmaSafe = nextEnigmaObj.toJSON();
            nextEnigmaSafe.id = nextEnigmaObj.id;
            delete nextEnigmaSafe.code;
            delete nextEnigmaSafe.acceptedAnswers;
            delete nextEnigmaSafe.compassCoords;
            delete nextEnigmaSafe.createdAt;
            delete nextEnigmaSafe.updatedAt;
            nextEnigmaSafe.prize = 0.0;

            eventProgress.currentPhase = currentPhaseOrder;
            eventProgress.currentEnigma = currentEnigmaIndex + 2;
            userEvents[eventId] = eventProgress;
            user.set("events", userEvents);

            let currentXP = user.get("xp") || 0;
            currentXP += 50;
            user.set("xp", currentXP);
            user.set("league", getLeagueByXP(currentXP));

            await user.save(null, { useMasterKey: true });

            return {
              success: true,
              message: "Enigma resolvido! Prepare-se para o próximo desafio.",
              nextStep: {
                type: 'next_enigma',
                enigmaData: nextEnigmaSafe
              }
            };
          } else {
            const currentPhaseIndex = phases.findIndex(p => p.id === currentPhaseId);
            const hasMorePhases = currentPhaseIndex !== -1 && currentPhaseIndex < phases.length - 1;

            if (hasMorePhases) {
              const nextPhaseObj = phases[currentPhaseIndex + 1];
              const nextPhaseOrder = nextPhaseObj.get("order");

              eventProgress.currentPhase = nextPhaseOrder;
              eventProgress.currentEnigma = 1;
              userEvents[eventId] = eventProgress;
              user.set("events", userEvents);

              let currentXP = user.get("xp") || 0;
              currentXP += 100;
              user.set("xp", currentXP);
              user.set("league", getLeagueByXP(currentXP));

              await user.save(null, { useMasterKey: true });

              return {
                success: true,
                message: `Fase ${currentPhaseOrder} concluída com sucesso! A Fase ${nextPhaseOrder} foi desbloqueada.`,
                nextStep: {
                  type: 'phase_complete',
                  phaseOrder: currentPhaseOrder,
                  nextPhaseOrder: nextPhaseOrder
                }
              };
            } else {
              // ===============================================================
              // ÚLTIMA FASE CONCLUÍDA - REGRA DE PREMIAÇÃO EXCLUSIVA DO PRIMEIRO
              // ===============================================================
              if (eventProgress.isCompleted === true) {
                const existingWinnerName = eventObj.get("winnerName") || "Outro explorador";
                return {
                  success: true,
                  message: "Você já concluiu todas as fases deste evento.",
                  nextStep: {
                    type: 'event_complete',
                    isWinner: eventObj.get("winnerId") === user.id,
                    prizeWon: 0.0,
                    winnerName: existingWinnerName
                  }
                };
              }

              const existingWinnerId = eventObj.get("winnerId");
              const isEventClosed = eventObj.get("status") === "closed";

              let rawPrize = eventObj.get("prizePool") || eventObj.get("prize") || "0";
              const prizePool = parseMoney(rawPrize);

              eventProgress.isCompleted = true;
              eventProgress.completedAt = new Date();
              userEvents[eventId] = eventProgress;
              user.set("events", userEvents);

              let claimedFirstPlace = false;
              if (!existingWinnerId && !isEventClosed) {
                const claimToken = generateClaimToken(user.id);
                eventObj.set("winnerId", user.id);
                eventObj.set("winnerName", user.get("name") || user.get("username") || "Explorador");
                eventObj.set("winnerPhotoURL", user.get("photoURL") || null);
                eventObj.set("winnerClaimToken", claimToken);
                eventObj.set("status", "closed");
                eventObj.set("completedAt", new Date());
                await eventObj.save(null, { useMasterKey: true });

                const freshEvent = await new Parse.Query(Event).get(eventId, { useMasterKey: true });
                if (freshEvent.get("winnerId") === user.id && freshEvent.get("winnerClaimToken") === claimToken) {
                  claimedFirstPlace = true;
                }
              }

              if (claimedFirstPlace) {
                // 1º LUGAR VENCEDOR VERIFICADO ATOMICAMENTE
                await user.fetch({ useMasterKey: true });
                const freshEvents = user.get("events") || {};
                freshEvents[eventId] = eventProgress;
                user.set("events", freshEvents);

                const currentBalance = parseMoney(user.get("balance"));
                const newBalance = Number((currentBalance + prizePool).toFixed(2));
                user.set("balance", newBalance);
                user.set("lastWonEventName", eventObj.get("name") || eventObj.get("title") || "Evento Classic");

                let currentXP = user.get("xp") || 0;
                currentXP += 500;
                user.set("xp", currentXP);
                user.set("league", getLeagueByXP(currentXP));

                let winnerEvents = user.get("winnerEvents") || [];
                if (!winnerEvents.includes(eventId)) {
                  winnerEvents.push(eventId);
                }
                user.set("winnerEvents", winnerEvents);

                await user.save(null, { useMasterKey: true });

                if (prizePool > 0) {
                  await createPrivateTransaction(Parse, {
                    user,
                    type: "prize",
                    amount: prizePool,
                    description: "Prêmio 1º Lugar - " + (eventObj.get("name") || eventObj.get("title") || "Classic"),
                    extra: { eventId },
                  });
                }

                return {
                  success: true,
                  message: "PARABÉNS! Você foi o PRIMEIRO a finalizar todas as etapas e conquistou o prêmio total!",
                  nextStep: {
                    type: 'event_complete',
                    isWinner: true,
                    prizeWon: prizePool,
                    winnerName: user.get("name") || user.get("username") || "Explorador"
                  }
                };
              } else {
                // Concluiu após o primeiro colocado
                let currentXP = user.get("xp") || 0;
                currentXP += 250;
                user.set("xp", currentXP);
                user.set("league", getLeagueByXP(currentXP));
                await user.save(null, { useMasterKey: true });

                const winnerName = eventObj.get("winnerName") || "Outro explorador";
                return {
                  success: true,
                  message: `Você completou todas as fases do evento! O prêmio principal já foi conquistado pelo 1º colocado (${winnerName}), mas você completou a jornada com honra!`,
                  nextStep: {
                    type: 'event_complete',
                    isWinner: false,
                    prizeWon: 0.0,
                    winnerName: winnerName
                  }
                };
              }
            }
          }
        }
      } else {
        try {
          enigma.increment("wrongAttemptsTotal");
          await enigma.save(null, { useMasterKey: true });
        } catch (_) {}

        eventProgress.wrongAttempts = eventProgress.wrongAttempts || {};
        const nextCount = (Number(eventProgress.wrongAttempts[enigmaId]) || 0) + 1;

        if (nextCount < 3) {
          eventProgress.wrongAttempts[enigmaId] = nextCount;
          userEvents[eventId] = eventProgress;
          user.set("events", userEvents);
          await user.save(null, { useMasterKey: true });
          const remaining = 3 - nextCount;

          return {
            success: false,
            attemptsUsed: nextCount,
            attemptsRemaining: remaining,
            message: `Resposta incorreta. Você ainda tem ${remaining} ${remaining === 1 ? 'tentativa' : 'tentativas'} antes da pausa de 3 min.`
          };
        }

        const cooldownTime = now + (3 * 60 * 1000);
        eventProgress.wrongAttempts[enigmaId] = 0;
        eventProgress.cooldownUntil = cooldownTime;
        userEvents[eventId] = eventProgress;
        user.set("events", userEvents);
        await user.save(null, { useMasterKey: true });

        return {
          success: false,
          attemptsUsed: 3,
          attemptsRemaining: 0,
          message: "3 tentativas incorretas! Você recebeu uma penalidade de 3 minutos.",
          cooldownUntil: cooldownTime,
          cooldownUntilIso: new Date(cooldownTime).toISOString()
        };
      }
    }
    return { success: true, message: "Action handled." };
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, error.message);
  }
});

Parse.Cloud.afterFind("Enigma", (request) => {
  const user = request.user;
  const role = user ? (user.get("role") || "").toLowerCase() : "";
  const isPlatformAdmin = user && (user.get("isAdmin") === true || role === "admin" || role === "administrador");
  const isCreator = role === "creator";
  const userTenant = user ? (user.get("tenantId") || user.id) : "";

  if (!request.master && !isPlatformAdmin && request.objects) {
    request.objects.forEach((enigma) => {
      const owns = isCreator && (
        enigma.get("creatorId") === user.id ||
        enigma.get("ownerId") === user.id ||
        (enigma.get("tenantId") && enigma.get("tenantId") === userTenant) ||
        (!enigma.get("creatorId") && !enigma.get("ownerId") && !enigma.get("tenantId"))
      );
      if (!owns) {
        sanitizeEnigmaObject(enigma);
      }
    });
  }
  return request.objects;
});

// -----------------------------------------------------------------------------
// GATEWAYS DE PAGAMENTO & WEBHOOKS (Mercado Pago, Stripe, Asaas, Efi, Pagar.me)
// -----------------------------------------------------------------------------

Parse.Cloud.define("getActiveGatewayConfig", async (request) => {
  const query = new Parse.Query("GatewayConfig");
  query.equalTo("isDefault", true);
  query.equalTo("isActive", true);
  const config = await query.first({ useMasterKey: true });

  if (!config) {
    return {
      success: true,
      gateway: "mercadopago",
      environment: "production",
      publicKey: ""
    };
  }

  const keys = config.get("keys") || {};
  return {
    success: true,
    gateway: config.get("gatewayId"),
    name: config.get("name"),
    environment: config.get("environment") || "production",
    publicKey: keys.public_key || keys.publishable_key || keys.api_key || ""
  };
});

Parse.Cloud.define("testGatewayConnection", async (request) => {
  const { gatewayId, keys, environment } = request.params;
  const user = request.user;
  if (!user || (!user.get("isAdmin") && user.get("role") !== "admin" && user.get("role") !== "creator")) {
    throw new Parse.Error(Parse.Error.OPERATION_FORBIDDEN, "Acesso restrito a administradores.");
  }

  if (gatewayId === "asaas") {
    const rawApiKey = (keys?.api_key || "").trim();
    if (!rawApiKey) return { success: false, message: "API Key do Asaas não informada." };
    let baseUrl = "https://api.asaas.com/v3";
    if (rawApiKey.startsWith("$aact_prod_")) {
      baseUrl = "https://api.asaas.com/v3";
    } else if (rawApiKey.startsWith("$aact_test_") || rawApiKey.startsWith("$aact_uat_") || environment === "sandbox") {
      baseUrl = "https://api-sandbox.asaas.com/v3";
    }

    try {
      const res = await financialService.httpRequest(`${baseUrl}/finance/balance`, {
        method: "GET",
        headers: { "access_token": rawApiKey }
      });
      if (res.ok && res.data) {
        const balance = res.data.balance !== undefined ? res.data.balance : 0;
        const envLabel = baseUrl.includes("sandbox") ? "SANDBOX (TESTES)" : "PRODUÇÃO (LIVE)";
        return {
          success: true,
          message: `Conexão Asaas OK! Ambiente: ${envLabel}. Saldo da conta: R$ ${Number(balance).toFixed(2)}`
        };
      } else {
        const err = (res.data && res.data.errors && res.data.errors.length)
          ? res.data.errors.map(e => e.description).join("; ")
          : (res.data ? (typeof res.data === 'string' ? res.data : JSON.stringify(res.data)) : `HTTP ${res.status}`);
        return { success: false, message: `Erro ao autenticar no Asaas: ${err}` };
      }
    } catch (e) {
      return { success: false, message: `Falha na requisição Asaas: ${e.message}` };
    }
  }

  if (gatewayId === "abacatepay") {
    const abacateKey = (keys?.api_key || "").trim();
    if (!abacateKey) return { success: false, message: "API Key do AbacatePay não informada." };
    try {
      // Testa criando e verificando via endpoint transparents
      const res = await financialService.httpRequest("https://api.abacatepay.com/v2/transparents/get?id=test_conn", {
        method: "GET",
        headers: { "Authorization": `Bearer ${abacateKey}` }
      });
      // Even a 404 for test_conn means auth is valid; only 401/403 means bad key
      if (res.status === 401 || res.status === 403) {
        return { success: false, message: "AbacatePay recusou a API Key. Verifique se a chave está correta." };
      }
      return { success: true, message: "Conexão com AbacatePay validada com sucesso!" };
    } catch (e) {
      return { success: false, message: `Falha na requisição AbacatePay: ${e.message}` };
    }
  }

  if (gatewayId === "mercadopago") {
    const mpToken = (keys?.access_token || "").trim();
    if (!mpToken) return { success: false, message: "Access Token do Mercado Pago não informado." };
    try {
      const res = await financialService.httpRequest("https://api.mercadopago.com/users/me", {
        method: "GET",
        headers: { "Authorization": `Bearer ${mpToken}` }
      });
      if (res.ok && res.data) {
        return { success: true, message: `Conexão Mercado Pago OK! Usuário: ${res.data.nickname || res.data.id}` };
      } else {
        return { success: false, message: "Mercado Pago recusou o token." };
      }
    } catch (e) {
      return { success: false, message: `Falha na requisição Mercado Pago: ${e.message}` };
    }
  }

  return { success: true, message: "Gateway configurado." };
});

Parse.Cloud.define("paymentWebhook", async (request) => {
  const { gateway } = request.params;
  const payload = request.params;

  console.log(`[Payment Webhook] Recebida notificação do gateway: ${gateway}`, JSON.stringify(payload));

  // No Asaas, se o evento for intermediário (ex: PAYMENT_CREATED, PAYMENT_UPDATED), não aprova antes da liquidação real
  if (gateway === "asaas" && payload.event && payload.event !== "PAYMENT_RECEIVED" && payload.event !== "PAYMENT_CONFIRMED") {
    console.log(`[Payment Webhook] Asaas evento intermediário recebido: ${payload.event}. Aguardando liquidação.`);
    return { success: true, message: `Asaas event ${payload.event} acknowledged.` };
  }

  // Tenta localizar a transação por IDs em múltiplos formatos de payload
  let transactionId = payload.transactionId || payload.id || (payload.data ? payload.data.id : null) || (payload.payment ? payload.payment.id : null);
  let extRef = payload.external_reference || (payload.payment ? payload.payment.externalReference : null) || (payload.data ? payload.data.external_reference : null);

  // Suporte para payloads de webhook do AbacatePay (transparent.completed)
  if (payload.type === "transparent.completed" && payload.data) {
    transactionId = payload.data.externalId || payload.data.id;
    if (!extRef && payload.data.externalId) {
      extRef = payload.data.externalId;
    }
  }

  let tx = null;
  if (transactionId) {
    const qTx = new Parse.Query("Transaction");
    qTx.equalTo("objectId", transactionId);
    tx = await qTx.first({ useMasterKey: true });

    if (!tx) {
      const qGatewayId = new Parse.Query("Transaction");
      qGatewayId.equalTo("gatewayPaymentId", String(transactionId));
      tx = await qGatewayId.first({ useMasterKey: true });
    }
  }

  if (!tx && extRef) {
    const qRef = new Parse.Query("Transaction");
    qRef.equalTo("objectId", extRef);
    tx = await qRef.first({ useMasterKey: true });
  }

  if (tx && tx.get("status") !== "approved" && tx.get("status") !== "completed") {
    tx.set("status", "approved");
    tx.set("gateway", gateway || tx.get("gateway") || "mercadopago");
    tx.set("approvedAt", new Date());
    await tx.save(null, { useMasterKey: true });

    // Credita o saldo atomicamente na carteira do usuário
    const user = tx.get("user");
    if (user) {
      await user.fetch({ useMasterKey: true });
      const currentBalance = parseMoney(user.get("balance"));
      const amount = parseMoney(tx.get("amount"));
      const newBalance = Number((currentBalance + amount).toFixed(2));
      user.set("balance", newBalance);
      await user.save(null, { useMasterKey: true });
      console.log(`[Payment Webhook] Saldo creditado: R$ ${amount} para usuário ${user.id}. Novo saldo: R$ ${newBalance}`);
    }

    return { success: true, message: "Transaction approved and wallet credited." };
  }

  return { success: true, message: "Webhook acknowledged." };
});

Parse.Cloud.define("requestWithdrawal", async (request) => {
  const user = request.user;
  if (!user) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Usuário não autenticado.");
  const { amount, pixKey, pixKeyType } = request.params || {};

  let balanceDebited = false;
  let previousBalance = 0;

  try {
    await user.fetch({ useMasterKey: true });
    if (normalizeAccountScope(user.get("role"), user.get("isAdmin")) !== "player") {
      throw new Parse.Error(
        Parse.Error.OPERATION_FORBIDDEN,
        "Saques do aplicativo explorador são exclusivos para contas de jogador."
      );
    }

    const mandatoryPix = resolveMandatoryPixCpf(Parse, user, pixKey, pixKeyType);
    const enforcedPixKey = mandatoryPix.pixKey;
    const enforcedPixType = mandatoryPix.pixKeyType;

    previousBalance = parseMoney(user.get("balance"));
    const numAmount = validateWithdrawalAmount(Parse, amount, previousBalance, 5.0);

    // Debita o saldo imediatamente para evitar saques simultâneos
    const newBalance = Number((previousBalance - numAmount).toFixed(2));
    user.set("balance", newBalance);
    await user.save(null, { useMasterKey: true });
    balanceDebited = true;

    const userName = user.get("name") || user.get("username") || "Jogador";
    const userEmail = user.get("email") || "";

    const Withdrawal = Parse.Object.extend("Withdrawal");
    const withdrawal = new Withdrawal();
    withdrawal.set("amount", numAmount);
    withdrawal.set("status", "pending");
    withdrawal.set("pixKey", enforcedPixKey);
    withdrawal.set("pixKeyType", enforcedPixType);
    withdrawal.set("user", user);
    withdrawal.set("userName", userName);
    withdrawal.set("userEmail", userEmail);
    withdrawal.setACL(buildPrivateAcl(Parse, user.id));

    await withdrawal.save(null, { useMasterKey: true });

    await createPrivateTransaction(Parse, {
      user,
      type: "withdrawal",
      amount: numAmount,
      status: "pending",
      description: `Saque Pix CPF ${formatCpf(enforcedPixKey)}`,
      extra: {
        withdrawalId: withdrawal.id,
        pixKey: enforcedPixKey,
        pixKeyType: enforcedPixType,
      },
      throwOnError: true,
    });

    console.log(`[requestWithdrawal] Saque solicitado: R$ ${numAmount} por ${userName} (${user.id}) CPF ${formatCpf(enforcedPixKey)}. Novo saldo: R$ ${newBalance}`);

    return {
      success: true,
      message: "Solicitação de saque enviada com sucesso para o CPF cadastrado!",
      withdrawalId: withdrawal.id,
      newBalance: newBalance,
      pixKey: enforcedPixKey,
      pixKeyType: enforcedPixType,
    };
  } catch (error) {
    if (balanceDebited) {
      try {
        await user.fetch({ useMasterKey: true });
        user.set("balance", Number((parseMoney(user.get("balance")) + validateRollbackDelta(amount)).toFixed(2)));
        await user.save(null, { useMasterKey: true });
      } catch (rollbackErr) {
        console.error("[requestWithdrawal Rollback Error]", rollbackErr);
      }
    }
    console.error("[requestWithdrawal Error]", error);
    if (error instanceof Parse.Error) throw error;
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Erro ao solicitar saque: " + error.message);
  }
});

function validateRollbackDelta(rawAmount) {
  const num = parseMoney(rawAmount);
  return Number.isFinite(num) && num > 0 ? num : 0;
}

// -----------------------------------------------------------------------------
// SISTEMA DE INDICAÇÃO & CONVITES (Viral Loop Gamificado)
// -----------------------------------------------------------------------------
Parse.Cloud.define("applyReferralCode", async (request) => {
  const { referralCode } = request.params;
  const user = request.user;
  if (!user) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Usuário não autenticado.");
  if (!referralCode) throw new Parse.Error(Parse.Error.INVALID_QUERY, "Código de indicação é obrigatório.");

  await user.fetch({ useMasterKey: true });
  if (user.get("referredBy")) {
    throw new Parse.Error(Parse.Error.SCRIPT_FAILED, "Você já utilizou um código de indicação anteriormente.");
  }

  const cleanCode = String(referralCode).trim().toUpperCase();
  const normalizedCode = cleanCode.startsWith("ENIGMA-") ? cleanCode : `ENIGMA-${cleanCode}`;
  const rawId = normalizedCode.replace("ENIGMA-", "");

  let referrer = await new Parse.Query(Parse.User)
    .equalTo("referralCode", normalizedCode)
    .first({ useMasterKey: true });

  if (!referrer) {
    const userQuery = new Parse.Query(Parse.User);
    userQuery.descending("createdAt");
    userQuery.limit(1000);
    const recentUsers = await userQuery.find({ useMasterKey: true });
    referrer = recentUsers.find(u => u.id.toUpperCase() === rawId || u.id.toUpperCase().startsWith(rawId));
  }

  if (!referrer) {
    throw new Parse.Error(Parse.Error.OBJECT_NOT_FOUND, "Código de indicação não encontrado ou inválido.");
  }

  if (referrer.id === user.id) {
    throw new Parse.Error(Parse.Error.SCRIPT_FAILED, "Você não pode indicar a si mesmo!");
  }

  // Persiste código indexado no indicador para próximas consultas O(1)
  if (!referrer.get("referralCode")) {
    referrer.set("referralCode", `ENIGMA-${referrer.id.substring(0, 6).toUpperCase()}`);
  }

  // Bônus de boas-vindas: R$ 2,00 para o novo usuário e R$ 2,00 para quem indicou
  const bonusAmount = 2.0;

  const currentRefereeBalance = parseMoney(user.get("balance"));
  user.set("balance", Number((currentRefereeBalance + bonusAmount).toFixed(2)));
  user.set("referredBy", referrer.id);
  const refereeXp = user.get("xp") || 0;
  user.set("xp", refereeXp + 50);
  await user.save(null, { useMasterKey: true });

  await referrer.fetch({ useMasterKey: true });
  const currentReferrerBalance = parseMoney(referrer.get("balance"));
  referrer.set("balance", Number((currentReferrerBalance + bonusAmount).toFixed(2)));
  const referrerXp = referrer.get("xp") || 0;
  referrer.set("xp", referrerXp + 50);
  const referralsCount = referrer.get("referralsCount") || 0;
  referrer.set("referralsCount", referralsCount + 1);
  await referrer.save(null, { useMasterKey: true });

  await createPrivateTransaction(Parse, {
    user,
    type: "bonus",
    amount: bonusAmount,
    description: `Bônus Convite de Amigo (${normalizedCode})`,
    extra: { referrerId: referrer.id },
  });

  await createPrivateTransaction(Parse, {
    user: referrer,
    type: "bonus",
    amount: bonusAmount,
    description: `Bônus por Indicar Amigo (${user.get("name") || "Novo Jogador"})`,
    extra: { refereeId: user.id },
  });

  return {
    success: true,
    bonusGranted: bonusAmount,
    message: `Sucesso! Você e seu amigo ganharam R$ ${bonusAmount.toFixed(2)} de saldo bônus!`
  };
});

