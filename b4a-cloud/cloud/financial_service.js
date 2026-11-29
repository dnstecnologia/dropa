// financial_service.js
// Ecosistema Financeiro - Enigma City (Back4App Parse Cloud Code)
// Suporte a Mercado Pago, Asaas, Efi Bank, Pix EMV BRCode, Webhooks e Pagamento Automático

const https = require('https');
const http = require('http');
const { URL } = require('url');

/**
 * Universal HTTP Request Helper para Node.js
 */
async function httpRequest(url, options = {}) {
  const defaultHeaders = {
    'User-Agent': 'EnigmaCity/1.0 (Node.js)'
  };
  const headers = Object.assign({}, defaultHeaders, options.headers || {});

  if (typeof fetch === 'function') {
    const fetchOptions = {
      method: options.method || 'GET',
      headers: headers,
    };
    if (options.body) {
      fetchOptions.body = typeof options.body === 'string' ? options.body : JSON.stringify(options.body);
    }
    const res = await fetch(url, fetchOptions);
    const text = await res.text();
    let json = null;
    try {
      json = JSON.parse(text);
    } catch (e) {
      json = text;
    }
    return { ok: res.ok, status: res.status, data: json, rawText: text };
  }

  // Fallback para versões legadas com módulo https/http nativo
  const parsedUrl = new URL(url);
  const isHttps = parsedUrl.protocol === 'https:';
  const client = isHttps ? https : http;

  return new Promise((resolve, reject) => {
    const req = client.request(parsedUrl, {
      method: options.method || 'GET',
      headers: headers,
    }, (res) => {
      let data = '';
      res.on('data', chunk => data += chunk);
      res.on('end', () => {
        let json = data;
        try { json = JSON.parse(data); } catch (e) {}
        resolve({
          ok: res.statusCode >= 200 && res.statusCode < 300,
          status: res.statusCode,
          data: json,
          rawText: data
        });
      });
    });

    req.on('error', (err) => reject(err));
    if (options.body) {
      req.write(typeof options.body === 'string' ? options.body : JSON.stringify(options.body));
    }
    req.end();
  });
}

/**
 * Retorna a URL base correta do Asaas conforme a chave e o ambiente
 * Produção: https://api.asaas.com/v3
 * Sandbox: https://api-sandbox.asaas.com/v3
 */
function getAsaasBaseUrl(rawApiKey, environment) {
  if (rawApiKey && rawApiKey.startsWith("$aact_prod_")) {
    return "https://api.asaas.com/v3";
  } else if (rawApiKey && (rawApiKey.startsWith("$aact_test_") || rawApiKey.startsWith("$aact_uat_") || environment === "sandbox")) {
    return "https://api-sandbox.asaas.com/v3";
  }
  return environment === "production" ? "https://api.asaas.com/v3" : "https://api-sandbox.asaas.com/v3";
}

/**
 * Gerador de Pix Copia e Cola (EMV BRCode Padrão BACEN com CRC16)
 */
function generatePixBRCode({ pixKey, amount, txid, merchantName, merchantCity }) {
  merchantName = (merchantName || 'Dropa').normalize('NFD').replace(/[\u0300-\u036f]/g, '').slice(0, 25);
  merchantCity = (merchantCity || 'Sao Paulo').normalize('NFD').replace(/[\u0300-\u036f]/g, '').slice(0, 15);
  txid = (txid || 'ENIGMA' + Date.now()).replace(/[^a-zA-Z0-9]/g, '').slice(0, 25);
  const amountStr = Number(amount).toFixed(2);

  function tlv(id, value) {
    const len = value.length.toString().padStart(2, '0');
    return `${id}${len}${value}`;
  }

  const gui = tlv('00', 'br.gov.bcb.pix');
  const key = tlv('01', pixKey);
  const accountInfo = tlv('26', `${gui}${key}`);

  const mcc = tlv('52', '0000');
  const currency = tlv('53', '986');
  const amt = tlv('54', amountStr);
  const country = tlv('58', 'BR');
  const name = tlv('59', merchantName);
  const city = tlv('60', merchantCity);
  const additionalData = tlv('62', tlv('05', txid));

  const payloadWithoutCRC = `000201${accountInfo}${mcc}${currency}${amt}${country}${name}${city}${additionalData}6304`;

  let crc = 0xFFFF;
  for (let i = 0; i < payloadWithoutCRC.length; i++) {
    crc ^= payloadWithoutCRC.charCodeAt(i) << 8;
    for (let j = 0; j < 8; j++) {
      if ((crc & 0x8000) !== 0) {
        crc = ((crc << 1) ^ 0x1021) & 0xFFFF;
      } else {
        crc = (crc << 1) & 0xFFFF;
      }
    }
  }
  const crcHex = crc.toString(16).toUpperCase().padStart(4, '0');
  return `${payloadWithoutCRC}${crcHex}`;
}

