// Parse Cloud Code for Back4App - Admin Functions
const financialService = require('./financial_service.js');
const aiService = require('./ai_service.js');
const { normalizeInstagramHandle } = require('./security_helpers.js');

function parseMoney(value) {
  if (value === undefined || value === null) return 0.0;
  if (typeof value === 'number') return isNaN(value) ? 0.0 : value;
  let clean = String(value).replace('R$', '').replace(/\s/g, '').trim();
  if (clean.includes(',') && clean.includes('.')) {
    clean = clean.replace(/\./g, '').replace(',', '.');
  } else if (clean.includes(',')) {
    clean = clean.replace(',', '.');
  }
  const parsed = parseFloat(clean);
  return isNaN(parsed) ? 0.0 : parsed;
}

function isAdminUser(user, request) {
  if (request && request.master) return true;
  if (!user && request && request.user) user = request.user;
  if (!user) return false;
  const isAdmin = user.get("isAdmin");
  const role = (user.get("role") || "").toLowerCase();
  return isAdmin === true || role === "admin" || role === "administrador";
}

function isCreatorOrAdmin(user, request) {
  if (isAdminUser(user, request)) return true;
  if (!user && request && request.user) user = request.user;
  if (!user) return false;
  const role = (user.get("role") || "").toLowerCase();
  return role === "creator";
}

function getEffectiveTenantId(user) {
  if (!user) return "";
  return user.get("tenantId") || user.id;
}

function assertCreatorActive(user, request) {
  if (isAdminUser(user, request)) return;
  if (user.get("isBanned") === true || (user.get("tenantStatus") || "active") === "suspended") {
    throw new Parse.Error(Parse.Error.OPERATION_FORBIDDEN, "Conta/Tenant suspenso pela moderação da plataforma.");
  }
}

function assertTenantOwnership(user, request, obj) {
  if (isAdminUser(user, request)) return;
  if (!obj) return;
  const userTenant = getEffectiveTenantId(user);
  const objCreator = obj.get("creatorId") || "";
  const objOwner = obj.get("ownerId") || "";
  const objTenant = obj.get("tenantId") || "";
  const isOwner =
    objCreator === user.id ||
    objOwner === user.id ||
    (objTenant && objTenant === userTenant);
  if (!isOwner) {
    throw new Parse.Error(Parse.Error.OPERATION_FORBIDDEN, "Acesso negado: este recurso pertence a outro criador/tenant.");
  }
}

function stampTenantFields(obj, user) {
  if (!user) return;
  if (!obj.get("creatorId")) obj.set("creatorId", user.id);
  if (!obj.get("ownerId")) obj.set("ownerId", user.id);
  if (!obj.get("tenantId")) obj.set("tenantId", getEffectiveTenantId(user));
  if (!obj.get("creatorName")) {
    obj.set("creatorName", user.get("tenantName") || user.get("name") || user.get("username") || "Criador");
  }
  const userIg = user.get("creatorInstagram") || user.get("instagram") || "";
  if (!obj.get("creatorInstagram") && userIg) {
    obj.set("creatorInstagram", String(userIg).trim());
  }
}

async function resolveAdminUser(request) {
  if (request && request.master) return request.user || true;

  let user = request.user;
  const sessionToken = (request.params && request.params.sessionToken) ||
                       (request.headers && (request.headers['x-parse-session-token'] || request.headers['X-Parse-Session-Token']));

  if (!user && sessionToken) {
    try {
      const q = new Parse.Query(Parse.User);
      q.equalTo("sessionToken", sessionToken);
      user = await q.first({ useMasterKey: true });
    } catch (_) {}
  }

  if (!user) return null;

  try {
    await user.fetch({ useMasterKey: true });
  } catch (_) {}

  // 1. Verifica atributos diretos (somente administradores da plataforma)
  const isAdmin = user.get("isAdmin");
  const role = (user.get("role") || "").toLowerCase();
  if (isAdmin === true || role === "admin" || role === "administrador") {
    return user;
  }

  // 2. Verifica vínculo com Parse Roles administrativas no Back4App
  try {
    const roleQuery = new Parse.Query(Parse.Role);
    roleQuery.equalTo("users", user);
    const roles = await roleQuery.find({ useMasterKey: true });
    for (const r of roles) {
      const name = (r.get("name") || "").toLowerCase();
      if (name === "admin" || name === "administrador") {
        return user;
      }
    }
  } catch (_) {}

  return null;
}


Parse.Cloud.define("getAdminDashboardData", async (request) => {
  const user = request.user;
  if (!isAdminUser(user, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Admin required.");
  try {
    const usersQuery = new Parse.Query(Parse.User);
    const usersCount = await usersQuery.count({ useMasterKey: true });

    const eventsQuery = new Parse.Query("Event");
    eventsQuery.equalTo("status", "open");
    const activeEventsCount = await eventsQuery.count({ useMasterKey: true });

    const depositsQuery = new Parse.Query("Transaction");
    depositsQuery.equalTo("type", "deposit");
    const totalDepositsCount = await depositsQuery.count({ useMasterKey: true });

    const withdrawalsQuery = new Parse.Query("Withdrawal");
    withdrawalsQuery.equalTo("status", "pending");
    const pendingWithdrawalsCount = await withdrawalsQuery.count({ useMasterKey: true });

    const totalEventsQuery = new Parse.Query('Event');
    const totalEventsCount = await totalEventsQuery.count({ useMasterKey: true }).catch(() => activeEventsCount);

    const enigmasQuery = new Parse.Query('Enigma');
    const totalEnigmasCount = await enigmasQuery.count({ useMasterKey: true }).catch(() => 0);

    const bannersQuery = new Parse.Query('Banner');
    const totalBannersCount = await bannersQuery.count({ useMasterKey: true }).catch(() => 0);

    const hintsQuery = new Parse.Query('Hint');
    const totalHintsCount = await hintsQuery.count({ useMasterKey: true }).catch(() => 0);

    return {
      users: usersCount,
      activeEvents: activeEventsCount,
      totalEvents: totalEventsCount,
      totalEnigmas: totalEnigmasCount,
      totalBanners: totalBannersCount,
      totalHints: totalHintsCount,
      totalDeposits: totalDepositsCount,
      pendingWithdrawals: pendingWithdrawalsCount
    };
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Error fetching dashboard data: " + error.message);
  }
});

Parse.Cloud.define("listAllUsers", async (request) => {
  const user = request.user;
  if (!isAdminUser(user, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Admin required.");
  try {
    const query = new Parse.Query(Parse.User);
    query.limit(1000);
    const users = await query.find({ useMasterKey: true });

    return users.map(user => {
      return {
        objectId: user.id,
        email: user.get("email") || "",
        name: user.get("name") || "",
        role: user.get("role") || "player",
        isAdmin: user.get("isAdmin") || false,
        isBanned: user.get("isBanned") || false,
        tenantId: user.get("tenantId") || user.id,
        tenantName: user.get("tenantName") || user.get("name") || "",
        tenantStatus: user.get("tenantStatus") || "active",
        commissionRate: user.get("commissionRate") ?? 10,
        maxActiveEvents: user.get("maxActiveEvents") ?? 10,
        photoURL: user.get("photoURL") || null,
        cpf: user.get("cpf") || "",
        phone: user.get("phone") || "",
        walletBalance: user.get("balance") || 0,
        referralsCount: user.get("referralsCount") || 0,
        referredBy: user.get("referredBy") || "",
        xp: user.get("xp") || 0,
        league: user.get("league") || "Bronze",
        createdAt: user.createdAt
      };
    });
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Error fetching users: " + error.message);
  }
});

Parse.Cloud.define("grantAdminRole", async (request) => {
  const admin = request.user;
  if (!isAdminUser(admin, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Admin required.");
  const { objectId } = request.params;
  if (!objectId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "objectId is required.");

  try {
    const query = new Parse.Query(Parse.User);
    const user = await query.get(objectId, { useMasterKey: true });
    user.set("isAdmin", true);
    await user.save(null, { useMasterKey: true });
    return { success: true, message: "Admin role granted." };
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Error granting admin role: " + error.message);
  }
});

Parse.Cloud.define("getFraudLogs", async (request) => {
  const admin = request.user;
  if (!isAdminUser(admin, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Admin required.");

  try {
    const FraudLog = Parse.Object.extend("FraudLog");
    const query = new Parse.Query(FraudLog);
    query.include("user");
    query.descending("createdAt");
    query.limit(100);
    const logs = await query.find({ useMasterKey: true });

    return logs.map(log => {
      const u = log.get("user");
      return {
        objectId: log.id,
        reason: log.get("reason") || "Atividade Suspeita",
        speedKmH: log.get("speedKmH") || null,
        eventId: log.get("eventId") || null,
        enigmaId: log.get("enigmaId") || null,
        createdAt: log.createdAt,
        user: u ? {
          objectId: u.id,
          name: u.get("name") || u.get("username") || "Explorador",
          email: u.get("email") || "",
          cpf: u.get("cpf") || "",
          isBanned: u.get("isBanned") || false
        } : null
      };
    });
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Erro ao buscar logs de fraude: " + error.message);
  }
});

Parse.Cloud.define("toggleBanUser", async (request) => {
  const admin = request.user;
  if (!isAdminUser(admin, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Admin required.");
  const { userId, isBanned } = request.params;
  if (!userId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "userId is required.");

  try {
    const query = new Parse.Query(Parse.User);
    const user = await query.get(userId, { useMasterKey: true });
    user.set("isBanned", isBanned === true);
    await user.save(null, { useMasterKey: true });
    return { success: true, isBanned: isBanned === true, message: isBanned ? "Usuário banido com sucesso." : "Banimento removido." };
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Erro ao alterar banimento: " + error.message);
  }
});

Parse.Cloud.define("revokeAdminRole", async (request) => {
  const admin = request.user;
  if (!isAdminUser(admin, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Admin required.");
  const { objectId } = request.params;
  if (!objectId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "objectId is required.");

  try {
    const query = new Parse.Query(Parse.User);
    const user = await query.get(objectId, { useMasterKey: true });
    user.set("isAdmin", false);
    await user.save(null, { useMasterKey: true });
    return { success: true, message: "Admin role revoked." };
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Error revoking admin role: " + error.message);
  }
});

Parse.Cloud.define("toggleUserBan", async (request) => {
  const admin = request.user;
  if (!isAdminUser(admin, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Admin required.");
  const { objectId } = request.params;
  if (!objectId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "objectId is required.");

  try {
    const query = new Parse.Query(Parse.User);
    const user = await query.get(objectId, { useMasterKey: true });
    const currentBanStatus = user.get("isBanned") || false;
    user.set("isBanned", !currentBanStatus);
    await user.save(null, { useMasterKey: true });
    return { success: true, isBanned: !currentBanStatus };
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Error toggling user ban status: " + error.message);
  }
});

Parse.Cloud.define("createOrUpdateEvent", async (request) => {
  const user = request.user;
  if (!isCreatorOrAdmin(user, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a criadores ou administradores.");
  assertCreatorActive(user, request);
  const { eventId, data } = request.params;

  try {
    await user.fetch({ useMasterKey: true });

    const rawIg = data && (data.creatorInstagram !== undefined ? data.creatorInstagram : data.instagram);
    let incomingIg = "";
    if (rawIg !== undefined && String(rawIg).trim() !== "") {
      incomingIg = normalizeInstagramHandle(rawIg);
      if (!incomingIg) {
        throw new Parse.Error(
          Parse.Error.VALIDATION_ERROR,
          "Informe um @ do Instagram válido (ex: @seu_perfil)."
        );
      }
    }

    const Event = Parse.Object.extend("Event");
    let event;

    if (eventId) {
      const query = new Parse.Query(Event);
      event = await query.get(eventId, { useMasterKey: true });
      assertTenantOwnership(user, request, event);
    } else {
      if (!isAdminUser(user, request)) {
        const maxActive = user.get("maxActiveEvents") ?? 10;
        const countQ = new Parse.Query(Event);
        countQ.equalTo("creatorId", user.id);
        const existingCount = await countQ.count({ useMasterKey: true });
        if (existingCount >= maxActive) {
          throw new Parse.Error(Parse.Error.OPERATION_FORBIDDEN, `Limite de ${maxActive} eventos atingido para este tenant.`);
        }
      }
      event = new Event();
      stampTenantFields(event, user);
      event.set("moderationStatus", "approved");
    }

    const profileIg = normalizeInstagramHandle(user.get("creatorInstagram") || user.get("instagram") || "");
    const existingEventIg = eventId ? normalizeInstagramHandle(event.get("creatorInstagram") || "") : "";
    const resolvedIg = incomingIg || existingEventIg || profileIg;

    if (!isAdminUser(user, request) && !resolvedIg) {
      throw new Parse.Error(
        Parse.Error.VALIDATION_ERROR,
        "Informe o seu @ do Instagram para criar o primeiro evento."
      );
    }

    if (data) {
      for (const key in data) {
        if (key === "creatorInstagram" || key === "instagram") {
          continue;
        }
        if (!isAdminUser(user, request) && (key === "creatorId" || key === "ownerId" || key === "tenantId" || key === "moderationStatus")) {
          continue;
        }
        event.set(key, data[key]);
      }
    }

    if (resolvedIg) {
      event.set("creatorInstagram", resolvedIg);
    }

    await event.save(null, { useMasterKey: true });

    if (resolvedIg && user.get("creatorInstagram") !== resolvedIg && (incomingIg || !profileIg)) {
      user.set("creatorInstagram", resolvedIg);
      await user.save(null, { useMasterKey: true });
    }

    return {
      success: true,
      eventId: event.id,
      creatorInstagram: resolvedIg || null,
    };
  } catch (error) {
    if (error instanceof Parse.Error) throw error;
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Error saving event: " + error.message);
  }
});

Parse.Cloud.define("deleteEvent", async (request) => {
  const user = request.user;
  if (!isCreatorOrAdmin(user, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a criadores ou administradores.");
  assertCreatorActive(user, request);
  const { eventId } = request.params;
  if (!eventId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "eventId is required.");

  try {
    const Event = Parse.Object.extend("Event");
    const query = new Parse.Query(Event);
    const event = await query.get(eventId, { useMasterKey: true });
    assertTenantOwnership(user, request, event);

    // Excluir fases e enigmas vinculados
    const Phase = Parse.Object.extend("Phase");
    const phaseQuery = new Parse.Query(Phase);
    phaseQuery.equalTo("event", event);
    const phases = await phaseQuery.find({ useMasterKey: true });
    for (const p of phases) {
      await p.destroy({ useMasterKey: true });
    }

    const Enigma = Parse.Object.extend("Enigma");
    const enigmaQuery = new Parse.Query(Enigma);
    enigmaQuery.equalTo("event", event);
    const enigmas = await enigmaQuery.find({ useMasterKey: true });
    for (const e of enigmas) {
      await e.destroy({ useMasterKey: true });
    }

    await event.destroy({ useMasterKey: true });
    return { success: true, message: "Event and associated records deleted." };
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Error deleting event: " + error.message);
  }
});

Parse.Cloud.define("createOrUpdateEnigma", async (request) => {
  const user = request.user;
  if (!isCreatorOrAdmin(user, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a criadores ou administradores.");
  assertCreatorActive(user, request);
  const { enigmaId, eventId, phaseId, data } = request.params;

  try {
    const Enigma = Parse.Object.extend("Enigma");
    let enigma;

    if (enigmaId) {
      const query = new Parse.Query(Enigma);
      enigma = await query.get(enigmaId, { useMasterKey: true });
      assertTenantOwnership(user, request, enigma);
    } else {
      enigma = new Enigma();
      stampTenantFields(enigma, user);
    }

    if (eventId) {
      const Event = Parse.Object.extend("Event");
      const evCheck = await new Parse.Query(Event).get(eventId, { useMasterKey: true });
      assertTenantOwnership(user, request, evCheck);
      const eventPointer = new Event();
      eventPointer.id = eventId;
      enigma.set("event", eventPointer);
      enigma.set("eventId", eventId);
    }

    if (phaseId) {
      const Phase = Parse.Object.extend("Phase");
      const phasePointer = new Phase();
      phasePointer.id = phaseId;
      enigma.set("phase", phasePointer);
      enigma.set("phaseId", phaseId);
    } else if (phaseId === null || phaseId === '') {
      enigma.unset("phase");
      enigma.unset("phaseId");
    }

    if (data) {
      for (const key in data) {
        if (key === "prize") {
          enigma.set("prize", String(data[key] !== undefined && data[key] !== null ? data[key] : "0"));
        } else if (key === "code") {
          enigma.set("code", String(data[key] !== undefined && data[key] !== null ? data[key] : "").trim());
        } else if (key === "acceptedAnswers") {
          const arr = Array.isArray(data[key])
            ? data[key].map((item) => String(item || "").trim()).filter(Boolean)
            : [];
          enigma.set("acceptedAnswers", arr);
        } else {
          enigma.set(key, data[key]);
        }
      }
    }

    // Se o evento for Classic, enigmas não possuem prêmio individual
    if (eventId) {
      const Event = Parse.Object.extend("Event");
      const evQuery = new Parse.Query(Event);
      const evObj = await evQuery.get(eventId, { useMasterKey: true });
      if (evObj && (evObj.get("eventType") === "classic" || evObj.get("eventType") === "Classic")) {
        enigma.set("prize", "0");
      }
    }

    await enigma.save(null, { useMasterKey: true });
    return { success: true, enigmaId: enigma.id };
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Error saving enigma: " + error.message);
  }
});

Parse.Cloud.define("deleteEnigma", async (request) => {
  const user = request.user;
  if (!isCreatorOrAdmin(user, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a criadores ou administradores.");
  assertCreatorActive(user, request);
  const { enigmaId } = request.params;
  if (!enigmaId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "enigmaId is required.");

  try {
    const Enigma = Parse.Object.extend("Enigma");
    const query = new Parse.Query(Enigma);
    const enigma = await query.get(enigmaId, { useMasterKey: true });
    assertTenantOwnership(user, request, enigma);
    await enigma.destroy({ useMasterKey: true });
    return { success: true, message: "Enigma deleted." };
  } catch (error) {
    if (error instanceof Parse.Error) throw error;
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Error deleting enigma: " + error.message);
  }
});

Parse.Cloud.define("createOrUpdateHint", async (request) => {
  const user = request.user;
  if (!isCreatorOrAdmin(user, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a criadores ou administradores.");
  assertCreatorActive(user, request);
  const { hintId, data } = request.params;

  try {
    const Hint = Parse.Object.extend("Hint");
    let hint;

    if (hintId) {
      const query = new Parse.Query(Hint);
      hint = await query.get(hintId, { useMasterKey: true });
      assertTenantOwnership(user, request, hint);
    } else {
      hint = new Hint();
      stampTenantFields(hint, user);
    }

    if (data) {
      for (const key in data) {
        if (!isAdminUser(user, request) && (key === "creatorId" || key === "ownerId" || key === "tenantId")) {
          continue;
        }
        if (key === "order") {
          hint.set("order", parseInt(data[key], 10) || 1);
        } else if (key === "price") {
          hint.set("price", parseMoney(data[key]));
        } else {
          hint.set(key, data[key]);
        }
      }
    }

    await hint.save(null, { useMasterKey: true });
    return { success: true, hintId: hint.id };
  } catch (error) {
    if (error instanceof Parse.Error) throw error;
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Error saving hint: " + error.message);
  }
});

Parse.Cloud.define("deleteHint", async (request) => {
  const user = request.user;
  if (!isCreatorOrAdmin(user, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a criadores ou administradores.");
  assertCreatorActive(user, request);
  const { hintId } = request.params;
  if (!hintId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "hintId is required.");

  try {
    const Hint = Parse.Object.extend("Hint");
    const query = new Parse.Query(Hint);
    const hint = await query.get(hintId, { useMasterKey: true });
    assertTenantOwnership(user, request, hint);
    await hint.destroy({ useMasterKey: true });
    return { success: true, message: "Hint deleted." };
  } catch (error) {
    if (error instanceof Parse.Error) throw error;
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Error deleting hint: " + error.message);
  }
});

Parse.Cloud.define("createOrUpdateBanner", async (request) => {
  const user = request.user;
  if (!isAdminUser(user, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Admin required.");
  const { bannerId, data } = request.params;

  try {
    const Banner = Parse.Object.extend("Banner");
    let banner;

    if (bannerId) {
      const query = new Parse.Query(Banner);
      banner = await query.get(bannerId, { useMasterKey: true });
    } else {
      banner = new Banner();
    }

    if (data) {
      for (const key in data) {
        banner.set(key, data[key]);
      }
    }

    await banner.save(null, { useMasterKey: true });
    return { success: true, bannerId: banner.id };
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Error saving banner: " + error.message);
  }
});

Parse.Cloud.define("deleteBanner", async (request) => {
  const user = request.user;
  if (!isAdminUser(user, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Admin required.");
  const { bannerId } = request.params;
  if (!bannerId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "bannerId is required.");

  try {
    const Banner = Parse.Object.extend("Banner");
    const query = new Parse.Query(Banner);
    const banner = await query.get(bannerId, { useMasterKey: true });
    await banner.destroy({ useMasterKey: true });
    return { success: true, message: "Banner deleted." };
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Error deleting banner: " + error.message);
  }
});

Parse.Cloud.define("processWithdrawal", async (request) => {
  const adminUser = await resolveAdminUser(request);
  if (!adminUser) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a administradores.");
  const user = adminUser instanceof Parse.User ? adminUser : (request.user || adminUser);
  const { withdrawalId, objectId, action, receipt, rejectionReason } = request.params;
  if (!withdrawalId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "withdrawalId is required.");

  try {
    const Withdrawal = Parse.Object.extend("Withdrawal");
    const query = new Parse.Query(Withdrawal);
    query.include("user");
    const withdrawal = await query.get(withdrawalId, { useMasterKey: true });

    const targetUserId = objectId || (withdrawal.get("user") ? withdrawal.get("user").id : null);
    let targetUser = null;
    if (targetUserId) {
      const userQuery = new Parse.Query(Parse.User);
      targetUser = await userQuery.get(targetUserId, { useMasterKey: true });
    }

    if (action === 'reject') {
      withdrawal.set("status", "rejected");
      withdrawal.set("rejectionReason", rejectionReason || "Solicitação rejeitada pelo administrador.");
      withdrawal.set("processedAt", new Date());
      withdrawal.set("processedByAdmin", user.id);
      await withdrawal.save(null, { useMasterKey: true });

      // Estorna o valor do saque imediatamente de volta para a carteira do usuário
      if (targetUser) {
        const currentBalance = parseMoney(targetUser.get("balance"));
        const amount = parseMoney(withdrawal.get("amount"));
        const newBalance = Number((currentBalance + amount).toFixed(2));
        targetUser.set("balance", newBalance);
        await targetUser.save(null, { useMasterKey: true });
      }

      // Atualiza transação correspondente se existir
      const qTx = new Parse.Query("Transaction");
      qTx.equalTo("withdrawalId", withdrawalId);
      const tx = await qTx.first({ useMasterKey: true });
      if (tx) {
        tx.set("status", "rejected");
        tx.set("rejectionReason", rejectionReason || "Rejeitado e estornado");
        await tx.save(null, { useMasterKey: true });
      }

      return {
        success: true,
        message: "Saque rejeitado e valor estornado para a carteira com sucesso!",
        status: "rejected"
      };
    } else if (action === 'auto_payout') {
      // PAGAMENTO AUTOMÁTICO VIA API (Asaas, Mercado Pago, Efi Bank)
      const payoutResult = await financialService.executeAutomaticPayout({
        withdrawal,
        targetUser,
        adminUser: user
      });

      const finalReceipt = payoutResult.receipt || `AUTOPAYOUT-${Date.now()}`;
      withdrawal.set("status", "completed");
      withdrawal.set("receipt", finalReceipt);
      withdrawal.set("payoutGateway", payoutResult.gateway || "api");
      withdrawal.set("payoutMethod", "auto_api");
      withdrawal.set("processedAt", new Date());
      withdrawal.set("processedByAdmin", user.id);
      await withdrawal.save(null, { useMasterKey: true });

      // Atualiza transação correspondente para 'completed'
      const qTx = new Parse.Query("Transaction");
      qTx.equalTo("withdrawalId", withdrawalId);
      const tx = await qTx.first({ useMasterKey: true });
      if (tx) {
        tx.set("status", "completed");
        tx.set("receipt", finalReceipt);
        tx.set("gateway", payoutResult.gateway || "api");
        await tx.save(null, { useMasterKey: true });
      }

      return {
        success: true,
        message: payoutResult.message || "Pagamento automático Pix realizado com sucesso!",
        receipt: finalReceipt,
        gateway: payoutResult.gateway,
        isSimulated: !!payoutResult.isSimulated,
        status: "completed"
      };
    } else {
      // APROVAÇÃO MANUAL (Comprovante informado ou padrão)
      const manualReceipt = receipt && receipt.trim().length > 0 ? receipt.trim() : "Transferência Pix manual confirmada pelo administrador";
      withdrawal.set("status", "completed");
      withdrawal.set("receipt", manualReceipt);
      withdrawal.set("payoutMethod", "manual");
      withdrawal.set("processedAt", new Date());
      withdrawal.set("processedByAdmin", user.id);
      await withdrawal.save(null, { useMasterKey: true });

      // Atualiza transação correspondente se existir
      const qTx = new Parse.Query("Transaction");
      qTx.equalTo("withdrawalId", withdrawalId);
      const tx = await qTx.first({ useMasterKey: true });
      if (tx) {
        tx.set("status", "completed");
        tx.set("receipt", manualReceipt);
        await tx.save(null, { useMasterKey: true });
      }

      return {
        success: true,
        message: "Saque aprovado manualmente com sucesso!",
        receipt: manualReceipt,
        status: "completed"
      };
    }
  } catch (error) {
    console.error("[processWithdrawal Error]", error);
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Erro ao processar saque: " + error.message);
  }
});

Parse.Cloud.define("approveDepositManual", async (request) => {
  const adminUser = await resolveAdminUser(request);
  if (!adminUser) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a administradores.");
  const user = adminUser instanceof Parse.User ? adminUser : (request.user || adminUser);
  const { transactionId } = request.params;
  if (!transactionId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "transactionId is required.");

  try {
    const Transaction = Parse.Object.extend("Transaction");
    const query = new Parse.Query(Transaction);
    const tx = await query.get(transactionId, { useMasterKey: true });

    if (tx.get("status") === "approved") {
      return { success: true, message: "Transação já estava aprovada." };
    }

    tx.set("status", "approved");
    tx.set("approvedAt", new Date());
    tx.set("manualApprovalBy", user.id);
    await tx.save(null, { useMasterKey: true });

    const targetUser = tx.get("user");
    if (targetUser) {
      await targetUser.fetch({ useMasterKey: true });
      const currentBalance = parseMoney(targetUser.get("balance"));
      const amount = parseMoney(tx.get("amount"));
      targetUser.set("balance", Number((currentBalance + amount).toFixed(2)));
      await targetUser.save(null, { useMasterKey: true });
    }

    return { success: true, message: "Depósito aprovado com sucesso e saldo creditado." };
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Erro ao aprovar depósito: " + error.message);
  }
});

Parse.Cloud.define("cancelDeposit", async (request) => {
  const adminUser = await resolveAdminUser(request);
  if (!adminUser) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a administradores.");
  const user = adminUser instanceof Parse.User ? adminUser : (request.user || adminUser);
  const { transactionId, reason } = request.params;
  if (!transactionId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "transactionId is required.");

  try {
    const Transaction = Parse.Object.extend("Transaction");
    const query = new Parse.Query(Transaction);
    const tx = await query.get(transactionId, { useMasterKey: true });

    if (tx.get("status") === "approved" || tx.get("status") === "completed") {
      throw new Error("Não é possível cancelar uma transação já aprovada e creditada.");
    }

    tx.set("status", "cancelled");
    tx.set("cancellationReason", reason || "Cancelado pelo administrador.");
    tx.set("cancelledAt", new Date());
    tx.set("cancelledByAdmin", user.id);
    await tx.save(null, { useMasterKey: true });

    return { success: true, message: "Depósito pendente cancelado com sucesso." };
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Erro ao cancelar depósito: " + error.message);
  }
});

Parse.Cloud.define("getAdminFinancialData", async (request) => {
  const adminUser = await resolveAdminUser(request);
  if (!adminUser) {
    throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a administradores.");
  }

  try {
    const wQuery = new Parse.Query("Withdrawal");
    wQuery.include("user");
    wQuery.descending("createdAt");
    wQuery.limit(500);
    const withdrawals = await wQuery.find({ useMasterKey: true });

    const tQuery = new Parse.Query("Transaction");
    tQuery.include("user");
    tQuery.descending("createdAt");
    tQuery.limit(1000);
    const transactions = await tQuery.find({ useMasterKey: true });

    const serializedWithdrawals = withdrawals.map(w => {
      const json = w.toJSON();
      const u = w.get("user");
      const userName = w.get("userName") || (u ? (u.get("name") || u.get("username")) : "") || "Jogador";
      const userEmail = w.get("userEmail") || (u ? u.get("email") : "") || "";
      const userId = u ? u.id : (w.get("userId") || "");

      return {
        ...json,
        objectId: w.id,
        amount: parseMoney(w.get("amount")),
        status: w.get("status") || "pending",
        pixKey: w.get("pixKey") || "",
        pixKeyType: w.get("pixKeyType") || "CHAVE_ALEATORIA",
        userName: userName,
        userEmail: userEmail,
        userId: userId,
        approvedBy: w.get("approvedBy") || "",
        rejectionReason: w.get("rejectionReason") || "",
        receipt: w.get("receipt") || null,
        payoutGateway: w.get("payoutGateway") || w.get("gateway") || "",
        payoutMethod: w.get("payoutMethod") || "",
        processedAt: w.get("processedAt") ? w.get("processedAt").toISOString() : null,
        createdAt: w.createdAt ? w.createdAt.toISOString() : (json.createdAt || null),
        updatedAt: w.updatedAt ? w.updatedAt.toISOString() : (json.updatedAt || null),
      };
    });

    const serializedTransactions = transactions.map(t => {
      const json = t.toJSON();
      const u = t.get("user");
      const userName = (u ? (u.get("name") || u.get("username")) : "") || "Jogador";
      const userEmail = (u ? u.get("email") : "") || "";
      const userId = u ? u.id : "";

      return {
        ...json,
        objectId: t.id,
        amount: parseMoney(t.get("amount")),
        type: t.get("type") || "other",
        status: t.get("status") || "pending",
        description: t.get("description") || "",
        gateway: t.get("gateway") || "",
        pixKey: t.get("pixKey") || "",
        pixKeyType: t.get("pixKeyType") || "",
        withdrawalId: t.get("withdrawalId") || "",
        receipt: t.get("receipt") || null,
        rejectionReason: t.get("rejectionReason") || "",
        userName: userName,
        userEmail: userEmail,
        userId: userId,
        createdAt: t.createdAt ? t.createdAt.toISOString() : (json.createdAt || null),
        updatedAt: t.updatedAt ? t.updatedAt.toISOString() : (json.updatedAt || null),
      };
    });

    return {
      success: true,
      withdrawals: serializedWithdrawals,
      transactions: serializedTransactions,
    };
  } catch (error) {
    console.error("[getAdminFinancialData Error]", error);
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Erro ao processar dados financeiros: " + error.message);
  }
});

Parse.Cloud.define("toggleEventStatus", async (request) => {
  const { eventId, newStatus } = request.params;
  const user = request.user;
  if (!isCreatorOrAdmin(user, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a criadores ou administradores.");
  assertCreatorActive(user, request);
  if (!eventId || !newStatus) throw new Parse.Error(Parse.Error.INVALID_QUERY, "eventId and newStatus are required.");

  try {
    const Event = Parse.Object.extend("Event");
    const query = new Parse.Query(Event);
    const event = await query.get(eventId, { useMasterKey: true });
    assertTenantOwnership(user, request, event);
    if (!isAdminUser(user, request)) {
      const modStatus = (event.get("moderationStatus") || "approved").toLowerCase();
      if ((modStatus === "rejected" || modStatus === "suspended") && newStatus === "open") {
        throw new Parse.Error(Parse.Error.OPERATION_FORBIDDEN, "Este evento está bloqueado pela moderação da plataforma.");
      }
    }
    event.set("status", newStatus);
    await event.save(null, { useMasterKey: true });
    return { success: true };
  } catch (error) {
    if (error instanceof Parse.Error) throw error;
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, error.message);
  }
});

Parse.Cloud.define("getFindAndWinStats", async (request) => {
  const { eventId } = request.params;
  const user = request.user;
  if (!isCreatorOrAdmin(user, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a criadores ou administradores.");
  if (!eventId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "eventId is required.");

  try {
    const userQuery = new Parse.Query(Parse.User);
    const totalSubscribed = await userQuery.count({ useMasterKey: true });
    return { totalPlayers: totalSubscribed, completionRate: 0 };
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, error.message);
  }
});

Parse.Cloud.define("createOrUpdatePhase", async (request) => {
  const { eventId, phaseId, data } = request.params;
  const user = request.user;
  if (!isCreatorOrAdmin(user, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a criadores ou administradores.");
  assertCreatorActive(user, request);
  if (!eventId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "eventId is required.");

  try {
    const Event = Parse.Object.extend("Event");
    const evObj = await new Parse.Query(Event).get(eventId, { useMasterKey: true });
    assertTenantOwnership(user, request, evObj);

    const Phase = Parse.Object.extend("Phase");
    let phase;

    if (phaseId) {
      const query = new Parse.Query(Phase);
      phase = await query.get(phaseId, { useMasterKey: true });
      assertTenantOwnership(user, request, phase);
    } else {
      phase = new Phase();
      const eventPointer = new Event();
      eventPointer.id = eventId;
      phase.set("event", eventPointer);
      phase.set("eventId", eventId);
      stampTenantFields(phase, user);
    }

    if (data) {
      for (const key in data) {
        phase.set(key, data[key]);
      }
    }

    await phase.save(null, { useMasterKey: true });
    return { success: true, phaseId: phase.id };
  } catch (error) {
    if (error instanceof Parse.Error) throw error;
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Error saving phase: " + error.message);
  }
});

Parse.Cloud.define("deletePhase", async (request) => {
  const { eventId, phaseId } = request.params;
  const user = request.user;
  if (!isCreatorOrAdmin(user, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a criadores ou administradores.");
  assertCreatorActive(user, request);
  if (!phaseId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "phaseId is required.");

  try {
    const Phase = Parse.Object.extend("Phase");
    const query = new Parse.Query(Phase);
    const phase = await query.get(phaseId, { useMasterKey: true });
    assertTenantOwnership(user, request, phase);

    // Excluir enigmas pertencentes a esta fase
    const Enigma = Parse.Object.extend("Enigma");
    const enigmaQuery = new Parse.Query(Enigma);
    enigmaQuery.equalTo("phase", phase);
    const phaseEnigmas = await enigmaQuery.find({ useMasterKey: true });
    for (const e of phaseEnigmas) {
      await e.destroy({ useMasterKey: true });
    }

    await phase.destroy({ useMasterKey: true });
    return { success: true, message: "Fase e enigmas excluídos." };
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Error deleting phase: " + error.message);
  }
});

Parse.Cloud.define("assignHintToEnigma", async (request) => {
  const user = request.user;
  if (!isCreatorOrAdmin(user, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a criadores ou administradores.");
  assertCreatorActive(user, request);

  const { hintId, enigmaId, eventId, eventName } = request.params;

  if (!hintId) throw new Parse.Error(400, "hintId is required.");

  const Hint = Parse.Object.extend("Hint");
  const hintQuery = new Parse.Query(Hint);
  const hint = await hintQuery.get(hintId, { useMasterKey: true });
  assertTenantOwnership(user, request, hint);

  const Enigma = Parse.Object.extend("Enigma");

  if (!enigmaId) {
    const currentEnigmaId = hint.get("linkedEnigmaId");
    if (currentEnigmaId) {
      const enigmaQuery = new Parse.Query(Enigma);
      try {
        const oldEnigma = await enigmaQuery.get(currentEnigmaId, { useMasterKey: true });
        oldEnigma.remove("linkedHints", hintId);
        await oldEnigma.save(null, { useMasterKey: true });
      } catch (e) {
        // Enigma might have been deleted, ignore
      }
    }
    hint.unset("linkedEnigmaId");
    hint.unset("linkedEventName");
    hint.unset("linkedEventId");
    await hint.save(null, { useMasterKey: true });
    return { success: true };
  }

  if (hint.get("linkedEnigmaId")) {
    throw new Parse.Error(400, "Dica já está vinculada a outro enigma. Desvincule primeiro.");
  }

  const enigmaQuery = new Parse.Query(Enigma);
  const enigma = await enigmaQuery.get(enigmaId, { useMasterKey: true });

  enigma.addUnique("linkedHints", hintId);
  await enigma.save(null, { useMasterKey: true });

  hint.set("linkedEnigmaId", enigmaId);
  hint.set("linkedEventId", eventId);
  hint.set("linkedEventName", eventName || "Evento");
  await hint.save(null, { useMasterKey: true });

  return { success: true };
});

Parse.Cloud.define("updateUserRole", async (request) => {
  const admin = request.user;
  if (!isAdminUser(admin, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Admin required.");

  const { objectId, role } = request.params;
  if (!objectId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "objectId is required.");
  if (!role) throw new Parse.Error(Parse.Error.INVALID_QUERY, "role is required.");

  try {
    const query = new Parse.Query(Parse.User);
    const user = await query.get(objectId, { useMasterKey: true });
    user.set("role", role);
    await user.save(null, { useMasterKey: true });
    return { success: true, message: "User role updated successfully." };
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Error updating user role: " + error.message);
  }
});

// =============================================================================
// GOVERNANÇA BACKOFFICE: MODERAÇÃO DE EVENTOS & GESTÃO MULTI-TENANT
// =============================================================================

Parse.Cloud.define("listEventsForModeration", async (request) => {
  const adminUser = await resolveAdminUser(request);
  if (!adminUser) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a administradores da plataforma.");

  try {
    const eventQuery = new Parse.Query("Event");
    eventQuery.descending("createdAt");
    eventQuery.limit(200);
    const events = await eventQuery.find({ useMasterKey: true });

    const enigmaQuery = new Parse.Query("Enigma");
    enigmaQuery.limit(1000);
    const enigmas = await enigmaQuery.find({ useMasterKey: true });

    const enigmasByEvent = {};
    for (const en of enigmas) {
      const evId = en.get("eventId") || (en.get("event") ? en.get("event").id : "");
      if (evId) {
        enigmasByEvent[evId] = (enigmasByEvent[evId] || 0) + 1;
      }
    }

    const userIds = new Set();
    for (const ev of events) {
      const cid = ev.get("creatorId") || ev.get("ownerId");
      if (cid) userIds.add(cid);
    }

    const creatorsById = {};
    if (userIds.size > 0) {
      const uq = new Parse.Query(Parse.User);
      uq.containedIn("objectId", Array.from(userIds));
      uq.limit(500);
      const users = await uq.find({ useMasterKey: true });
      for (const u of users) {
        creatorsById[u.id] = u;
      }
    }

    return {
      success: true,
      events: events.map((ev) => {
        const creatorId = ev.get("creatorId") || ev.get("ownerId") || "";
        const creator = creatorsById[creatorId];
        return {
          objectId: ev.id,
          title: ev.get("title") || ev.get("name") || "Evento Sem Título",
          description: ev.get("description") || "",
          location: ev.get("location") || "Não definido",
          eventType: ev.get("eventType") || "classic",
          status: ev.get("status") || "draft",
          moderationStatus: ev.get("moderationStatus") || "approved",
          moderationNotes: ev.get("moderationNotes") || "",
          moderatedAt: ev.get("moderatedAt") ? ev.get("moderatedAt").toISOString() : null,
          prize: ev.get("prize") || ev.get("prizePool") || "R$ 0,00",
          prizeType: ev.get("prizeType") || "dinheiro",
          price: parseMoney(ev.get("price")),
          playerCount: ev.get("playerCount") || 0,
          enigmasCount: enigmasByEvent[ev.id] || 0,
          creatorId,
          tenantId: ev.get("tenantId") || (creator ? getEffectiveTenantId(creator) : "GLOBAL"),
          creatorName: ev.get("creatorName") || (creator ? (creator.get("tenantName") || creator.get("name") || creator.get("username")) : "Plataforma"),
          creatorEmail: creator ? (creator.get("email") || "") : "",
          tenantStatus: creator ? (creator.get("tenantStatus") || "active") : "active",
          createdAt: ev.createdAt ? ev.createdAt.toISOString() : null,
        };
      }),
    };
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Erro ao listar eventos para moderação: " + error.message);
  }
});

Parse.Cloud.define("inspectEventForModeration", async (request) => {
  const adminUser = await resolveAdminUser(request);
  if (!adminUser) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a administradores da plataforma.");
  const { eventId } = request.params;
  if (!eventId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "eventId is required.");

  try {
    const Event = Parse.Object.extend("Event");
    const ev = await new Parse.Query(Event).get(eventId, { useMasterKey: true });

    const evPointer = new Event();
    evPointer.id = eventId;

    const pQ1 = new Parse.Query("Phase").equalTo("event", evPointer);
    const pQ2 = new Parse.Query("Phase").equalTo("eventId", eventId);
    const phases = await Parse.Query.or(pQ1, pQ2).ascending("order").find({ useMasterKey: true });

    const eQ1 = new Parse.Query("Enigma").equalTo("event", evPointer);
    const eQ2 = new Parse.Query("Enigma").equalTo("eventId", eventId);
    const enigmas = await Parse.Query.or(eQ1, eQ2).ascending("order").find({ useMasterKey: true });

    return {
      success: true,
      event: {
        objectId: ev.id,
        title: ev.get("title") || ev.get("name") || "Evento",
        description: ev.get("description") || "",
        location: ev.get("location") || "",
        eventType: ev.get("eventType") || "classic",
        status: ev.get("status") || "draft",
        moderationStatus: ev.get("moderationStatus") || "approved",
        moderationNotes: ev.get("moderationNotes") || "",
      },
      phases: phases.map((p) => ({
        objectId: p.id,
        title: p.get("title") || `Fase ${p.get("order") || 1}`,
        order: p.get("order") || 1,
        isBlocked: p.get("isBlocked") === true,
      })),
      enigmas: enigmas.map((e) => ({
        objectId: e.id,
        phaseId: e.get("phaseId") || (e.get("phase") ? e.get("phase").id : null),
        order: e.get("order") || 1,
        title: e.get("title") || "",
        instruction: e.get("instruction") || "",
        type: e.get("type") || "text",
        difficulty: e.get("difficulty") || "MÉDIA",
        prize: e.get("prize") || "0",
        hasAr: e.get("hasAr") === true || e.get("hasCompass") === true,
        hasMap: e.get("hasMap") === true,
        hasRadar: e.get("hasRadar") === true,
        compassCoords: e.get("compassCoords") || "",
      })),
    };
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Erro ao inspecionar evento: " + error.message);
  }
});

Parse.Cloud.define("moderateEvent", async (request) => {
  const adminUser = await resolveAdminUser(request);
  if (!adminUser) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a administradores da plataforma.");
  const admin = adminUser instanceof Parse.User ? adminUser : (request.user || adminUser);
  const { eventId, moderationStatus, moderationNotes, newStatus } = request.params;
  if (!eventId || !moderationStatus) throw new Parse.Error(Parse.Error.INVALID_QUERY, "eventId e moderationStatus são obrigatórios.");

  try {
    const Event = Parse.Object.extend("Event");
    const ev = await new Parse.Query(Event).get(eventId, { useMasterKey: true });

    ev.set("moderationStatus", moderationStatus);
    ev.set("moderationNotes", moderationNotes || "");
    ev.set("moderatedAt", new Date());
    if (admin && admin.id) ev.set("moderatedBy", admin.id);

    if (moderationStatus === "rejected" || moderationStatus === "suspended") {
      ev.set("status", "draft");
    } else if (newStatus) {
      ev.set("status", newStatus);
    }

    await ev.save(null, { useMasterKey: true });
    return { success: true, moderationStatus, status: ev.get("status") };
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Erro na moderação do evento: " + error.message);
  }
});

Parse.Cloud.define("listTenants", async (request) => {
  const adminUser = await resolveAdminUser(request);
  if (!adminUser) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a administradores da plataforma.");

  try {
    const userQuery = new Parse.Query(Parse.User);
    userQuery.limit(1000);
    const allUsers = await userQuery.find({ useMasterKey: true });

    const eventQuery = new Parse.Query("Event");
    eventQuery.limit(1000);
    const allEvents = await eventQuery.find({ useMasterKey: true });

    const statsByCreator = {};
    for (const ev of allEvents) {
      const cid = ev.get("creatorId") || ev.get("ownerId");
      if (!cid) continue;
      if (!statsByCreator[cid]) {
        statsByCreator[cid] = { totalEvents: 0, openEvents: 0, totalPlayers: 0 };
      }
      statsByCreator[cid].totalEvents += 1;
      if (ev.get("status") === "open") statsByCreator[cid].openEvents += 1;
      statsByCreator[cid].totalPlayers += ev.get("playerCount") || 0;
    }

    const tenants = allUsers
      .filter((u) => {
        const role = (u.get("role") || "player").toLowerCase();
        return role === "creator" || u.get("isAdmin") === true || role === "admin" || !!statsByCreator[u.id];
      })
      .map((u) => {
        const st = statsByCreator[u.id] || { totalEvents: 0, openEvents: 0, totalPlayers: 0 };
        return {
          objectId: u.id,
          name: u.get("name") || u.get("username") || "Criador",
          email: u.get("email") || "",
          role: u.get("role") || "player",
          isAdmin: u.get("isAdmin") === true,
          tenantId: u.get("tenantId") || u.id,
          tenantName: u.get("tenantName") || u.get("name") || "Organização",
          tenantStatus: u.get("tenantStatus") || "active",
          commissionRate: u.get("commissionRate") ?? 10,
          maxActiveEvents: u.get("maxActiveEvents") ?? 10,
          tenantNotes: u.get("tenantNotes") || "",
          totalEvents: st.totalEvents,
          openEvents: st.openEvents,
          totalPlayers: st.totalPlayers,
          createdAt: u.createdAt ? u.createdAt.toISOString() : null,
        };
      });

    return { success: true, tenants };
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Erro ao listar tenants: " + error.message);
  }
});

Parse.Cloud.define("updateTenantConfig", async (request) => {
  const adminUser = await resolveAdminUser(request);
  if (!adminUser) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a administradores da plataforma.");
  const { userId, email, tenantId, tenantName, tenantStatus, commissionRate, maxActiveEvents, tenantNotes, role, pauseEventsOnSuspend } = request.params;

  try {
    let targetUser;
    if (userId) {
      targetUser = await new Parse.Query(Parse.User).get(userId, { useMasterKey: true });
    } else if (email) {
      const q = new Parse.Query(Parse.User);
      q.equalTo("email", String(email).trim().toLowerCase());
      targetUser = await q.first({ useMasterKey: true });
      if (!targetUser) {
        const q2 = new Parse.Query(Parse.User);
        q2.equalTo("username", String(email).trim());
        targetUser = await q2.first({ useMasterKey: true });
      }
    }

    if (!targetUser) throw new Parse.Error(Parse.Error.OBJECT_NOT_FOUND, "Usuário/Criador não encontrado.");

    if (role) targetUser.set("role", role);
    else if ((targetUser.get("role") || "player") === "player") targetUser.set("role", "creator");

    if (tenantId !== undefined && String(tenantId).trim().length > 0) {
      targetUser.set("tenantId", String(tenantId).trim().toUpperCase());
    } else if (!targetUser.get("tenantId")) {
      targetUser.set("tenantId", `TENANT-${targetUser.id.substring(0, 6).toUpperCase()}`);
    }

    if (tenantName !== undefined) targetUser.set("tenantName", String(tenantName).trim());
    if (tenantStatus !== undefined) targetUser.set("tenantStatus", tenantStatus);
    if (commissionRate !== undefined) targetUser.set("commissionRate", Number(commissionRate));
    if (maxActiveEvents !== undefined) targetUser.set("maxActiveEvents", parseInt(maxActiveEvents, 10) || 10);
    if (tenantNotes !== undefined) targetUser.set("tenantNotes", String(tenantNotes));

    await targetUser.save(null, { useMasterKey: true });

    if (tenantStatus === "suspended" && pauseEventsOnSuspend === true) {
      const evQ1 = new Parse.Query("Event").equalTo("creatorId", targetUser.id);
      const evQ2 = new Parse.Query("Event").equalTo("ownerId", targetUser.id);
      const evs = await Parse.Query.or(evQ1, evQ2).equalTo("status", "open").find({ useMasterKey: true });
      for (const ev of evs) {
        ev.set("status", "draft");
        ev.set("moderationStatus", "suspended");
        ev.set("moderationNotes", "Pausado automaticamente por suspensão do tenant.");
        await ev.save(null, { useMasterKey: true });
      }
    }

    return {
      success: true,
      tenantId: targetUser.get("tenantId"),
      tenantStatus: targetUser.get("tenantStatus") || "active",
    };
  } catch (error) {
    if (error instanceof Parse.Error) throw error;
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Erro ao configurar tenant: " + error.message);
  }
});

// =============================================================================
// STUDIO CREATOR: DUPLICAÇÃO, ANALYTICS & REENVIO PARA MODERAÇÃO
// =============================================================================

Parse.Cloud.define("duplicateEvent", async (request) => {
  const user = request.user;
  if (!isCreatorOrAdmin(user, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a criadores ou administradores.");
  assertCreatorActive(user, request);

  const { eventId, newTitle } = request.params;
  if (!eventId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "eventId é obrigatório.");

  try {
    const Event = Parse.Object.extend("Event");
    const srcEvent = await new Parse.Query(Event).get(eventId, { useMasterKey: true });
    assertTenantOwnership(user, request, srcEvent);

    if (!isAdminUser(user, request)) {
      const maxActive = user.get("maxActiveEvents") ?? 10;
      const countQ = new Parse.Query(Event);
      countQ.equalTo("creatorId", user.id);
      const existingCount = await countQ.count({ useMasterKey: true });
      if (existingCount >= maxActive) {
        throw new Parse.Error(Parse.Error.OPERATION_FORBIDDEN, `Limite de ${maxActive} eventos atingido para este tenant.`);
      }
    }

    const baseTitle = newTitle && String(newTitle).trim().length > 0
      ? String(newTitle).trim()
      : `${srcEvent.get("name") || srcEvent.get("title") || "Evento"} (Cópia)`;

    const newEvent = new Event();
    const copyEventFields = [
      "description", "fullDescription", "location", "prize", "prizePool", "price",
      "icon", "startDate", "eventType", "prizeType", "prizeImageUrl", "difficulty"
    ];
    copyEventFields.forEach((f) => {
      const val = srcEvent.get(f);
      if (val !== undefined) newEvent.set(f, val);
    });
    newEvent.set("name", baseTitle);
    newEvent.set("title", baseTitle);
    newEvent.set("status", "draft");
    newEvent.set("playerCount", 0);
    newEvent.set("moderationStatus", "approved");
    stampTenantFields(newEvent, user);
    await newEvent.save(null, { useMasterKey: true });

    // Clonar fases
    const Phase = Parse.Object.extend("Phase");
    const pQ1 = new Parse.Query(Phase).equalTo("event", srcEvent);
    const pQ2 = new Parse.Query(Phase).equalTo("eventId", eventId);
    const srcPhases = await Parse.Query.or(pQ1, pQ2).ascending("order").find({ useMasterKey: true });

    const phaseMap = {};
    for (const p of srcPhases) {
      const np = new Phase();
      np.set("title", p.get("title") || "Fase");
      np.set("order", p.get("order") || 1);
      np.set("event", newEvent);
      np.set("eventId", newEvent.id);
      stampTenantFields(np, user);
      await np.save(null, { useMasterKey: true });
      phaseMap[p.id] = np;
    }

    // Clonar enigmas e dicas vinculadas
    const Enigma = Parse.Object.extend("Enigma");
    const eQ1 = new Parse.Query(Enigma).equalTo("event", srcEvent);
    const eQ2 = new Parse.Query(Enigma).equalTo("eventId", eventId);
    const srcEnigmas = await Parse.Query.or(eQ1, eQ2).ascending("order").find({ useMasterKey: true });

    const Hint = Parse.Object.extend("Hint");
    const copyEnigmaFields = [
      "title", "instruction", "type", "code", "acceptedAnswers", "imageUrl", "audioUrl",
      "location", "prize", "order", "difficulty", "icon", "characteristics",
      "hasAr", "arPrice", "arCoords", "hasCompass", "hasMap", "hasRadar", "compassPrice", "mapPrice", "radarPrice",
      "compassDuration", "compassCoords", "mapCoords", "radarCoords",
      "enableToolTimer", "enableFakeTargets"
    ];

    for (const e of srcEnigmas) {
      const ne = new Enigma();
      copyEnigmaFields.forEach((f) => {
        const val = e.get(f);
        if (val !== undefined) ne.set(f, val);
      });
      ne.set("event", newEvent);
      ne.set("eventId", newEvent.id);
      const oldPhaseId = e.get("phaseId") || (e.get("phase") ? e.get("phase").id : null);
      if (oldPhaseId && phaseMap[oldPhaseId]) {
        ne.set("phase", phaseMap[oldPhaseId]);
        ne.set("phaseId", phaseMap[oldPhaseId].id);
      }
      ne.set("status", "open");
      ne.set("solveCount", 0);
      ne.set("wrongAttemptsTotal", 0);
      ne.set("linkedHints", []);
      stampTenantFields(ne, user);
      await ne.save(null, { useMasterKey: true });

      const oldLinkedHints = e.get("linkedHints") || [];
      const hQ1 = new Parse.Query(Hint).equalTo("linkedEnigmaId", e.id);
      let srcHints = [];
      if (Array.isArray(oldLinkedHints) && oldLinkedHints.length > 0) {
        const hQ2 = new Parse.Query(Hint).containedIn("objectId", oldLinkedHints);
        srcHints = await Parse.Query.or(hQ1, hQ2).find({ useMasterKey: true });
      } else {
        srcHints = await hQ1.find({ useMasterKey: true });
      }

      const newHintIds = [];
      for (const h of srcHints) {
        const nh = new Hint();
        ["title", "type", "data", "price", "order", "description"].forEach((f) => {
          const val = h.get(f);
          if (val !== undefined) nh.set(f, val);
        });
        nh.set("linkedEnigmaId", ne.id);
        nh.set("linkedEventId", newEvent.id);
        nh.set("linkedEventName", baseTitle);
        stampTenantFields(nh, user);
        await nh.save(null, { useMasterKey: true });
        newHintIds.push(nh.id);
      }

      if (newHintIds.length > 0) {
        ne.set("linkedHints", newHintIds);
        await ne.save(null, { useMasterKey: true });
      }
    }

    return {
      success: true,
      eventId: newEvent.id,
      title: baseTitle,
      phasesCloned: srcPhases.length,
      enigmasCloned: srcEnigmas.length,
    };
  } catch (error) {
    if (error instanceof Parse.Error) throw error;
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Erro ao duplicar evento: " + error.message);
  }
});

Parse.Cloud.define("getCreatorEventAnalytics", async (request) => {
  const user = request.user;
  if (!isCreatorOrAdmin(user, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a criadores ou administradores.");
  assertCreatorActive(user, request);

  const { eventId } = request.params;
  if (!eventId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "eventId é obrigatório.");

  try {
    const Event = Parse.Object.extend("Event");
    const event = await new Parse.Query(Event).get(eventId, { useMasterKey: true });
    assertTenantOwnership(user, request, event);

    let commissionRate = user.get("commissionRate") ?? 10;
    const creatorId = event.get("creatorId") || event.get("ownerId");
    if (creatorId) {
      try {
        const creatorObj = await new Parse.Query(Parse.User).get(creatorId, { useMasterKey: true });
        if (creatorObj && creatorObj.get("commissionRate") !== undefined) {
          commissionRate = Number(creatorObj.get("commissionRate"));
        }
      } catch (_) {}
    }

    const Enigma = Parse.Object.extend("Enigma");
    const eQ1 = new Parse.Query(Enigma).equalTo("event", event);
    const eQ2 = new Parse.Query(Enigma).equalTo("eventId", eventId);
    const enigmas = await Parse.Query.or(eQ1, eQ2).ascending("order").find({ useMasterKey: true });

    const completions = await new Parse.Query(Parse.User)
      .equalTo(`events.${eventId}.isCompleted`, true)
      .count({ useMasterKey: true })
      .catch(() => 0);

    const playerCount = event.get("playerCount") || 0;
    const ticketPrice = parseMoney(event.get("price"));
    const grossRevenue = Number((playerCount * ticketPrice).toFixed(2));
    const platformFee = Number((grossRevenue * (commissionRate / 100)).toFixed(2));
    const netRevenue = Number((grossRevenue - platformFee).toFixed(2));

    let totalSolves = 0;
    let totalWrongAttempts = 0;
    const perEnigma = enigmas.map((e, idx) => {
      const solveCount = e.get("solveCount") || 0;
      const wrongAttemptsTotal = e.get("wrongAttemptsTotal") || 0;
      totalSolves += solveCount;
      totalWrongAttempts += wrongAttemptsTotal;
      return {
        id: e.id,
        order: e.get("order") ?? (idx + 1),
        title: e.get("title") || `Enigma #${idx + 1}`,
        type: e.get("type") || "text",
        difficulty: e.get("difficulty") || "Média",
        solveCount,
        wrongAttemptsTotal,
        linkedHintsCount: (e.get("linkedHints") || []).length,
      };
    });

    return {
      success: true,
      eventId: event.id,
      moderationStatus: event.get("moderationStatus") || "approved",
      moderationNotes: event.get("moderationNotes") || "",
      playerCount,
      completions: completions > 0 ? completions : (event.get("winnerId") ? 1 : 0),
      ticketPrice,
      commissionRate,
      grossRevenue,
      platformFee,
      netRevenue,
      totalSolves,
      totalWrongAttempts,
      perEnigma,
    };
  } catch (error) {
    if (error instanceof Parse.Error) throw error;
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Erro ao calcular métricas do evento: " + error.message);
  }
});

Parse.Cloud.define("getCreatorProfileSummary", async (request) => {
  const user = request.user;
  if (!isCreatorOrAdmin(user, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a criadores ou administradores.");

  try {
    await user.fetch({ useMasterKey: true });
    const tenantId = getEffectiveTenantId(user);
    const commissionRate = Number(user.get("commissionRate") ?? 10);
    const maxActiveEvents = user.get("maxActiveEvents") ?? 10;

    const Event = Parse.Object.extend("Event");
    let query = new Parse.Query(Event);
    if (!isAdminUser(user, request)) {
      const q1 = new Parse.Query(Event).equalTo("creatorId", user.id);
      const q2 = new Parse.Query(Event).equalTo("ownerId", user.id);
      const q3 = new Parse.Query(Event).equalTo("tenantId", tenantId);
      query = Parse.Query.or(q1, q2, q3);
    }
    query.limit(200);
    const events = await query.find({ useMasterKey: true });

    let activeEvents = 0;
    let totalPlayers = 0;
    let grossRevenue = 0;

    for (const ev of events) {
      if (ev.get("status") === "open") activeEvents += 1;
      const players = ev.get("playerCount") || 0;
      const price = parseMoney(ev.get("price"));
      totalPlayers += players;
      grossRevenue += players * price;
    }

    grossRevenue = Number(grossRevenue.toFixed(2));
    const platformFee = Number((grossRevenue * (commissionRate / 100)).toFixed(2));
    const netRevenue = Number((grossRevenue - platformFee).toFixed(2));

    return {
      success: true,
      tenantId,
      tenantName: user.get("tenantName") || user.get("name") || "Estúdio Independente",
      tenantStatus: user.get("tenantStatus") || "active",
      commissionRate,
      maxActiveEvents,
      totalEvents: events.length,
      activeEvents,
      totalPlayers,
      grossRevenue,
      platformFee,
      netRevenue,
    };
  } catch (error) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Erro ao carregar resumo do criador: " + error.message);
  }
});

Parse.Cloud.define("resubmitEventForReview", async (request) => {
  const user = request.user;
  if (!isCreatorOrAdmin(user, request)) throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a criadores ou administradores.");
  assertCreatorActive(user, request);

  const { eventId, notes } = request.params;
  if (!eventId) throw new Parse.Error(Parse.Error.INVALID_QUERY, "eventId é obrigatório.");

  try {
    const Event = Parse.Object.extend("Event");
    const event = await new Parse.Query(Event).get(eventId, { useMasterKey: true });
    assertTenantOwnership(user, request, event);

    event.set("moderationStatus", "pending_review");
    if (notes && String(notes).trim().length > 0) {
      event.set("moderationNotes", `Reenviado pelo criador: ${String(notes).trim()}`);
    } else {
      event.set("moderationNotes", "Evento ajustado e reenviado para revisão.");
    }
    await event.save(null, { useMasterKey: true });
    return { success: true, moderationStatus: "pending_review" };
  } catch (error) {
    if (error instanceof Parse.Error) throw error;
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "Erro ao reenviar evento: " + error.message);
  }
});

// =============================================================================
// STUDIO CREATOR: GERAÇÃO ASSISTIDA POR IA (GEMINI SERVER-SIDE)
// =============================================================================

function sanitizeAiCharacteristics(list) {
  const allowed = new Set(['exploracao', 'corrida', 'camera', 'noite', 'dia', 'nado', 'escalada']);
  if (!Array.isArray(list)) return [];
  return Array.from(
    new Set(
      list
        .map(x => String(x || '').toLowerCase().trim())
        .filter(x => allowed.has(x))
    )
  );
}

function sanitizeAiEnigmaItem(raw, idx, eventType, enableTools) {
  const allowedTypes = new Set(['text', 'qrcode', 'gps']);
  let type = String(raw && raw.type ? raw.type : 'text').toLowerCase().trim();
  if (!allowedTypes.has(type)) type = 'text';

  let difficulty = String(raw && raw.difficulty ? raw.difficulty : 'MÉDIA').toUpperCase().trim();
  if (difficulty === 'FACIL') difficulty = 'FÁCIL';
  if (difficulty === 'MEDIA') difficulty = 'MÉDIA';
  if (difficulty === 'DIFICIL') difficulty = 'DIFÍCIL';
  if (!['FÁCIL', 'MÉDIA', 'DIFÍCIL'].includes(difficulty)) difficulty = 'MÉDIA';

  const order = parseInt(raw && raw.order, 10) || (idx + 1);
  const title = String(raw && raw.title ? raw.title : `Enigma ${order}`).trim().slice(0, 90);
  const instruction = String(raw && raw.instruction ? raw.instruction : 'Siga as pistas e desvende este desafio.').trim();

  let code = String(raw && raw.code ? raw.code : '').trim();
  if (type === 'qrcode' && !code) {
    const suffix = Math.random().toString(36).substring(2, 8).toUpperCase();
    code = `ENIGMA-${suffix}`;
  } else if (!code) {
    code = `CHAVE-${order}`;
  }

  let acceptedAnswers = Array.isArray(raw && raw.acceptedAnswers)
    ? raw.acceptedAnswers.map(a => String(a || '').trim()).filter(Boolean).slice(0, 6)
    : [];
  if (acceptedAnswers.length === 0 && type === 'text') {
    acceptedAnswers = [code];
  }

  const hints = Array.isArray(raw && raw.hints)
    ? raw.hints
        .filter(h => h && String(h.description || '').trim().length > 0)
        .slice(0, 3)
        .map((h, hIdx) => ({
          description: String(h.description).trim(),
          price: Math.max(0, Number(parseMoney(h.price).toFixed(2))) || (hIdx === 0 ? 0 : hIdx * 2),
        }))
    : [];

  const canUseTools = Boolean(enableTools) || type === 'gps';
  return {
    order,
    title,
    type,
    difficulty,
    instruction,
    code,
    acceptedAnswers,
    prize: eventType === 'classic' ? '0' : String(Math.max(0, parseMoney(raw && raw.prize)).toFixed(2)),
    hasAr: canUseTools && Boolean(raw && raw.hasAr),
    hasMap: canUseTools && Boolean(raw && raw.hasMap),
    hasRadar: canUseTools && Boolean(raw && raw.hasRadar),
    characteristics: sanitizeAiCharacteristics(raw && raw.characteristics),
    hints,
  };
}

Parse.Cloud.define("getAiConfigStatus", async (request) => {
  const user = request.user;
  if (!isAdminUser(user, request)) {
    throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito ao administrador.");
  }
  const cfg = await aiService.resolveGeminiConfig();
  return {
    success: true,
    hasKey: Boolean(cfg.apiKey),
    source: cfg.source,
    maskedKey: aiService.maskSecretKey(cfg.apiKey),
    model: cfg.model,
  };
});

Parse.Cloud.define("saveAiConfig", async (request) => {
  const user = request.user;
  if (!isAdminUser(user, request)) {
    throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito ao administrador.");
  }

  const { apiKey, model, clearKey } = request.params || {};
  const q = new Parse.Query("AiConfig");
  q.equalTo("provider", "gemini");
  let cfg = await q.first({ useMasterKey: true });
  if (!cfg) {
    const AiConfig = Parse.Object.extend("AiConfig");
    cfg = new AiConfig();
    cfg.set("provider", "gemini");
  }

  if (clearKey === true) {
    cfg.unset("apiKey");
  } else if (typeof apiKey === "string" && apiKey.trim().length > 0) {
    cfg.set("apiKey", apiKey.trim());
  }

  if (typeof model === "string" && model.trim().length > 0) {
    cfg.set("model", aiService.normalizeModelName(model));
  } else if (!cfg.get("model")) {
    cfg.set("model", aiService.DEFAULT_GEMINI_MODEL);
  }

  const acl = new Parse.ACL();
  acl.setPublicReadAccess(false);
  acl.setPublicWriteAccess(false);
  cfg.setACL(acl);

  await cfg.save(null, { useMasterKey: true });
  const resolved = await aiService.resolveGeminiConfig();

  return {
    success: true,
    hasKey: Boolean(resolved.apiKey),
    source: resolved.source,
    maskedKey: aiService.maskSecretKey(resolved.apiKey),
    model: resolved.model,
  };
});

Parse.Cloud.define("generateEventBlueprint", async (request) => {
  const user = request.user;
  if (!isCreatorOrAdmin(user, request)) {
    throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a criadores ou administradores.");
  }
  assertCreatorActive(user, request);

  const params = request.params || {};
  const theme = String(params.theme || "").trim();
  const location = String(params.location || "Brasil").trim();
  const eventType = params.eventType === "find_and_win" ? "find_and_win" : "classic";
  const phasesCount = eventType === "classic"
    ? Math.min(5, Math.max(1, parseInt(params.phasesCount, 10) || 2))
    : 1;
  const enigmasPerPhase = Math.min(5, Math.max(1, parseInt(params.enigmasCount, 10) || 3));
  const difficulty = String(params.difficulty || "Média").trim();
  const prize = String(params.prize || "250.00").trim();
  const ticketPrice = Math.max(0, parseMoney(params.ticketPrice));
  const tone = String(params.narrativeTone || "Aventura Épica Vale").trim();
  const enableTools = Boolean(params.enableTools);
  const styles = Array.isArray(params.enigmaStyles) && params.enigmaStyles.length > 0
    ? params.enigmaStyles.join(", ")
    : "text, qrcode, gps";

  if (theme.length < 3) {
    throw new Parse.Error(Parse.Error.INVALID_QUERY, "Descreva o tema ou ideia da expedição (mínimo 3 caracteres).");
  }

  const systemInstruction =
    "Você é o Arquiteto Mestre de Expedições do aplicativo 'O Enigma', um jogo imersivo de caça ao tesouro real e digital no Brasil. " +
    "Responda EXCLUSIVAMENTE em português do Brasil seguindo exatamente o schema JSON solicitado. " +
    "Crie narrativas envolventes, charadas inteligentes e solucionáveis, respostas curtas e claras em 'acceptedAnswers' e dicas realmente progressivas (dica 1 sutil gratuita, dica 2 mais clara paga, dica 3 quase direta). " +
    "Nunca invente coordenadas numéricas falsas dentro do texto da charada.";

  const modePrompt = eventType === "classic"
    ? `Modalidade CLÁSSICO: gere exatamente ${phasesCount} fases sequenciais, com ${enigmasPerPhase} enigmas por fase.`
    : `Modalidade ACHE & GANHE: gere exatamente 1 fase única contendo ${enigmasPerPhase} baús/enigmas livres simultâneos (e sugira uma divisão justa do prêmio total '${prize}' entre os baús no campo 'prize').`;

  const userPrompt =
    `Crie um rascunho completo de expedição:\n` +
    `- Tema / Ideia: ${theme}\n` +
    `- Cidade / Local: ${location}\n` +
    `- ${modePrompt}\n` +
    `- Dificuldade geral: ${difficulty}\n` +
    `- Tom narrativo: ${tone}\n` +
    `- Prêmio total: ${prize}\n` +
    `- Ingresso sugerido: R$ ${ticketPrice.toFixed(2)}\n` +
    `- Tipos preferidos de enigma: ${styles}\n` +
    `- Habilitar ferramentas táticas (hasAr / hasMap / hasRadar) quando fizer sentido para GPS/exploração: ${enableTools ? "SIM" : "NÃO"}\n` +
    `Valores permitidos: suggestedDifficulty ("Fácil" | "Média" | "Difícil"); type ("text" | "qrcode" | "gps"); difficulty ("FÁCIL" | "MÉDIA" | "DIFÍCIL"); characteristics dentre ["exploracao","corrida","camera","noite","dia","nado","escalada"].\n` +
    `Para cada enigma gere 2 ou 3 dicas progressivas (preço 0 na primeira dica e valores acessíveis como 2 ou 4 reais nas seguintes).`;

  const blueprintSchema = {
    type: "object",
    properties: {
      title: { type: "string" },
      description: { type: "string" },
      suggestedDifficulty: { type: "string" },
      phases: {
        type: "array",
        items: {
          type: "object",
          properties: {
            order: { type: "integer" },
            title: { type: "string" },
            enigmas: {
              type: "array",
              items: {
                type: "object",
                properties: {
                  order: { type: "integer" },
                  title: { type: "string" },
                  type: { type: "string" },
                  difficulty: { type: "string" },
                  instruction: { type: "string" },
                  code: { type: "string" },
                  acceptedAnswers: { type: "array", items: { type: "string" } },
                  prize: { type: "string" },
                  hasAr: { type: "boolean" },
                  hasMap: { type: "boolean" },
                  hasRadar: { type: "boolean" },
                  characteristics: { type: "array", items: { type: "string" } },
                  hints: {
                    type: "array",
                    items: {
                      type: "object",
                      properties: {
                        description: { type: "string" },
                        price: { type: "number" },
                      },
                      required: ["description", "price"],
                    },
                  },
                },
                required: ["order", "title", "type", "difficulty", "instruction", "code", "acceptedAnswers", "hints"],
              },
            },
          },
          required: ["order", "title", "enigmas"],
        },
      },
    },
    required: ["title", "description", "suggestedDifficulty", "phases"],
  };

  const generated = await aiService.callGeminiStructured({
    systemInstruction,
    userPrompt,
    schema: blueprintSchema,
    maxOutputTokens: 6144,
  });

  const rawPhases = Array.isArray(generated.phases) ? generated.phases : [];
  const normalizedPhases = rawPhases.slice(0, 5).map((ph, pIdx) => {
    const rawEnigmas = Array.isArray(ph && ph.enigmas) ? ph.enigmas : [];
    return {
      order: parseInt(ph && ph.order, 10) || (pIdx + 1),
      title: String(ph && ph.title ? ph.title : `Fase ${pIdx + 1}`).trim().slice(0, 70),
      enigmas: rawEnigmas.slice(0, 6).map((en, eIdx) =>
        sanitizeAiEnigmaItem(en, eIdx, eventType, enableTools)
      ),
    };
  });

  if (normalizedPhases.length === 0) {
    throw new Parse.Error(Parse.Error.INTERNAL_SERVER_ERROR, "A IA não retornou fases ou enigmas válidos.");
  }

  let normalizedEventDiff = String(generated.suggestedDifficulty || difficulty).trim();
  if (/f[aá]cil/i.test(normalizedEventDiff)) normalizedEventDiff = "Fácil";
  else if (/dif[ií]cil/i.test(normalizedEventDiff)) normalizedEventDiff = "Difícil";
  else normalizedEventDiff = "Média";

  return {
    success: true,
    blueprint: {
      title: String(generated.title || theme).trim().slice(0, 90),
      description: String(generated.description || "").trim(),
      location,
      eventType,
      difficulty: normalizedEventDiff,
      prize,
      price: ticketPrice,
      phases: normalizedPhases,
    },
  };
});

Parse.Cloud.define("generateEnigmaCopilot", async (request) => {
  const user = request.user;
  if (!isCreatorOrAdmin(user, request)) {
    throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a criadores ou administradores.");
  }
  assertCreatorActive(user, request);

  const params = request.params || {};
  const mode = String(params.mode || "new_enigma"); // new_enigma | improve_enigma | hints_only
  const eventName = String(params.eventName || "Expedição O Enigma").trim();
  const eventLocation = String(params.eventLocation || "Brasil").trim();
  const eventType = params.eventType === "find_and_win" ? "find_and_win" : "classic";
  const phaseTitle = String(params.phaseTitle || "").trim();
  const prompt = String(params.prompt || "").trim();
  const existingTitle = String(params.existingTitle || "").trim();
  const existingInstruction = String(params.existingInstruction || "").trim();
  const existingCode = String(params.existingCode || "").trim();
  const difficulty = String(params.difficulty || "MÉDIA").trim();
  const preferredType = String(params.preferredType || "text").toLowerCase().trim();

  if (mode === "new_enigma" && prompt.length < 3) {
    throw new Parse.Error(Parse.Error.INVALID_QUERY, "Descreva brevemente o enigma desejado para a IA gerar.");
  }

  const systemInstruction =
    "Você é o Copiloto Criativo do Studio Creator de 'O Enigma' (caça ao tesouro). " +
    "Responda em português do Brasil seguindo exatamente o schema JSON. " +
    "Gere textos curtos, imersivos e claros, respostas aceitas plausíveis (sem acentuação ambígua como sinônimos opcionais) e 3 dicas realmente escalonadas.";

  let taskLine = "";
  if (mode === "hints_only") {
    taskLine =
      `Gere 3 dicas progressivas (preço 0, 2.00 e 4.00) para este enigma existente sem alterar sua resposta correta:\n` +
      `Título: ${existingTitle}\nEnunciado: ${existingInstruction}\nResposta/Código: ${existingCode}`;
  } else if (mode === "improve_enigma") {
    taskLine =
      `Aprimore e deixe mais envolvente e claro este enigma existente:\n` +
      `Título atual: ${existingTitle}\nEnunciado atual: ${existingInstruction}\nCódigo atual: ${existingCode}\n` +
      `Pedido adicional do criador: ${prompt || "Deixar a charada mais atmosférica e sugerir respostas alternativas e dicas melhores."}`;
  } else {
    taskLine =
      `Crie um novo enigma completo a partir da instrução do criador: "${prompt}"\n` +
      `Tipo preferido: ${preferredType}\nDificuldade: ${difficulty}`;
  }

  const userPrompt =
    `Contexto da expedição:\n` +
    `- Evento: ${eventName} (${eventType})\n` +
    `- Local: ${eventLocation}\n` +
    (phaseTitle ? `- Fase: ${phaseTitle}\n` : "") +
    `Valores permitidos: type ("text" | "qrcode" | "gps"); difficulty ("FÁCIL" | "MÉDIA" | "DIFÍCIL"); characteristics dentre ["exploracao","corrida","camera","noite","dia","nado","escalada"].\n` +
    `\n${taskLine}`;

  const schema = {
    type: "object",
    properties: {
      title: { type: "string" },
      type: { type: "string" },
      difficulty: { type: "string" },
      instruction: { type: "string" },
      code: { type: "string" },
      acceptedAnswers: { type: "array", items: { type: "string" } },
      hasAr: { type: "boolean" },
      hasMap: { type: "boolean" },
      hasRadar: { type: "boolean" },
      characteristics: { type: "array", items: { type: "string" } },
      hints: {
        type: "array",
        items: {
          type: "object",
          properties: {
            description: { type: "string" },
            price: { type: "number" },
          },
          required: ["description", "price"],
        },
      },
    },
    required: ["title", "type", "difficulty", "instruction", "code", "acceptedAnswers", "hints"],
  };

  const generated = await aiService.callGeminiStructured({
    systemInstruction,
    userPrompt,
    schema,
    maxOutputTokens: 2500,
  });

  const clean = sanitizeAiEnigmaItem(generated, 1, eventType, true);
  return {
    success: true,
    suggestion: clean,
  };
});

Parse.Cloud.define("commitAiEventBlueprint", async (request) => {
  const user = request.user;
  if (!isCreatorOrAdmin(user, request)) {
    throw new Parse.Error(Parse.Error.INVALID_SESSION_TOKEN, "Acesso restrito a criadores ou administradores.");
  }
  assertCreatorActive(user, request);

  const { blueprint } = request.params || {};
  if (!blueprint || typeof blueprint !== "object") {
    throw new Parse.Error(Parse.Error.INVALID_QUERY, "Blueprint inválido.");
  }

  if (!isAdminUser(user, request)) {
    const maxActive = user.get("maxActiveEvents") ?? 10;
    const countQ = new Parse.Query("Event");
    countQ.equalTo("creatorId", user.id);
    const existingCount = await countQ.count({ useMasterKey: true });
    if (existingCount >= maxActive) {
      throw new Parse.Error(Parse.Error.OPERATION_FORBIDDEN, `Limite de ${maxActive} eventos atingido para este tenant.`);
    }
  }

  const eventType = blueprint.eventType === "find_and_win" ? "find_and_win" : "classic";
  const title = String(blueprint.title || "Expedição O Enigma").trim();
  const description = String(blueprint.description || "").trim();
  const location = String(blueprint.location || "Brasil").trim();
  const prizeInput = String(blueprint.prize || "0").trim();
  const prizeNumeric = parseMoney(prizeInput);
  const prizeFormatted = prizeInput.startsWith("R$")
    ? prizeInput
    : (prizeNumeric > 0 ? `R$ ${prizeNumeric.toFixed(2)}` : (prizeInput || "R$ 0,00"));

  const Event = Parse.Object.extend("Event");
  const event = new Event();
  stampTenantFields(event, user);
  event.set("title", title);
  event.set("name", title);
  event.set("description", description);
  event.set("location", location);
  event.set("eventType", eventType);
  event.set("prizeType", "dinheiro");
  event.set("prize", prizeFormatted);
  event.set("prizePool", prizeNumeric.toFixed(2));
  event.set("price", Math.max(0, parseMoney(blueprint.price)));
  event.set("difficulty", String(blueprint.difficulty || "Média").trim());
  event.set("status", "draft");
  event.set("moderationStatus", "approved");
  await event.save(null, { useMasterKey: true });

  const Phase = Parse.Object.extend("Phase");
  const Enigma = Parse.Object.extend("Enigma");
  const Hint = Parse.Object.extend("Hint");

  const rawPhases = Array.isArray(blueprint.phases) ? blueprint.phases : [];
  let createdPhases = 0;
  let createdEnigmas = 0;
  let createdHints = 0;
  let flatOrderCounter = 1;

  for (let pIdx = 0; pIdx < rawPhases.length; pIdx++) {
    const ph = rawPhases[pIdx] || {};
    let savedPhase = null;

    if (eventType === "classic") {
      savedPhase = new Phase();
      stampTenantFields(savedPhase, user);
      savedPhase.set("event", event);
      savedPhase.set("eventId", event.id);
      savedPhase.set("title", String(ph.title || `Fase ${pIdx + 1}`).trim());
      savedPhase.set("order", parseInt(ph.order, 10) || (pIdx + 1));
      savedPhase.set("isBlocked", false);
      savedPhase.set("status", "open");
      await savedPhase.save(null, { useMasterKey: true });
      createdPhases += 1;
    }

    const rawEnigmas = Array.isArray(ph.enigmas) ? ph.enigmas : [];
    for (let eIdx = 0; eIdx < rawEnigmas.length; eIdx++) {
      const cleanEn = sanitizeAiEnigmaItem(rawEnigmas[eIdx], eIdx, eventType, true);
      const enigma = new Enigma();
      stampTenantFields(enigma, user);
      enigma.set("event", event);
      enigma.set("eventId", event.id);
      if (savedPhase) {
        enigma.set("phase", savedPhase);
        enigma.set("phaseId", savedPhase.id);
      }

      enigma.set("order", eventType === "classic" ? (parseInt(cleanEn.order, 10) || (eIdx + 1)) : flatOrderCounter++);
      enigma.set("title", cleanEn.title);
      enigma.set("instruction", cleanEn.instruction);
      enigma.set("type", cleanEn.type);
      enigma.set("difficulty", cleanEn.difficulty);
      enigma.set("code", cleanEn.code);
      enigma.set("acceptedAnswers", cleanEn.acceptedAnswers);
      enigma.set("prize", cleanEn.prize);
      enigma.set("hasAr", Boolean(rawEnigmas[eIdx] && rawEnigmas[eIdx].hasAr));
      enigma.set("hasCompass", false);
      enigma.set("hasMap", Boolean(rawEnigmas[eIdx] && rawEnigmas[eIdx].hasMap));
      enigma.set("hasRadar", Boolean(rawEnigmas[eIdx] && rawEnigmas[eIdx].hasRadar));
      enigma.set("arPrice", 15.0);
      enigma.set("compassPrice", 15.0);
      enigma.set("mapPrice", 4.99);
      enigma.set("radarPrice", 2.99);
      enigma.set("enableToolTimer", true);
      enigma.set("enableFakeTargets", true);
      enigma.set("characteristics", cleanEn.characteristics);
      enigma.set("status", "open");
      enigma.set("linkedHints", []);
      await enigma.save(null, { useMasterKey: true });
      createdEnigmas += 1;

      const linkedHintIds = [];
      const rawHints = Array.isArray(rawEnigmas[eIdx] && rawEnigmas[eIdx].hints)
        ? rawEnigmas[eIdx].hints
        : cleanEn.hints;
      for (let hIdx = 0; hIdx < rawHints.length; hIdx++) {
        const h = rawHints[hIdx];
        const desc = String((h && h.description) || "").trim();
        if (!desc) continue;

        const hint = new Hint();
        stampTenantFields(hint, user);
        hint.set("description", desc);
        hint.set("title", desc.split("\n")[0].slice(0, 60));
        hint.set("price", Math.max(0, parseMoney(h.price)));
        hint.set("order", hIdx + 1);
        hint.set("type", "text");
        hint.set("linkedEnigmaId", enigma.id);
        hint.set("linkedEventId", event.id);
        hint.set("linkedEventName", title);
        await hint.save(null, { useMasterKey: true });
        linkedHintIds.push(hint.id);
        createdHints += 1;
      }

      if (linkedHintIds.length > 0) {
        enigma.set("linkedHints", linkedHintIds);
        await enigma.save(null, { useMasterKey: true });
      }
    }
  }

  return {
    success: true,
    eventId: event.id,
    createdPhases,
    createdEnigmas,
    createdHints,
  };
});