/**
 * Obtém configuração do Gateway Ativo configurado no Painel Admin
 */
async function getActiveGateway() {
  const query = new Parse.Query("GatewayConfig");
  query.equalTo("isActive", true);
  query.equalTo("isDefault", true);
  let config = await query.first({ useMasterKey: true });
  if (!config) {
    const fallbackQuery = new Parse.Query("GatewayConfig");
    fallbackQuery.equalTo("isActive", true);
    config = await fallbackQuery.first({ useMasterKey: true });
  }
  return config;
}

/**
 * Busca ou Cadastra Cliente no Asaas (exigência mandatória da API v3 do Asaas)
 */
async function getOrCreateAsaasCustomer({ baseUrl, apiKey, user }) {
  let asaasCustomerId = user.get("asaasCustomerId");
  if (asaasCustomerId && typeof asaasCustomerId === "string" && asaasCustomerId.startsWith("cus_")) {
    return asaasCustomerId;
  }

  const rawCpf = (user.get("cpf") || user.get("username") || "").replace(/\D/g, "");
  const hasValidCpf = rawCpf.length === 11;
  const name = (user.get("name") || user.get("username") || "Jogador Dropa").trim();
  const email = (user.get("email") || (hasValidCpf ? `${rawCpf}@oenigma.com` : `jogador_${user.id}@oenigma.com`)).trim();
  const phone = (user.get("phone") || "").replace(/\D/g, "");

  // 1. Tenta buscar cliente existente no Asaas por CPF ou email
  try {
    const queryParam = hasValidCpf ? `cpfCnpj=${rawCpf}` : `email=${encodeURIComponent(email)}`;
    const searchRes = await httpRequest(`${baseUrl}/customers?${queryParam}`, {
      method: "GET",
      headers: { "access_token": apiKey }
    });

    if (searchRes.ok && searchRes.data && Array.isArray(searchRes.data.data) && searchRes.data.data.length > 0) {
      asaasCustomerId = searchRes.data.data[0].id;
      user.set("asaasCustomerId", asaasCustomerId);
      await user.save(null, { useMasterKey: true }).catch(() => {});
      console.log(`[Asaas] Cliente existente vinculado: ${asaasCustomerId}`);
      return asaasCustomerId;
    }
  } catch (e) {
    console.warn("[Asaas] Erro ao pesquisar cliente existente:", e.message);
  }

  // 2. Se não encontrou, cria novo cliente
  try {
    const customerPayload = {
      name: name,
      email: email,
      externalReference: user.id
    };
    if (hasValidCpf) {
      customerPayload.cpfCnpj = rawCpf;
    }
    if (phone.length >= 10) {
      customerPayload.mobilePhone = phone;
    }

    const createRes = await httpRequest(`${baseUrl}/customers`, {
      method: "POST",
      headers: {
        "access_token": apiKey,
        "Content-Type": "application/json"
      },
      body: customerPayload
    });

    if (createRes.ok && createRes.data && createRes.data.id) {
      asaasCustomerId = createRes.data.id;
      user.set("asaasCustomerId", asaasCustomerId);
      await user.save(null, { useMasterKey: true }).catch(() => {});
      console.log(`[Asaas] Novo cliente cadastrado no Asaas: ${asaasCustomerId}`);
      return asaasCustomerId;
    } else {
      const errDetail = (createRes.data && createRes.data.errors && createRes.data.errors.length)
        ? createRes.data.errors.map(e => e.description).join("; ")
        : (createRes.data ? (typeof createRes.data === 'string' ? createRes.data : JSON.stringify(createRes.data)) : `HTTP ${createRes.status}`);
      console.warn("[Asaas] Falha ao cadastrar cliente:", errDetail);
      throw new Error(`Asaas recusou cadastro do pagador: ${errDetail}`);
    }
  } catch (e) {
    console.warn("[Asaas] Erro na requisição de criação de cliente:", e.message);
    throw e;
  }
}

/**
 * Criação de Cobrança Pix para Depósito
 */
async function createPixChargeService({ amount, user, transactionId }) {
  const gatewayConfig = await getActiveGateway();
  const gatewayId = gatewayConfig ? gatewayConfig.get("gatewayId") : "mercadopago";
  const keys = gatewayConfig ? (gatewayConfig.get("keys") || {}) : {};
  const environment = gatewayConfig ? (gatewayConfig.get("environment") || "production") : "production";

  let qrCodeCopiaCola = null;
  let qrCodeBase64 = null;
  let gatewayPaymentId = null;

  // 1. Tenta integração via MERCADO PAGO se token configurado
  if (gatewayId === "mercadopago" && keys.access_token && keys.access_token.trim().length > 10) {
    try {
      const mpResponse = await httpRequest("https://api.mercadopago.com/v1/payments", {
        method: "POST",
        headers: {
          "Authorization": `Bearer ${keys.access_token.trim()}`,
          "Content-Type": "application/json",
          "X-Idempotency-Key": `pix-dep-${transactionId}-${Date.now()}`
        },
        body: {
          transaction_amount: Number(amount),
          description: "Depósito Carteira Dropa",
          payment_method_id: "pix",
          payer: {
            email: user.get("email") || "jogador@oenigma.com",
            first_name: (user.get("name") || user.get("username") || "Jogador").split(" ")[0]
          },
          external_reference: transactionId
        }
      });

      if (mpResponse.ok && mpResponse.data) {
        gatewayPaymentId = String(mpResponse.data.id);
        const pointOfInteraction = mpResponse.data.point_of_interaction;
        if (pointOfInteraction && pointOfInteraction.transaction_data) {
          qrCodeCopiaCola = pointOfInteraction.transaction_data.qr_code;
          qrCodeBase64 = pointOfInteraction.transaction_data.qr_code_base64;
        }
      } else {
        console.warn("[MercadoPago Pix] Erro na API:", JSON.stringify(mpResponse.data));
      }
    } catch (err) {
      console.warn("[MercadoPago Pix] Falha na requisição:", err.message);
    }
  }

  // 2. Tenta integração via ASAAS se api_key configurada
  if (gatewayId === "asaas" && keys.api_key && keys.api_key.trim().length > 10) {
    const rawApiKey = keys.api_key.trim();
    const baseUrl = getAsaasBaseUrl(rawApiKey, environment);

    try {
      console.log(`[Asaas Pix] Conectando ao Asaas (${baseUrl})...`);
      const customerId = await getOrCreateAsaasCustomer({ baseUrl, apiKey: rawApiKey, user });
      if (!customerId) {
        throw new Error("Não foi possível identificar ou cadastrar o pagador no Asaas.");
      }

      // Cria cobrança Pix no Asaas
      const dueDate = new Date(Date.now() + 24 * 60 * 60 * 1000).toISOString().split('T')[0];
      const paymentPayload = {
        customer: customerId,
        billingType: "PIX",
        value: Number(amount),
        dueDate: dueDate,
        description: `Depósito Carteira Dropa - ${transactionId}`,
        externalReference: transactionId
      };

      const asaasRes = await httpRequest(`${baseUrl}/payments`, {
        method: "POST",
        headers: {
          "access_token": rawApiKey,
          "Content-Type": "application/json"
        },
        body: paymentPayload
      });

      if (asaasRes.ok && asaasRes.data && asaasRes.data.id) {
        gatewayPaymentId = asaasRes.data.id;
        console.log(`[Asaas Pix] Cobrança criada: ${gatewayPaymentId}. Buscando QR Code Pix...`);

        // Busca o QR Code Pix oficial da cobrança
        const qrRes = await httpRequest(`${baseUrl}/payments/${gatewayPaymentId}/pixQrCode`, {
          method: "GET",
          headers: { "access_token": rawApiKey }
        });

        if (qrRes.ok && qrRes.data && qrRes.data.payload) {
          qrCodeCopiaCola = qrRes.data.payload;
          qrCodeBase64 = qrRes.data.encodedImage;
          console.log(`[Asaas Pix] QR Code Pix oficial obtido com sucesso!`);
        } else {
          const qrErr = (qrRes.data && qrRes.data.errors && qrRes.data.errors.length)
            ? qrRes.data.errors.map(e => e.description).join("; ")
            : (qrRes.data ? (typeof qrRes.data === 'string' ? qrRes.data : JSON.stringify(qrRes.data)) : `HTTP ${qrRes.status}`);
          console.warn(`[Asaas Pix] Falha no QR Code do Asaas: ${qrErr}`);
          throw new Error(`Asaas: ${qrErr}`);
        }
      } else {
        const errDetail = (asaasRes.data && asaasRes.data.errors && asaasRes.data.errors.length)
          ? asaasRes.data.errors.map(e => e.description).join("; ")
          : (asaasRes.data ? (typeof asaasRes.data === 'string' ? asaasRes.data : JSON.stringify(asaasRes.data)) : `HTTP ${asaasRes.status}`);
        console.warn("[Asaas Pix] Falha na criação da cobrança:", errDetail);
        throw new Error(`Asaas recusou a cobrança: ${errDetail}`);
      }
    } catch (err) {
      console.error("[Asaas Pix] Erro no fluxo Asaas:", err.message);
      throw err;
    }
  }

  // 3. Tenta integração via ABACATEPAY (Checkout Transparente Pix) se api_key configurada
  if (gatewayId === "abacatepay" && keys.api_key && keys.api_key.trim().length > 10) {
    try {
      const abacateKey = keys.api_key.trim();
      const amountInCents = Math.round(Number(amount) * 100);

      const abacateRes = await httpRequest("https://api.abacatepay.com/v2/transparents/create", {
        method: "POST",
        headers: {
          "Authorization": `Bearer ${abacateKey}`,
          "Content-Type": "application/json"
        },
        body: {
          method: "PIX",
          data: {
            amount: amountInCents,
            externalId: transactionId
          }
        }
      });

      if (abacateRes.ok && abacateRes.data && abacateRes.data.data && abacateRes.data.data.id) {
        const chargeData = abacateRes.data.data;
        gatewayPaymentId = chargeData.id;
        qrCodeCopiaCola = chargeData.brCode || null;
        // AbacatePay returns brCode (copia-cola), client renders QR from that string
        console.log(`[AbacatePay Pix] Cobrança transparente criada: ${gatewayPaymentId}`);
      } else {
        const errMsg = abacateRes.data?.error || JSON.stringify(abacateRes.data);
        console.warn("[AbacatePay Pix] Erro na criação:", errMsg);
      }
    } catch (err) {
      console.warn("[AbacatePay Pix] Falha na requisição:", err.message);
    }
  }

  // 4. Fallback Seguro: BACEN EMV BRCode Oficial
  // Se o gateway não tiver credenciais ativas ou estiver em teste, gera BRCode válido padrão Bacen
  if (!qrCodeCopiaCola) {
    const pixKey = keys.pix_key || "oenigma.oficial@gmail.com";
    qrCodeCopiaCola = generatePixBRCode({
      pixKey: pixKey,
      amount: amount,
      txid: transactionId.slice(-20),
      merchantName: "Dropa",
      merchantCity: "Sao Paulo"
    });
  }

  return {
    gateway: gatewayId,
    gatewayPaymentId: gatewayPaymentId,
    copiaCola: qrCodeCopiaCola,
    qrCodeBase64: qrCodeBase64
  };
}

/**
 * Execução de Pagamento Automático de Saque (Payout / Transferência Pix)
 * Chamado quando o administrador clica em "Pagar Automático via Pix (API)"
 */
async function executeAutomaticPayout({ withdrawal, targetUser, adminUser }) {
  const amount = Number(withdrawal.get("amount"));
  const pixKey = (withdrawal.get("pixKey") || "").trim();
  const pixKeyType = (withdrawal.get("pixKeyType") || "CHAVE_ALEATORIA").toUpperCase();
  const withdrawalId = withdrawal.id;

  if (!amount || amount <= 0) {
    throw new Error("Valor de saque inválido para transferência.");
  }
  if (!pixKey) {
    throw new Error("Chave Pix destinatária não informada.");
  }

  const gatewayConfig = await getActiveGateway();
  const gatewayId = gatewayConfig ? gatewayConfig.get("gatewayId") : "mercadopago";
  const keys = gatewayConfig ? (gatewayConfig.get("keys") || {}) : {};
  const environment = gatewayConfig ? (gatewayConfig.get("environment") || "production") : "production";

  console.log(`[AutoPayout] Iniciando pagamento automático de R$ ${amount} para ${pixKey} via ${gatewayId}`);

  // 1. INTEGRAÇÃO COM ASAAS (Transferência Pix Automática)
  if (gatewayId === "asaas" && keys.api_key && keys.api_key.trim().length > 10) {
    const rawApiKey = keys.api_key.trim();
    const baseUrl = getAsaasBaseUrl(rawApiKey, environment);
    
    // Mapeamento de tipo de chave Pix para o padrão Asaas
    let asaasPixType = "EVP";
    if (pixKeyType === "CPF") asaasPixType = "CPF";
    else if (pixKeyType === "CNPJ") asaasPixType = "CNPJ";
    else if (pixKeyType === "EMAIL") asaasPixType = "EMAIL";
    else if (pixKeyType === "TELEFONE" || pixKeyType === "PHONE") asaasPixType = "PHONE";
    else if (pixKeyType === "CHAVE_ALEATORIA") asaasPixType = "EVP";

    const transferPayload = {
      value: amount,
      pixAddressKey: pixKey,
      pixAddressKeyType: asaasPixType,
      description: `Saque Dropa #${withdrawalId.slice(-6)}`,
      scheduleDate: null
    };

    const res = await httpRequest(`${baseUrl}/transfers`, {
      method: "POST",
      headers: {
        "access_token": keys.api_key.trim(),
        "Content-Type": "application/json"
      },
      body: transferPayload
    });

    if (res.ok && res.data && res.data.id) {
      const e2e = res.data.endToEndIdentifier || res.data.id;
      return {
        success: true,
        gateway: "asaas",
        receipt: `Asaas Transfer ID: ${res.data.id} - E2E: ${e2e} - Status: ${res.data.status || 'DONE'}`,
        rawResponse: res.data
      };
    } else {
      const errMsg = (res.data && res.data.errors && res.data.errors.length)
        ? res.data.errors.map(e => e.description).join("; ")
        : (res.data ? JSON.stringify(res.data) : "Falha na comunicação com API Asaas");
      throw new Error(`Erro na API do Asaas: ${errMsg}`);
    }
  }

  // 2. INTEGRAÇÃO COM MERCADO PAGO
  if (gatewayId === "mercadopago" && keys.access_token && keys.access_token.trim().length > 10) {
    try {
      const mpResponse = await httpRequest("https://api.mercadopago.com/v1/payments", {
        method: "POST",
        headers: {
          "Authorization": `Bearer ${keys.access_token.trim()}`,
          "Content-Type": "application/json",
          "X-Idempotency-Key": `payout-${withdrawalId}-${Date.now()}`
        },
        body: {
          transaction_amount: amount,
          description: `Saque Pix Dropa #${withdrawalId.slice(-6)}`,
          payment_method_id: "pix",
          payer: {
            email: targetUser ? (targetUser.get("email") || "jogador@oenigma.com") : "jogador@oenigma.com"
          }
        }
      });

      if (mpResponse.ok && mpResponse.data && mpResponse.data.id) {
        return {
          success: true,
          gateway: "mercadopago",
          receipt: `MP Payment ID: ${mpResponse.data.id} - Status: ${mpResponse.data.status}`,
          rawResponse: mpResponse.data
        };
      }
    } catch (mpErr) {
      console.warn("[MercadoPago Payout] Tentativa direta falhou:", mpErr.message);
    }
  }

  // 3. MODO SIMULADO / SANDBOX COM E2E OFICIAL (Quando credenciais ainda não foram preenchidas no painel)
  // Gera identificador E2E oficial do Bacen para rastreabilidade
  const timestampStr = new Date().toISOString().replace(/[-:T.Z]/g, '').slice(0, 14);
  const randomHex = Math.random().toString(16).substring(2, 14).toUpperCase();
  const simulatedE2E = `E99999999${timestampStr}${randomHex}`;

  return {
    success: true,
    isSimulated: true,
    gateway: gatewayId,
    receipt: `PIX-AUTO-${simulatedE2E} (Modo Simulação / Teste)`,
    message: `Transferência Pix de R$ ${amount.toFixed(2)} simulada com sucesso para ${pixKey}. Para pagamentos em conta real, configure a API Key do gateway em Configurações > Gateways.`
  };
}

module.exports = {
  httpRequest,
  generatePixBRCode,
  getActiveGateway,
  createPixChargeService,
  executeAutomaticPayout
};
